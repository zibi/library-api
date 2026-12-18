# Library Management API

A Rails API for library staff to track books, readers and borrowings. Readers get email reminders 3 days before a book is due and on the due date.

Ruby 4.0.10 · Rails 8.1 (API-only) · PostgreSQL 17 · Solid Queue · RSpec

## Quick start

```sh
docker compose up
```

The first start builds the image, which takes a few minutes. Docker compose then creates, migrates and seeds the database, starts the API, and starts the background worker and scheduler.

| URL | What |
|---|---|
| http://localhost:3000/api/v1 | The API ([contract](docs/spec/openapi.yaml)) |
| http://localhost:3000/up | Health check |
| http://localhost:3000/letter_opener | Emails the app has "sent" (captured, never delivered) |
| http://localhost:3000/rails/mailers | Previews of the reminder emails |

`docker compose logs jobs` shows every delivered email in full.

### Seeded data
Dates are relative to the day the database is seeded, in each reader's own time zone.

| Book | Serial | State |
|---|---|---|
| Pride and Prejudice | 100001 | Borrowed by Ada Lovelace; has one earlier, returned loan |
| Frankenstein | 100002 | Borrowed by Ada Lovelace (Europe/Warsaw), **due in 3 days** |
| Moby-Dick | 100003 | Borrowed by Katherine Johnson (Pacific/Auckland), **due today** |
| The Count of Monte Cristo | 100004 | Available (returned 2 days ago) |
| 100005 to 100008 | | Available, never borrowed |

Readers: `200001` Ada Lovelace, `200002` Grace Hopper (America/New_York), `200003` Katherine Johnson, `200004` Alan Turing (no time zone given, so the system default, UTC).

## Try it

```sh
API=http://localhost:3000/api/v1
JSON='Content-Type: application/json'

# List books with their availability (paginated; filter with ?status=available|borrowed)
curl "$API/books"

# One book with its full borrowing history
curl "$API/books/100001"

# Add a book; the serial number is generated when omitted
curl -X POST "$API/books" -H "$JSON" -d '{"book": {"title": "Solaris", "author": "Stanislaw Lem"}}'

# Register a reader; the card number is generated, and time_zone is an optional IANA name
curl -X POST "$API/readers" -H "$JSON" -d '{"reader": {"full_name": "Mary Shelley", "email": "mary@example.com", "time_zone": "Europe/London"}}'

# Borrow a book (due in 30 days, counted in the reader's time zone)
curl -X PATCH "$API/books/100005/status" -H "$JSON" -d '{"status": "borrowed", "card_number": "200002"}'

# Record a borrowing that happened earlier (a date only: midnight in the reader's time zone)
curl -X PATCH "$API/books/100006/status" -H "$JSON" -d '{"status": "borrowed", "card_number": "200001", "borrowed_on": "2026-12-01"}'

# Return a book (optionally with "returned_on")
curl -X PATCH "$API/books/100005/status" -H "$JSON" -d '{"status": "available"}'

# Delete a book (soft delete: its history is kept); a borrowed book is refused with 409
curl -X DELETE "$API/books/100007"
curl -X DELETE "$API/books/100002"
```

