# Domain Model

> Items marked ⚠ depend on a question still open in [open-questions.md](open-questions.md). They show the **proposed** answer.
> The schema uses `db/structure.sql`, because `schema.rb` cannot represent sequences. The queue database keeps `queue_schema.rb`.

```mermaid
erDiagram
    BOOK ||--o{ LOAN : "has history of"
    READER ||--o{ LOAN : "borrows"
    LOAN ||--o{ LOAN_REMINDER : "triggers"

    BOOK {
        bigint id PK
        string serial_number UK "6 digits, leading zeros"
        string title
        string author
        timestamptz deleted_at "soft delete"
    }
    READER {
        bigint id PK
        string card_number UK "6 digits"
        string full_name
        string email UK "lowercased"
        string time_zone "IANA name"
    }
    LOAN {
        bigint id PK
        bigint book_id FK
        bigint reader_id FK
        timestamptz borrowed_at "UTC"
        date due_on "reader-local calendar date"
        timestamptz returned_at "null = active"
    }
    LOAN_REMINDER {
        bigint id PK
        bigint loan_id FK
        string kind "due_soon | due_today"
        timestamptz sent_at
    }
```

## Tables and constraints

Extensions: `btree_gist`, needed for the exclusion constraint on `loans`.

### `books`
| Column | Type | Constraints |
|---|---|---|
| serial_number | `string` | `NOT NULL`, `CHECK (serial_number ~ '^\d{6}$')`, `UNIQUE` across **all** rows, deleted ones included (OQ-23) |
| title | `string` | `NOT NULL`, `CHECK (btrim(title) <> '')` |
| author | `string` | `NOT NULL`, `CHECK (btrim(author) <> '')` |
| deleted_at | `timestamptz` | nullable. No index yet: the list is ordered by `serial_number`, which is already indexed. Add a partial index if the catalogue grows large |

Sequence `book_serial_seq` (1 to 999999, no cycling) feeds the serial-number generator (DEF OQ-03c).

### `readers`
| Column | Type | Constraints |
|---|---|---|
| card_number | `string` | `NOT NULL`, `UNIQUE`, `CHECK (card_number ~ '^\d{6}$')`. Generated from `reader_card_seq` when missing (OQ-03b) |
| full_name | `string` | `NOT NULL`, `CHECK (btrim(full_name) <> '')` |
| email | `string` | `NOT NULL`, `UNIQUE (lower(email))` |
| time_zone | `string` | `NOT NULL`, `CHECK (timezone(time_zone, …) IS NOT NULL)`: PostgreSQL must accept the name in `AT TIME ZONE` (INV-5). When missing, the model fills in the system timezone (OQ-08a/c). Aliases are normalised to the canonical TZInfo identifier, and only canonical identifiers are valid (OQ-08d) |

### `loans`
| Column | Type | Constraints |
|---|---|---|
| book_id | `bigint` | FK → books, `ON DELETE RESTRICT` (books are only soft-deleted, so the history is never lost) |
| reader_id | `bigint` | FK → readers, `ON DELETE RESTRICT` |
| borrowed_at | `timestamptz` | `NOT NULL` |
| due_on | `date` | `NOT NULL`. Calculated once when the book is borrowed (INV-2, DEF OQ-08b) |
| returned_at | `timestamptz` | nullable. `CHECK (returned_at IS NULL OR returned_at >= borrowed_at)` |

Constraints and indexes:
- `EXCLUDE USING gist (book_id WITH =, tstzrange(borrowed_at, returned_at, '[)') WITH &&)` enforces **INV-1** completely. An active loan's range is open-ended, so at most one loan can be active per book, and backdated loans cannot overlap. This holds under concurrent requests too.
- `UNIQUE (book_id) WHERE returned_at IS NULL`: a quick lookup of a book's active loan, used by the list `JOIN`. It also gives a clearer error than the exclusion constraint.
- `(book_id, borrowed_at DESC)`: the history on the detail endpoint.
- `(due_on) WHERE returned_at IS NULL`: the reminder job.

### `loan_reminders`
| Column | Type | Constraints |
|---|---|---|
| loan_id | `bigint` | FK → loans, `ON DELETE CASCADE` |
| kind | `string` | `NOT NULL`, `CHECK (kind IN ('due_soon','due_today'))` |
| sent_at | `timestamptz` | `NOT NULL` |

- `UNIQUE (loan_id, kind)` means each reminder kind is sent at most once per loan.

## Behaviour (application services)

| Service | Responsibility |
|---|---|
| `SixDigitIdentifier` (model concern) | Shared by Book (`serial_number`, `book_serial_seq`) and Reader (`card_number`, `reader_card_seq`). If no value is given, takes `nextval`, formats it to 6 digits, and skips values already used (deleted books included). An insert that clashes on the unique index because of a concurrent manual entry is retried. When the sequence is exhausted, returns a `422` error. |
| `Books::Destroy` | Locks the book row. Raises `Books::CurrentlyBorrowed` (409) if it has an active loan, otherwise sets `deleted_at`. |
| `Loans::Borrow` | Locks the book row. Raises `Loans::AlreadyBorrowed` (409) if it has an active loan. `borrowed_at` = midnight of `borrowed_on` in the reader's timezone, or now. `due_on = borrowed_at.in_time_zone(reader.time_zone).to_date + 30`. A borrow date before the book's last return → 422, unless both fall on the same reader-local day, in which case `borrowed_at` = that return time (OQ-07d). If the database constraints are hit by a concurrent borrow → 409. |
| `Loans::Return` | Locks the book row. Raises `Loans::NotBorrowed` (409) if it has no active loan. `returned_at` = midnight of `returned_on` in the reader's timezone, or now. A return date before the borrow → 422, unless it is the same reader-local day, in which case `returned_at` = `borrowed_at` (OQ-07d). |
| `Reminders::DispatchDue` | Runs every hour. In SQL, works out each reader's local date and time with `now() AT TIME ZONE readers.time_zone`, then picks the active loans that need a reminder (local time ≥ 08:00; `due_today` when local date = `due_on`; `due_soon` when `due_on − 3 ≤` local date `< due_on`, which covers catch-up). Then `INSERT … ON CONFLICT DO NOTHING` into `loan_reminders`, and an email is queued only when a row was actually inserted. |

Controllers stay thin. Domain errors are mapped to HTTP responses in `ApplicationController` (ADR-0006).

## Book status (INV-3)
The status is computed, never stored. `Book has_one :active_loan` (`returned_at IS NULL`). The list preloads it (`Book.kept.preload(:active_loan)`), so listing takes a constant number of SQL queries (count, books, active loans). `?status=` filters with `where.associated(:active_loan)` or `where.missing(:active_loan)`.
