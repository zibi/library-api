# ADR-0007: Books are soft-deleted

**Status:** Accepted · **Date:** 2026-12-17

## Context
The product owner requires that deleting a book keeps its borrowing history (OQ-06), and that deleting a borrowed book is refused (OQ-05).

## Decision
- `books.deleted_at` (timestamptz). `DELETE /books/{serial}` sets it. The `Book.kept` scope is used by every API read.
- `loans.book_id` is `ON DELETE RESTRICT`, so a hard delete is impossible at the database level and the history cannot be lost by mistake.
- Deleting a book with an active loan → `409` (`Books::CurrentlyBorrowed`). The check runs while the book row is locked, so a borrow request arriving at the same moment cannot slip through.
- No gem (`discard`/`paranoia`): one column and one scope do the job, and a default scope would hide rows in ways that are easy to miss.
- Pending: serial reuse (OQ-23) and whether deleted books can be read through the API (OQ-24). The proposal is no reuse and `404`.

## Consequences
- The `books` table only grows. That is fine at library scale.
- Queries must use `Book.kept` explicitly. This is covered by request specs asserting that deleted books return 404 and do not appear in the list.
