## Context

The current replay and restore surface is split across two boundaries:

- JSON/model decoding helpers such as `jsonString()`, `jsonMap()`,
  `inkToolFromJson()`, and `inkEraserModeFromJson()`
- controller-owned authoritative ingress and replay handlers

Today the controller already returns typed rejection outcomes for several
top-level validation failures, but nested decoding is still exception-driven.
That means the system can correctly reject a missing `pageOrder` map while
still crashing on a present-but-invalid nested value such as:

- an unknown `tool`
- an unknown `eraserMode`
- a malformed `brushSnapshot`
- a wrong primitive type inside a nested payload

The reported review finding is specifically about that gap. This change should
fix the nested decode boundary without broadening into unrelated replay issues.

## Goals / Non-Goals

- Goals:
  - Ensure malformed nested replay payloads fail with typed rejection outcomes
  - Ensure malformed nested restore decoding fails without uncaught exceptions
  - Define the controller-owned raw restore/import boundary that owns that
    malformed serialized payload contract
  - Keep replay and restore mutation behavior unchanged for valid payloads
  - Keep the public controller API surface minimal
- Non-Goals:
  - Solve replay batch rollback or atomicity
  - Redesign session binding or provenance validation
  - Add broader restore invariants such as non-empty page lists
  - Redesign event families, payload schemas, or rejection taxonomies unless
    the current taxonomy is insufficient

## Decisions

### Decision: Move expected decode failures onto a non-throwing path

Replay and restore payload handling should treat malformed external data as an
expected validation outcome, not as an exceptional control-flow path. The
implementation should therefore introduce safe decode helpers or wrappers that
return success/failure results for:

- primitive JSON reads
- nested map/list extraction
- enum restoration

These helpers should be used only where external replay/restore data crosses
into editor state. Internal code paths that already operate on validated types
do not need to be rewritten wholesale.

### Decision: Add an explicit controller-owned serialized restore/import ingress

The restore half of the contract needs a raw serialized payload boundary before
the typed `InkNoteDocument` load path. This change should therefore require a
controller-owned restore/import ingress that:

- accepts serialized restore data from storage/import adapters
- performs version checks, nested decoding, and migration eligibility checks
- returns either an adoptable in-memory document or a typed rejection outcome
  before the controller adopts restored state

The existing typed `loadDocument(InkNoteDocument)` API can remain for callers
that already hold a validated in-memory document. This proposal does not need
to make `loadDocument()` itself responsible for raw JSON parsing.

### Decision: Keep controller-level typed rejection as the observable contract

The caller-facing contract should remain `InkEditorCommandResult.rejected`
rather than leaked parser exceptions. The controller and authoritative ingress
layers already have typed rejection plumbing, so the change should reuse that
path instead of introducing ad hoc exception handling per replay handler.

For restore, this means nested decode failures must be captured before the
controller adopts the document. For authoritative replay, this means nested
decode failures inside recognized event handlers must become typed replay
rejections before mutation begins.

### Decision: Scope the non-throwing guarantee to controller-owned ingress APIs

This change is about the replay/restore contract exposed by controller-owned
ingress boundaries. It is not a commitment that every low-level public
`fromJson()` factory becomes a universally safe, non-throwing parsing API for
arbitrary direct callers. Implementations may keep throwing low-level decoders
internally as long as controller-owned replay/restore ingress wraps them and
converts expected malformed-input failures into typed rejections.

### Decision: Preserve stable rejection reasons and structured diagnostics

Nested malformed payloads should not collapse into an opaque rejection. Replay
and restore ingress must map these failures to a stable rejection reason and
reuse the existing structured rejection-diagnostic contract so operators can
distinguish malformed external data from silent drops or unexpected runtime
errors.

### Decision: Scope the change to nested decode failures only

The same review pass found adjacent issues such as replay batch atomicity and
empty-page restore payloads. Those are real, but they should remain outside
this change so the proposal stays tightly scoped to the cited finding.

## Risks / Trade-offs

- Replacing throwing decoders with safe wrappers adds some boilerplate.
  - Mitigation: apply the wrappers only at replay/restore ingress boundaries.
- Choosing between an existing rejection reason and a new stable reason may be
  ambiguous.
  - Mitigation: decide the stable malformed-payload mapping during
    implementation and cover it with regression tests and diagnostics checks.
- Partial migration would leave some nested payload paths still exception-based.
  - Mitigation: cover replay handlers and restore decoding with targeted
    regression tests for malformed nested fields and their emitted diagnostics.

## Implementation Sketch

1. Add safe decode helpers or wrapper result types for nested JSON and enum
   restoration at controller-owned replay/restore ingress boundaries.
2. Introduce a serialized restore/import ingress that decodes raw payloads into
   an adoptable document or a typed rejection before the typed load path runs.
3. Use the same boundary approach for authoritative replay paths that currently
   trust nested payload members.
4. Convert malformed nested decode failures into typed ingress or replay
   rejections with stable reasons and structured diagnostics before any state
   mutation is committed.
5. Add focused tests for malformed nested replay and restore payloads,
   including diagnostic coverage.
