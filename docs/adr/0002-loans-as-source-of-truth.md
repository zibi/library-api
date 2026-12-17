# ADR-0002: Loans are the single source of truth for book status

**Status:** Accepted · **Date:** 2026-12-17

## Context
FR-3 and FR-5 talk about a book *status* (borrowed or available). FR-4 requires the full borrowing history. If we stored a `status` column on `books` *and* kept loan records, the same fact would be stored twice and the two could drift apart.

## Decision
- No `status` column. A book is `borrowed` exactly when it has a loan with `returned_at IS NULL`.
- "Update status" (FR-5) is implemented as *create a loan* or *close the active loan*.
- An **exclusion constraint** (`btree_gist`) on `(book_id, tstzrange(borrowed_at, returned_at))` keeps loans of the same book from overlapping. This enforces one active loan per book, including under concurrent requests. It also stops backdated loans (staff may supply past dates, OQ-07) from overlapping earlier history. A partial unique index `loans(book_id) WHERE returned_at IS NULL` is added as a fast lookup of the active loan.
- Borrow and return lock the book row (`SELECT … FOR UPDATE`) so their errors are predictable. The index is the final safeguard.

## Consequences
- The status cannot get out of sync with the history.
- Listing books needs a `LEFT JOIN` on active loans. This stays fast thanks to the partial index.
- The API still offers a status-style endpoint (`PATCH /books/{serial}/status`) because that is how the brief describes it. See ADR-0006.
