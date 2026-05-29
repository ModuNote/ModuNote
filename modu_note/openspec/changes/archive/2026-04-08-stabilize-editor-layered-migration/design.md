## Context

The previous change, `refactor-editor-layered-code-organization`, reorganized
the ink editor into `presentation`, `input`, `application`, `domain`, and
`infrastructure` folders without introducing a new state-management library.

That first-stage move was worthwhile, but the aggregate review surfaced a
clear pattern: several new seams are present in the file tree while the
runtime behavior still behaves like a controller-centric implementation.

The review findings cluster into four groups:

1. Correctness regressions
   - tool switching can strand an active stroke
   - `selection` and `eraser` bypass the current device-kind policy
   - cancel-path behavior is under-tested
2. Runtime and diagnostics hazards
   - managed component registration is not transactional
   - runtime logs redact too much for debugging while still exposing stable
     event identifiers by default
3. Boundary honesty problems
   - domain types still import infrastructure JSON helpers
   - the workspace screen still acts as the session composition root
   - docs and checklist over-claim final alignment
4. Hot-path hardening work
   - committed and preview paint invalidation still share one notifier
   - runtime dispatch still re-sorts registrations every frame

This change now scopes itself to the immediate hardening pass plus explicit
scope decisions. Larger extraction and tuning work remains documented as
follow-up rather than as part of this change's completion criteria.

## Goals / Non-Goals

- Goals:
  - restore correct pointer-session behavior at the new input seam
  - require destructive/select interactions to obey the current device policy
  - make runtime registration and teardown failure-safe
  - align docs and specs with the actual first-stage migration state
  - make the MVP canvas accessibility scope and near-term trackpad scope
    explicit
- Non-Goals:
  - rewriting the editor around a new state-management library
  - landing full finger gesture, viewport, or trackpad pan/zoom behavior
  - introducing collaboration, sync, or remote persistence behavior
  - extracting codecs, session hosting, and hot-path tuning inside this same
    hardening change

## Decisions

- Decision: Split the work into immediate hardening and staged extraction.
  - Rationale: several findings are real correctness bugs and lifecycle holes,
    while others are architectural debt. Mixing them into one undifferentiated
    rewrite would raise risk and slow validation.

- Decision: Make interaction routing pointer-session scoped.
  - Rationale: input follow-up events must be keyed to the interaction started
    on pointer-down, not to the current toolbar state, otherwise tool changes
    during a stroke can strand the controller.

- Decision: Keep the current input policy authoritative for destructive and
  selection paths.
  - Rationale: the first-stage adapter must not silently widen the accepted
    input surface before the gesture pipeline exists.

- Decision: Keep runtime failure isolation, but make registration atomic.
  - Rationale: the runtime should still protect committed mutations from
    observer failures, but it cannot keep half-attached components alive.

- Decision: Treat serialization extraction as a planned follow-up seam, not a
  same-day rewrite of every domain type.
  - Rationale: moving codecs out of domain is necessary, but the stabilization
    change should first define the required direction and migration sequence so
    the follow-up implementation can be incremental.

- Decision: Keep app/application planning library-neutral.
  - Rationale: the architecture documents explicitly keep `Bloc/Cubit`,
    `Riverpod`, and `Provider` open. Folder names and tasks should not
    hard-code one library before the project chooses it.

- Decision: Resolve accessibility and trackpad scope as explicit product or
  architecture decisions inside this change.
  - Rationale: the follow-up review flagged both as known risks. Even if the
    current hardening pass does not implement those behaviors, the project
    should not leave them as unowned questions.

- Decision: Keep the current canvas pointer or stylus-first for this MVP stage.
  - Rationale: the current hardening pass fixes correctness and lifecycle bugs,
    but it does not yet build a keyboard-operable or semantics-driven canvas.

- Decision: Defer desktop trackpad pan and zoom to a later gesture change.
  - Rationale: the extracted input seam currently owns pointer sample routing
    only, so broadening it to viewport gestures would turn this hardening pass
    into a larger input-boundary redesign.

- Decision: Keep controller rejection diagnostics local-only for this change.
  - Rationale: the controller already exposes command-result diagnostics and a
    bounded `recentDiagnostics` buffer. Promoting those diagnostics into a
    longer-lived app or session sink would widen the change beyond the current
    hardening pass.

## Phased Plan

### Phase 1: Current Change Scope

- introduce interaction-scoped routing in the input seam
- define the tool-switch policy for active interactions
- apply per-tool device allowlists for destructive/select actions
- add regression tests for cancel, touch rejection, and tool switching
- reject runtime registration after disposal and roll back failed activation
- preserve actionable runtime diagnostics while redacting default logs
- correct the previous change checklist and migration wording so first-stage
  boundaries are described honestly
- record whether the MVP canvas is intentionally pointer/stylus-only
- record whether trackpad pan/zoom is deferred to a later gesture change

### Deferred Follow-up After This Change

- introduce a narrow editor-core-facing input port so `input` no longer depends
  directly on `InkEditorController`
- move JSON decode and migration helpers behind codecs or mappers that depend
  on domain types rather than the reverse
- move default session creation and disposal behind an application-layer host

- split committed repaint invalidation from transient preview invalidation
- cache ordered runtime registrations between registry mutations
- emit structured rejection diagnostics through a longer-lived sink if the
  project decides local controller diagnostics are insufficient

## Alternatives Considered

- Fix the correctness bugs only and skip spec updates.
  - Rejected because the current docs and tasks would continue to claim a more
    complete migration than the code actually provides.

- Rewrite the controller, runtime, and input layer in one step.
  - Rejected because it would combine bug fixes, boundary extraction, and
    performance work into one large risky migration.

- Keep the docs library-neutral but leave `*_cubit.dart` examples in the folder
  plan.
  - Rejected because it still biases the architecture toward one library
    despite the stated neutrality.

## Risks / Trade-offs

- Risk: expanding the change too broadly could stall the immediate bug fixes.
  - Mitigation: tasks are ordered so interaction bugs and runtime safety land
    first, while deeper extraction work follows as explicit later steps.

- Risk: moving codecs out of domain can create boilerplate and mapper churn.
  - Mitigation: the change requires a staged seam and does not force one giant
    migration in the same patch.

- Risk: adding diagnostics can either leak too much or too little.
  - Mitigation: default logs stay redacted and coarse, while a structured
    diagnostic sink carries the detail needed for real triage.

## Migration Plan

1. Correct the current adapter and runtime hazards without changing the public
   shell workflow.
2. Bring tests and docs in line with the new first-stage behavior.
3. Record the current MVP accessibility and trackpad scope explicitly.
4. Re-run analysis, OpenSpec validation, and Flutter tests for the hardening
   change.
5. Propose separate follow-up changes for extraction and hot-path tuning if the
   project still wants those larger boundary moves.

## Open Questions

- None. This change requires those scope decisions to be recorded explicitly
  before implementation begins.
