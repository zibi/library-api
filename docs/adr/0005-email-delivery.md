# ADR-0005: Email delivery without real sending

**Status:** Accepted · **Date:** 2026-12-17

## Context
The brief says that "logging the email payload or using a mailer preview is sufficient".

## Decision
- `LoanMailer` has `due_soon` and `due_today` actions, with plain text and HTML templates.
- Emails are delivered with `deliver_later` through Solid Queue.
- **Delivery method:** `:letter_opener_web` in development. Sent emails can be viewed at `/letter_opener`, and ActionMailer logs every email in full.
- **ActionMailer previews** (`spec/mailers/previews`) for both emails, at `/rails/mailers`.
- Test environment: `:test` delivery, with mailer specs checking the recipient, subject and content.

## Consequences
- The reviewer can see real reminder emails produced by the scheduler, not only previews built from sample data.
- `/rails/mailers` needs the development environment (OQ-22).
