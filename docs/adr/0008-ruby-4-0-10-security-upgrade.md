# ADR-0008: Upgrade to Ruby 4.0.10 and pin one Ruby version

**Status:** Accepted · **Date:** 2026-12-17 · **Supersedes:** the Ruby version in [ADR-0001](0001-stack-and-runtime.md)

## Context
Brakeman reported a critical remote code execution vulnerability in Ruby 4.0.9 (CVE-2026-132825), fixed in 4.0.10.
A code review then found two weaknesses in how the version was managed:
- The version was set by hand in three places (`.ruby-version`, `ARG RUBY_VERSION` in `Dockerfile` and `Dockerfile.dev`) with no check between them.
- Docker compose reused an already-built dev image, so after a version bump containers could keep running the vulnerable Ruby without any warning.

## Decision
- Use **Ruby 4.0.10**.
- **`.ruby-version` is the single source of truth.** The Gemfile declares `ruby file: ".ruby-version"`, and `Gemfile.lock` records `RUBY VERSION`. Bundler refuses to run on any other Ruby, so:
  - an image whose `ARG RUBY_VERSION` drifts from `.ruby-version` fails at `bundle install` during the build;
  - a stale image fails at boot instead of running silently;
  - CI (`ruby/setup-ruby` reads `.ruby-version`) uses the same version.
- The production `Dockerfile` copies `.ruby-version` next to the Gemfile so the check also runs there.
- Docker compose uses `pull_policy: build`, so `docker compose up` always rebuilds the dev image. Cached layers keep this fast when nothing changed.
- Dependabot watches the `docker` ecosystem, so new `ruby:*-slim` base images (Ruby security releases) arrive as pull requests instead of depending on Brakeman to notice.

## Verification (2026-12-17, on 4.0.10)
- Local: `bundle install` and RuboCop on Ruby 4.0.10; Brakeman and bundler-audit report no issues.
- `ruby:4.0.10-slim` image: `Dockerfile.dev` builds and the full suite passes inside it (99 examples, 0 failures); `docker compose up` gives a healthy `/up`.
- Production `Dockerfile` builds, and the resulting image runs `ruby 4.0.10`.
- Guard check: building `Dockerfile.dev` with `--build-arg RUBY_VERSION=4.0.9` fails with "Your Ruby version is 4.0.9, but your Gemfile specified 4.0.10".
- **Not verified:** a GitHub Actions run. The repository has no remote yet.
- **Update (2026-12-18):** the first GitHub Actions run after publishing passed on Ruby 4.0.10 (scan_ruby, lint, test; run 50292915909).

## Consequences
- A Ruby upgrade now means editing `.ruby-version`, the two Dockerfile ARGs and running `bundle lock`. Any piece that is missed fails loudly instead of shipping the old Ruby.
