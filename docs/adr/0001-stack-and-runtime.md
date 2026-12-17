# ADR-0001: Stack and runtime

**Status:** Accepted; Ruby version superseded by [ADR-0008](0008-ruby-4-0-10-security-upgrade.md) · **Date:** 2026-12-17

## Context
The brief requires Ruby on Rails, PostgreSQL, and `docker compose up` producing a working application. The rest is our choice.

## Decision
- **Rails 8.1.x in API-only mode** (`rails new --api -d postgresql -T`). 8.1.4.1 is the latest release at the time of writing.
- **Ruby 4.0.9**. Checked at scaffold time (2026-12-17): Rails 8.1.4.1 and every gem bundle and run on it, and the official `ruby:4.0.9-slim` image exists. *Superseded by [ADR-0008](0008-ruby-4-0-10-security-upgrade.md).*
- **PostgreSQL 17** (official image) in docker compose.
- **Testing:** RSpec, FactoryBot, shoulda-matchers, ActiveSupport `travel_to` for time-dependent behaviour.
- **Style:** `rubocop-rails-omakase` (the Rails default).
- **CI:** a GitHub Actions workflow running lint and tests against a Postgres service.

## Consequences
- API-only mode leaves out views and cookies. Mailer templates still work, because ActionMailer is part of the API stack.
- Choosing the newest Ruby carries a small risk of gem incompatibility, which the scaffold-time check above covers.
