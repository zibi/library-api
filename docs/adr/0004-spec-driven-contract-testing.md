# ADR-0004: Spec-driven development with an OpenAPI contract

**Status:** Accepted · **Date:** 2026-12-17

## Context
We want the specification to come before the code and to be checked automatically, not to be documentation that gets out of date.

## Decision
- `docs/spec/requirements.md` holds the requirements, each with an ID and acceptance criteria (AC-x.y).
- `docs/spec/openapi.yaml` is the **hand-written contract**. It is changed *before* the code that implements a change.
- Request specs use **committee-rails** (`assert_response_schema_confirm`) to check that every response matches the contract. If the code and the spec disagree, the test fails.
- Every request spec names the AC it covers, for example `it "AC-5.3 rejects borrowing an already borrowed book"`.
- Workflow for each feature: update the spec → write failing request and model specs → implement → green → refactor.

## Alternatives considered
- **rswag** generates OpenAPI *from* the tests. That reverses the direction (code first, spec second), so we rejected it for a spec-first process.

## Consequences
- The contract also serves as user documentation. It can optionally be served through Swagger UI (an improvement, not required).
- A change to the contract is visible in code review as a change to `openapi.yaml`.
