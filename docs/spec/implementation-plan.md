# Implementation Plan

Each phase is written test-first: spec change → failing tests → code → green → refactor. A phase is done only when its **Definition of Done (DoD)** holds and CI is green.

## Phase 0 — Resolve open questions (gate per phase)
- First round of answers received 2026-12-17. The specs and ADRs have been updated.
- Each phase may start only when the open questions that block it are resolved:

| Phase | Blocked by |
|---|---|
| 1 Scaffold | — (can start now) |
| 2 Domain model | — (unblocked 2026-12-17) |
| 3 Books API and readers API | — (unblocked 2026-12-17; reader endpoints moved here from Phase 4) |
| 4 Status endpoint | — (unblocked 2026-12-17: OQ-07d = A) |
| 5 Reminders | — (uses defaults for OQ-09 and OQ-10) |

## Phase 1 — Scaffold and infrastructure ✅ (2026-12-17)
1. `rails new library_api --api -d postgresql -T` (inside the existing folder). Run the Ruby 4.0 compatibility check from ADR-0001.
2. Gems: rspec-rails, factory_bot_rails, shoulda-matchers, committee-rails (letter_opener_web is added in Phase 5). rubocop-rails-omakase, brakeman and bundler-audit come with the generated app.
3. `Dockerfile.dev` and `docker-compose.yml` with these services:
   - `db`: postgres:17, with a healthcheck.
   - `web`: runs `bin/rails db:prepare` (which seeds a newly created database) and then Puma on port 3000. Waits until `db` is healthy.
   - `jobs`: `bin/jobs` (Solid Queue worker and recurring scheduler).
   - `.env.example` holding `MAILER_FROM`. There is no library-wide timezone; each reader has their own (OQ-08).
4. Solid Queue in development uses the Rails 8 multi-database convention: a separate `queue` database on the same PostgreSQL server, created by `db:prepare` from `db/queue_schema.rb`. Tests use the `:test` adapter.
5. GitHub Actions: rubocop, brakeman, rspec.
- **DoD:** on a clean clone, `docker compose up` → `GET /up` returns 200, the `jobs` container is running, and CI is green on an empty suite.
- Result: verified locally. `/up` returns 200; Solid Queue worker and dispatcher heartbeats are in the queue database; rubocop is clean; the empty suite passes. GitHub Actions verified after publishing (see Phase 6). The scheduler process appears once Phase 5 adds the first development task to `config/recurring.yml`.

## Phase 2 — Domain model ✅ (2026-12-17)
Write the migrations exactly as in `domain-model.md`. Add the models Book, Reader, Loan and LoanReminder, with validations matching the database constraints.
- Specs: model validations; for each database constraint, a spec that bypasses validations and gets a database error; `Book.with_status`.
- **DoD:** every invariant (INV-1, uniqueness, six-digit format) is proven by a database-level spec.

## Phase 3 — Books and readers API (FR-1 to FR-4, FR-9) ✅ (2026-12-17)
Endpoints, serializers, the error mapping (ADR-0006), serial-number generation and soft delete (ADR-0007).
- Request specs per acceptance criterion, each checked against the contract with committee.
- A spec that counts queries for AC-3.3 (for example, list 1 book vs 20 books and compare the query counts).
- **DoD:** every AC-1.x to AC-4.x and AC-9.x has a passing spec named after it. FR-4 history is checked using loans created directly in the database, because the status endpoint comes in Phase 4.

## Phase 4 — Status updates (FR-5) ✅ (2026-12-17)
Services `Loans::Borrow` and `Loans::Return`, and the `PATCH /status` endpoint.
- Specs: borrow, return, the conflicts from OQ-11, an unknown reader, and a concurrency spec for AC-5.5 (two threads, one succeeds and the other gets 409, using a non-transactional test strategy for that spec).
- **DoD:** AC-5.x green.
- Result: 34 request and service specs cover AC-5.1 to AC-5.8, including reader-local dates, same-day dates (OQ-07d), and two truly concurrent borrows of one book (exactly one succeeds).

## Phase 5 — Reminders (FR-6 to FR-8) ✅ (2026-12-17)
`LoanMailer`, `Reminders::DispatchDue`, `DispatchDueRemindersJob` and `config/recurring.yml`.
- Specs using `travel_to`: D−4 → none, D−3 before 08:00 local → none, D−3 at 08:00 local → `due_soon`, D → `due_today`, D+1 → none; a book returned early → none; running twice → one email; two readers in different timezones (for example `Pacific/Auckland` and `America/Los_Angeles`) on the same UTC instant; a backdated loan first processed on day D → only `due_today`.
- Mailer specs and previews.
- **DoD:** AC-6.x to AC-8.x green. In docker compose, after borrowing a seeded book whose loan is backdated to D−3 and running the job by hand, the email appears at `/letter_opener`.
- Result: 20 specs cover AC-6.x to AC-8.x. Verified in docker compose: borrows backdated to D−3 and D produced one `due_soon` and one `due_today` email through the Solid Queue worker, visible at `/letter_opener` and in full in `docker compose logs jobs`; a second run sent nothing; the hourly `dispatch_due_reminders` task is registered with the scheduler. Previews at `/rails/mailers`.

## Phase 6 — Delivery
- `db/seeds.rb` with sample books, readers, and loans at interesting stages (active, returned, due in 3 days, due today).
- README: how to run, curl examples, key decisions (with links to the ADRs), resolved questions, limitations, improvements (a Title/Edition entity, overdue reminders, auth, Swagger UI, production Dockerfile).
- Publish to a public Git repository.
- **DoD:** a fresh clone → `docker compose up` → the curl examples from the README all work.
- Result (2026-12-18): seeds and README done. Verified on a fresh clone with an empty database: `docker compose up` seeds once; every README curl example returns the expected status (201, 200, 204, 409); `/up`, `/letter_opener` and `/rails/mailers` respond; the manual reminder command, run at about 00:07 UTC, sent only Moby-Dick's `due_today` email (afternoon in Pacific/Auckland); Frankenstein's `due_soon` was correctly held back because it was before 08:00 in Europe/Warsaw, so a run at another hour may send both; the README test command passes (156 examples). Published 2026-12-18 to https://github.com/zibi/library-api; the first CI run passed (scan_ruby, lint, test).
