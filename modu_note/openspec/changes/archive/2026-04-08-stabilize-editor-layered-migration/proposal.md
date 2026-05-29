# Change: Stabilize the first-stage layered editor migration

## Why
The first-stage layered refactor successfully moved code into `features/editor`
and extracted a minimal canvas input adapter, but the follow-up review found
that several critical boundaries are still only nominal.

The current code and docs still have four practical gaps:

- input follow-up routing depends on the live toolbar state instead of the
  interaction that started the pointer sequence
- destructive and selection paths bypass the current device-kind policy
- runtime component registration is not transactional and can leave stale
  registrations behind
- the docs and OpenSpec checklist overstate how far the migration is actually
  complete

Before the project adds richer gestures, viewport work, persistence, or app
session orchestration, it needs one hardening pass that restores correctness,
makes the staged architecture claims honest, and plans the remaining extraction
work explicitly.

## What Changes
- Add the missing `editor-code-organization` capability to the active spec set
  and use it to describe first-stage compatibility shims and library-neutral
  app/application planning truthfully.
- Update `editor-interaction-pipeline` to require interaction-scoped input
  routing, explicit per-tool device gating, and consistent tool-switch
  handling.
- Update `editor-event-runtime` to require transactional managed-component
  registration and safer, more actionable diagnostics.
- Update `editor-state-architecture` to require an explicit session host
  lifetime contract during the migration window.
- Keep controller rejection diagnostics local to the controller result and
  session-local diagnostic buffer for this stage, while documenting a longer-
  lived sink as deferred follow-up work.
- Record two explicit scope decisions for this stage:
  - the canvas remains an intentional pointer or stylus-first MVP surface and
    keyboard or semantics canvas support is deferred to a later follow-up
  - desktop trackpad pan or zoom is deferred to a later gesture-pipeline change
- Define a tightly scoped implementation plan for immediate hardening work and
  identify codec extraction, session-host extraction, and hot-path tuning as
  later follow-up changes rather than gating this change.

## Impact
- Affected specs:
  - `editor-code-organization`
  - `editor-interaction-pipeline`
  - `editor-event-runtime`
  - `editor-state-architecture`
- Affected code:
  - `lib/features/editor/input/**`
  - `lib/features/editor/application/**`
  - `lib/features/editor/infrastructure/runtime/**`
  - `lib/features/editor/presentation/widgets/**`
  - `test/features/editor/input/**`
  - `architecture.md`
  - `lib strucutre.md`
  - `openspec/changes/refactor-editor-layered-code-organization/**`
- Non-goals:
  - choosing or introducing `Bloc`, `Cubit`, `Riverpod`, or `Provider`
  - implementing the full gesture engine, collaboration transport, or
    persistence backend
  - committing the project to a keyboard-operable canvas before product scope
    is decided
