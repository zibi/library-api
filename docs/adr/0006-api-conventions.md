# ADR-0006: API conventions

**Status:** Accepted · **Date:** 2026-12-17

## Decision
- **Versioned namespace:** `/api/v1`.
- **JSON envelope:** `{ "data": … }`, plus `"meta"` for paginated lists. Request bodies are wrapped under the resource name (`{ "book": {…} }`) to match Rails `params.require`.
- **Errors:** RFC 9457 `application/problem+json`, mapped in one place in `ApplicationController`:
  `RecordNotFound → 404`, domain conflicts (`Loans::AlreadyBorrowed`, `Loans::NotBorrowed`, `Books::CurrentlyBorrowed`) `→ 409`, `RecordInvalid`/`ParameterMissing → 422`.
- **Status change:** `PATCH /books/{serial}/status` with `{status, card_number?}`. This follows the brief's wording ("update the book status: borrowed / available"). Internally it calls the `Loans::Borrow` or `Loans::Return` service (ADR-0002).
- **Serialization:** plain serializer classes (POROs) in `app/serializers`, no serialization gem. The payloads are small and explicit code is easier to review.
- **Pagination:** a small `Paginated` controller concern (offset/limit plus `meta`). Invalid `page`/`per_page` → 422, never silently clamped. No gem: about 20 lines, and it keeps the contract explicit.
- **Health:** the Rails built-in `/up`, also used by the docker compose healthcheck.

## Alternatives considered
- `POST /books/{serial}/borrow` and `/return`: more RPC-like and arguably clearer. We rejected them to stay close to the brief's vocabulary. Easy to add as aliases.
- JSON:API: more structure than this scope needs.
