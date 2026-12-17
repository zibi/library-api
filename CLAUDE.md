# Library API — working agreement

This project is spec-driven. Read `docs/spec/` before changing code.

- **Spec first.** Behaviour changes start with an edit to `docs/spec/requirements.md` and/or `docs/spec/openapi.yaml`, then a failing spec, then code.
- **No guessing.** If a requirement is ambiguous, add it to `docs/spec/open-questions.md` and ask. Never implement anything that depends on a question still `OPEN`.
- **Traceability.** RSpec examples name the acceptance criterion they cover (`AC-x.y`).
- **Invariants live in the database too.** Every model validation that guards data integrity has a matching database constraint.
- **Decisions.** Architectural choices go in `docs/adr/NNNN-*.md` (Status: Proposed → Accepted / Superseded).
- Plan and phase order: `docs/spec/implementation-plan.md`.
