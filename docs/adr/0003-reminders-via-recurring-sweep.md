# ADR-0003: Reminders through an hourly recurring sweep on Solid Queue

**Status:** Accepted (revised 2026-12-17: each reader has a timezone, so the sweep runs hourly) · **Date:** 2026-12-17

## Context
Readers must get an email 3 days before the due date and another on the due date (FR-6, FR-7). There are two common ways to do this:
1. **Schedule two jobs per loan** at borrow time (`set(wait_until: …)`).
2. **Run one recurring job** that finds the loans due in 3 days and due today.

## Decision
Option 2, using **Solid Queue**, the Rails 8 default. It stores jobs in PostgreSQL, so we do not need Redis. A recurring task in `config/recurring.yml` runs `DispatchDueRemindersJob` **every hour**.
- "3 days before" and "on the due date" are measured in **each reader's own timezone** (product owner's answer to OQ-08). Readers in different timezones reach the same local day at different UTC hours, so one daily UTC run would send some reminders a day early or late. The hourly sweep computes each reader's local date and time in SQL (`now() AT TIME ZONE readers.time_zone`) and sends once local time is 08:00 or later (DEF OQ-09).
- Idempotency: each reminder sent is recorded in `loan_reminders`, with `UNIQUE (loan_id, kind)`.
- The job checks loans when it runs, so a book returned early is simply not found. Nothing has to be cancelled.
- The job reads the current time from the clock, so specs control it with `travel_to`. It is safe to run by hand at any time.

## Why not option 1
Jobs scheduled per loan would have to be cancelled on return and rescheduled if the due-date rules change (renewals, OQ-13). They are also lost if the queue is reset. The sweep keeps all decisions in one query that is easy to test.

## Consequences
- Docker compose needs a process for jobs. It runs as a separate `jobs` service (`bin/jobs`), using the same database.
- A reminder goes out no more than about an hour after 08:00 in the reader's local time, which is precise enough for "3 days before" and "on the due date".
- If the scheduler misses a day, the catch-up rule (OQ-09) decides whether to send late.