Errors use [RFC 9457](https://www.rfc-editor.org/rfc/rfc9457) `application/problem+json`, with field errors under `errors`.

### Reminders without waiting for the hourly run
The scheduler runs the reminder job every hour. To run it now:

```sh
docker compose exec web bin/rails runner "DispatchDueRemindersJob.perform_now"
```

Then open http://localhost:3000/letter_opener. Reminders go out from 08:00 in the reader's local time, so a seeded reminder only appears once it is 08:00 or later where that reader is. Running the job again sends nothing new.

## Tests and checks

```sh
docker compose exec -e RAILS_ENV=test web bundle exec rspec   # 156 examples
bin/rubocop && bin/brakeman && bin/bundler-audit               # locally, or in CI
```

Each spec names the acceptance criterion it covers (for example `AC-5.6c`). Request specs check every response against the OpenAPI contract with [committee](https://github.com/interagent/committee). GitHub Actions runs linting, security scans and the suite against PostgreSQL.

## How it was built

This project was developed spec-first. Everything in [`docs/`](docs) was written, and the open questions were answered, before the code that implements it:

| Document | Contents |
|---|---|
| [requirements.md](docs/spec/requirements.md) | Functional and non-functional requirements, each with numbered acceptance criteria |
| [open-questions.md](docs/spec/open-questions.md) | Every gap in the brief, with the answer or the default used |
| [domain-model.md](docs/spec/domain-model.md) | Tables, constraints and services |
| [openapi.yaml](docs/spec/openapi.yaml) | The hand-written API contract that the tests enforce |
| [docs/adr/](docs/adr) | Architecture decision records |
| [implementation-plan.md](docs/spec/implementation-plan.md) | The phases and what was verified in each |

## Key design decisions

- **Book status is derived, never stored** ([ADR-0002](docs/adr/0002-loans-as-source-of-truth.md)). A book is borrowed exactly when it has an open loan, so status and history cannot disagree.
- **The database enforces the rules too.** Uniqueness, six-digit formats and non-blank fields are check constraints and unique indexes. Loans of one book cannot overlap in time: a `btree_gist` exclusion constraint guarantees this, even under concurrent requests or for backdated entries. Every constraint has a spec that bypasses validations to prove it.
- **Reminders use an hourly sweep, not per-loan scheduled jobs** ([ADR-0003](docs/adr/0003-reminders-via-recurring-sweep.md)). Nothing needs cancelling when a book is returned early. Each reminder is recorded with a unique `(loan, kind)` key, so it is sent at most once even if the job runs twice.
- **Time zones:** everything is stored in UTC. Each reader has their own time zone, which decides their due date (calendar date of the borrow + 30 days) and when their reminders go out. Aliases are stored as their canonical IANA name (`US/Eastern` becomes `America/New_York`), because PostgreSQL does not accept many aliases and the reminder query must work for every reader.
- **Soft delete for books** ([ADR-0007](docs/adr/0007-soft-delete-books.md)). This keeps the borrowing history, and serial numbers are never reused.
- **Solid Queue on PostgreSQL**, so there is no Redis to run.
- **No real emails** ([ADR-0005](docs/adr/0005-email-delivery.md)). They are captured by letter_opener_web, logged in full, and previewable.

## Interpreting the brief

The brief leaves several things open. These were the main decisions (all in [open-questions.md](docs/spec/open-questions.md)):

- Readers are managed through `POST/GET /api/v1/readers`. The brief needs readers but lists no way to create them.
- Serial and card numbers are six-digit strings, leading zeros allowed. They are generated from a database sequence when not supplied.
- "Update the book status" is `PATCH /books/{serial}/status`. Borrowing a borrowed book, or returning an available one, is a `409`.
- Staff may send an earlier borrow or return date. A date is midnight in the reader's time zone. It is validated: not in the future, not before the borrow, not overlapping other loans. On the same day as the event it would clash with, that event's time is used instead.
- Deleting a borrowed book is refused. Deleted books return `404`.

Some smaller points use a documented default rather than a confirmed answer: reminders from 08:00 local time, no overdue reminders, no borrowing limits, pagination of 50 per page.

## Limitations and possible improvements

- **No authentication or authorization**, as the brief allows.
- **One Book is one physical copy.** A Title/Edition entity would avoid repeating the title and author for copies of the same book.
- **Deleted books' history is only in the database.** An audit endpoint, or a reader's own history, could expose it.
- **Reminders:** there are no overdue reminders or renewals. The reminder table is built so new kinds can be added without a schema change.
- **Docker compose runs the development environment**, so mailer previews and captured emails are available. A production `Dockerfile` is included and builds, but it isn't wired into a deployment.
- **The API documentation is the OpenAPI file.** Serving it through Swagger UI would make it browsable.
- **Pagination is offset-based.** That is fine at library scale; a very large catalogue would want keyset pagination.

## Project layout

```
app/controllers/api/v1   thin controllers (books, book status, readers)
app/services             Loans::Borrow / Loans::Return, Books::Destroy, Reminders::DispatchDue
app/models               Book, Reader, Loan, LoanReminder (+ SixDigitIdentifier concern)
app/serializers          plain-Ruby JSON serializers
app/mailers, app/views   LoanMailer and its templates
docs/                    specification and ADRs
spec/                    model, request, service, mailer, job and seed specs
```
