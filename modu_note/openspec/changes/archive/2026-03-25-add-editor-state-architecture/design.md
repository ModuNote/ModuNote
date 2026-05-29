# Design: Editor State Architecture

## Context

The current editor already behaves like a session-owned core, but its state is
split across controller fields such as `_document`, `_selectedTool`,
`_selectedBrushStyle`, `_selectedStrokeIds`, `_undoStack`, and `_activeStroke`.
This works for the local MVP, yet it makes the next architectural step hard:
the code does not expose one authoritative editor-state snapshot or one clear
mutation lifecycle.

The 5-week state design note proposes following Lexical more closely:

- `InkEditorController` acts like the editor instance.
- `InkEditorState` becomes the ink-specific concrete state while a broader
  `EditorState` root contract becomes the shared state-management surface.
- Commands open a pending state and commit once.
- Transforms resolve derived state before commit.
- The event runtime reacts after commit instead of owning state.

That first draft was directionally correct, but it was still missing an
execution model strong enough for high-frequency ink input.

Official references suggest a stronger hybrid:

- Lexical is the right reference for state mutation semantics.
  - One editor instance owns state.
  - Committed editor state is immutable.
  - Updates work through current and pending state.
  - Transforms finalize derived changes before listeners run.
  - Update tags preserve mutation provenance.
- Unity is the right reference for execution-phase semantics.
  - High-frequency realtime work should not be treated the same as durable
    transactional work.
  - Fixed or deferred consumers should not live inline with every frame or
    sample.
  - One owner should define explicit ordering between phases.

Flutter does not expose a Unity-style player loop for app code, so this design
does not copy `Update` and `FixedUpdate` literally. Instead, it borrows the
strongest common idea from both systems: one editor instance owns authoritative
state, and work moves through explicit lanes with a deterministic ordering
contract.

## Goals

- Define one controller-owned state snapshot per workspace session.
- Define one controller-owned commit ledger that advances atomically with the
  authoritative state snapshot.
- Separate durable document data, session-local editor context, and transient
  interaction previews.
- Separate realtime input handling from transactional commits and deferred
  consumers so the pen hot path stays lightweight.
- Keep high-frequency pen input lightweight and outside the default public event
  path.
- Clarify that the runtime remains post-commit infrastructure, not a global
  state manager.
- Preserve existing controller-facing projections during migration so widgets do
  not need a flag-day rewrite.

## Naming And Abstraction Rules

State-management and pipeline logic should prefer broad editor contracts and
only narrow to ink-specific subclasses where stroke, page, brush, or trace
semantics are actually required.

Recommended hierarchy:

- `EditorState`
  - concrete ink implementation: `InkEditorState`
- `EditorDocumentState`
  - concrete ink implementation: `InkDocumentState`
- `EditorSessionState`
  - concrete ink implementation: `InkSessionState`
- `EditorInteractionState`
  - concrete ink implementation: `InkInteractionState`
- `EditorCommitLedger`
  - concrete ink implementation: `InkEditorCommitLedger`
- `EditorCommand`
  - concrete ink implementation: `InkEditorCommand`
- `EditorTransform`
  - concrete ink implementation: `InkEditorTransform`
- `EditorAuthoritativeIngress`
  - concrete ink implementation: `InkEditorAuthoritativeIngress`
- `EditorRealtimeTraceRecorder`
  - concrete ink implementation: `InkEditorRealtimeTraceRecorder`
- `EditorUiProjection`
  - concrete ink implementation: `InkEditorUiState`
- `EditorObserverRuntime`
  - concrete ink implementation: adapter or narrowed facade around
    `InkEditorEventRuntime`

This naming rule keeps the state-management architecture reusable and prevents
the controller core from being unnecessarily tied to ink-specific names.

## Non-Goals

- Adding network collaboration or multi-user conflict resolution.
- Selecting a persistence backend.
- Replacing the existing runtime channel model.
- Defining every concrete command class in this proposal.
- Building a general-purpose Unity-like scheduler for the whole app.

## Maintenance And Extensibility Notes

The following notes are intentionally recorded at the design stage even though
they are not all promoted to hard requirements in this change. They are the
most likely pressure points for long-term maintenance and future feature work.

### 1. Structural sharing is the default memory strategy

Committed snapshots are immutable, but that must not imply whole-state deep
copies on every transaction.

- `EditorState` transitions should prefer structural sharing.
- Unchanged partitions should retain previous references whenever possible.
- A transaction that modifies only `interaction` should not clone unrelated
  `document` or `session` subtrees.
- A transaction that modifies only one page should not force deep copies of
  every page or object in the document tree.
- The first implementation should prefer shallow `copyWith`-style partition
  replacement or equivalent immutable-builder patterns before considering more
  specialized persistent data structures.
- Profiling should decide whether the project needs stronger persistent
  collection primitives later, instead of assuming them from day one.

This is not merely an optimization detail. For a handwriting editor, it is a
core constraint that protects the architecture from GC pressure and accidental
whole-tree churn. This change now treats that constraint as part of the runtime
contract rather than an implementation preference.

### 2. Persistence should expect schema evolution

`EditorDocumentState` is a serialization boundary, which means schema evolution
is a normal future condition rather than an exceptional one.

- Restored or imported payloads should carry a format or schema version.
- The authoritative ingress should be allowed to run migration transforms before
  a restored payload is adopted as the next draft or current state.
- Migration should be explicit and typed rather than hidden inside ad hoc parse
  branches.

If this project later introduces persisted document revisions, old brush
snapshots, or new stroke attributes, the migration path should extend the
ingress instead of bypassing the state pipeline.

### 3. Commands and transforms should remain registry-friendly

The current change does not need a full plugin system, but it should avoid
locking future features into large `switch` statements inside the controller.

- The controller should remain compatible with a future `CommandRegistry`.
- Transform execution should remain compatible with a future
  `TransformRegistry`.
- Future tools such as shape recognition, new brushes, or semantic editors
  should be addable by registering new command or transform handlers instead of
  rewriting the entire controller pipeline.

This keeps the architecture open for extension without prematurely introducing a
plugin host into the current scope.

### 4. Diagnostics should be designed into the pipeline

The lane split improves correctness, but it also creates more places where bugs
can hide unless the architecture preserves visibility.

- The commit ledger should remain compatible with a small circular history of
  recent applied and rejected commands.
- Transaction tags, rejection reasons, and lane boundaries should remain
  observable in debug tooling.
- Deferred diagnostics consumers should be able to inspect recorder ranges and
  recent command history without attaching themselves to the realtime hot path.

This note exists so observability does not become an afterthought once replay,
workers, and background consumers become more complex.

### 4.1 Diagnostics must be structured and redacted by default

Observability and privacy pull in opposite directions unless the contract says
what is safe to emit.

- Rejected commands should produce structured diagnostics with correlation
  metadata such as session, revision, command or event identity, and rejection
  reason.
- Default runtime logs should summarize metadata rather than dumping full
  stroke payloads, coordinates, pressure, tilt, or other stylus telemetry.
- Content-rich diagnostics, if ever required, should be explicit opt-in
  tooling, not a default behavior of the runtime logger.

### 5. History merge policy should be explicit

The architecture already uses history tags, but merge policy should not stay an
implicit behavior forever.

- The commit ledger should remain capable of time-based or adjacency-based
  coalescing.
- Continuous erase gestures or tightly grouped edits may need one undo step
  rather than many tiny steps.
- Merge rules should be driven by explicit policy, not hidden assumptions in
  command handlers.

This change does not freeze exact merge thresholds yet, but it records the need
for a dedicated history policy instead of leaving undo semantics to drift over
time.

### 6. Command results should use root-level contracts

`EditorCommand` should return through an `EditorCommandResult` root contract.

- The root result should carry generic outcomes such as applied, rejected,
  ignored, and typed rejection metadata.
- Ink-specific result payloads such as raw traces, stroke identifiers, or
  stroke-shaped diagnostics should remain on `InkEditorCommandResult` or sibling
  concrete result types instead of polluting the root contract.
- Future editor families should not be forced to populate ink-shaped result
  fields just to satisfy the root pipeline.

This keeps the mutation pipeline extensible when new command families need their
own result metadata.

### 7. Identity, not deep equality, should drive projection invalidation

Structural sharing is only useful if projection adapters observe it correctly.

- Projection adapters should prefer reference identity such as `identical` to
  detect unchanged partitions.
- Deep equality should remain an exceptional tool for debugging or targeted
  assertions, not the primary invalidation mechanism.
- If a committed transition preserves a partition reference, projection adapters
  should treat that partition as unchanged.

This keeps projection invalidation aligned with the structural-sharing contract
and avoids accidental deep tree walks on hot paths.

### 8. Deferred consumers should terminate cleanly on dispose

Session teardown must define what happens to consumers reading recorder ranges
after capture has already been deferred.

- Deferred consumers that outlive the owning session should receive a terminal
  cursor, closed-stream signal, or gap indicator on their next read boundary.
- They must not continue reading disposed recorder state or assume the recorder
  remains alive after session teardown.
- Session disposal should prefer explicit termination semantics over silent
  dangling reads.

This matters as soon as recognition workers or background diagnostics start
holding recorder checkpoints across frame boundaries.

### 9. Transform execution order should be deterministic

Transform separation is only maintainable if multiple transforms produce stable
results together.

- When more than one transform participates in the same transaction, execution
  order should be documented and deterministic.
- The future registry path should preserve that contract through priority,
  registration order, or another stable ordering rule.
- Later transforms should be able to rely on the finalized effects of earlier
  transforms in the same transaction.

This keeps future registry-based extensibility from introducing hidden ordering
bugs.

### 10. Runtime capability boundaries should stay explicit

This change constrains the runtime to a post-commit observer role, but the
runtime capability itself remains defined in `editor-event-runtime`.

- The editor-state architecture owns the decision that authoritative state
  commits before runtime delivery.
- The runtime capability remains the canonical place for lifecycle, channels,
  and component dispatch behavior.
- A follow-up change may update `editor-event-runtime` directly if this
  post-commit-only role needs to become an explicit cross-capability guarantee.

This note exists to prevent the same architectural rule from drifting between
capabilities without anyone noticing.

## Proposed Model

### 1. Session-owned editor core

Each workspace session owns:

```text
WorkspaceSession
├─ InkEditorController
│  ├─ currentState: EditorState
│  ├─ pendingDraft?
│  ├─ commitLedger: EditorCommitLedger
│  ├─ command pipeline
│  ├─ projection adapters
│  └─ realtime trace recorder
└─ InkEditorEventRuntime
```

`AppKernel` may still create and register sessions, but it does not own the
truth of the editable note state. The authoritative state lives in the
controller. The runtime remains an observer-only companion to that controller;
it is not a public mutation backdoor.

### 2. One top-level editor state snapshot

The editor state is partitioned into three layers:

```text
EditorState
└─ concrete: InkEditorState
   ├─ document: EditorDocumentState
   │  └─ concrete: InkDocumentState
   ├─ session: EditorSessionState
   │  └─ concrete: InkSessionState
   └─ interaction: EditorInteractionState
      └─ concrete: InkInteractionState
```

- `document`
  - Durable note/page/object data.
  - Serialization boundary.
- `session`
  - Active page, selection, current tool, retained brush state, eraser mode,
    and other editor-local context that should survive within the session but
    is not persisted into the document payload.
- `interaction`
  - Active stroke buffers, last pen sample, preview geometry, dirty regions,
    and similar high-frequency working data that should not become durable
    document content until a commit succeeds.

`EditorCommitLedger` sits beside the state snapshot and commits atomically with
it. The ink editor uses `InkEditorCommitLedger` as the concrete implementation.
The ledger owns metadata that must move in lockstep with committed state but
should not be treated as shell-facing editor content:

- `documentRevision`
- undo / redo heads
- applied authoritative event identifiers or equivalent dedupe window
- last committed command metadata

The ledger must also define what happens when document identity changes:

- restoring or loading a new document may start a new authoritative dedupe
  epoch
- page-identity-changing commands may need to drop or remap history entries
- no committed ledger entry may outlive the document objects it points at

The default policy for full document replacement should be conservative:

- full restore or load starts a new authoritative dedupe epoch by default
- incompatible undo or redo entries are dropped by default
- remapping is reserved for commands that carry an explicit compatibility or
  migration contract

`EditorUiProjection` remains useful, but only as a projection derived from the
authoritative editor state instead of being the source of truth itself. The ink
editor may continue exposing `InkEditorUiState` as one concrete projection.

### 3. Why this structure is stronger than the first draft

The first draft followed Lexical closely for state mutation but still treated
every event path as if it should pass through one generic update contract. That
is too blunt for an ink editor.

- Lexical is the right source for committed state semantics.
  - Updates should begin from one current snapshot.
  - Pending drafts should stay internal.
  - Transforms should finish derived work before listeners run.
  - Update tags should preserve provenance such as history merge, restore, or
    authoritative replay.
- Unity is the right source for execution phase semantics.
  - Realtime sampling should not be forced through the same path as durable
    commits.
  - Deferred consumers should not attach themselves to the pen hot path.
  - The controller should define a deterministic ordering contract, similar to a
    small local player loop, rather than letting subsystems poll independently.

The adopted structure therefore combines both:

- Lexical-style state and commit rules.
- Unity-style execution lanes with explicit boundaries.

### 4. Execution lanes

The controller owns four execution lanes:

```text
realtime lane
  -> transaction lane
  -> post-commit lane
  -> deferred lane
```

- `realtime lane`
  - Handles `penDown`, `penMove`, preview invalidation, and raw trace capture.
  - Updates only `interaction`, the recorder, and lightweight projection
    notifiers.
  - Must not require a durable document commit per sample.
- `transaction lane`
  - Handles discrete commands such as stroke commit, erase, selection change,
    tool change, page change, restore adoption, or authoritative replay.
  - Opens a pending draft from the current state and ledger.
- `post-commit lane`
  - Runs runtime dispatch, logging, and observers only after the new current
    state and ledger commit successfully.
  - Exposes observer-only surfaces to widgets and extensions.
- `deferred lane`
  - Runs slow consumers such as replay inspection, diagnostics, recognition, or
    future worker-isolate readers by consuming recorder ranges.
  - May run on a cadence or trigger boundary, but not inline with every pen
    sample.

This is the Unity influence that the first draft was missing. The goal is not a
global engine loop; it is one explicit local loop contract for the editor.

### 5. Current / pending commit lifecycle

The controller should follow a Lexical-style commit model:

```text
current state + commit ledger
  -> validated EditorCommand enters with update tags
  -> create pending mutable draft
  -> apply core mutation
  -> run EditorTransform instances
  -> commit next current state + ledger atomically
  -> refresh projections
  -> dispatch runtime frame
  -> wake deferred consumers
```

This gives the architecture four important guarantees:

- Consumers do not observe half-applied mutations.
- Derived state such as dirty regions, selection transfer, or stroke smoothing
  is finalized before listeners run.
- Post-commit observers always see the committed state snapshot that matches the
  delivered event frame.
- Revision, undo/redo, and authoritative dedupe advance together with the new
  committed state.
- Unchanged committed partitions retain identity so projections can invalidate
  by structural sharing instead of deep comparison.

Committed snapshots are immutable. Only the internal pending draft is mutable.

### 6. Mutation responsibilities

- `EditorCommand`
  - Declares intent to mutate editor state.
  - Shared by toolbar actions, gesture handlers, replay flows, restore flows,
    and future sync adapters.
  - Carries typed update tags such as `history.push`, `history.merge`,
    `authoritative.replay`, `restore`, or `skip.public-sample`.
- `InkEditorCommand` remains the concrete ink implementation when mutation logic
  requires stroke, page, or brush semantics.
- `EditorTransform`
  - Runs inside the pending-state transaction.
  - Handles derived updates such as stroke coalescing, path smoothing, dirty
    region calculation, history merge, or selection transfer.
- `InkEditorTransform` remains the concrete ink implementation for those
  document-specific transforms.
- `InkEditorEventRuntime`
  - Receives already-committed dispatch frames.
  - Handles raw/internal/public delivery, logging, and listener lifecycle.
  - Does not mutate the authoritative editor state directly.
  - Must not remain a public frame-publishing surface once the migration is
    complete; controller-private dispatch or an observer-only facade is the
    intended end state.
- `EditorAuthoritativeIngress`
  - Validates and normalizes restore payloads, replay envelopes, or future
    collaboration messages before they become commands.
  - Owns typed rejection when external payloads are malformed, duplicate,
    stale, schema-incompatible, or targeted at the wrong session or document.
  - May run explicit version migrations before opening a pending draft.
  - May batch validated restore or replay work behind one bounded transaction
    and one projection flush when the ingress shape makes that safe.
- `InkEditorAuthoritativeIngress` remains the concrete ink implementation for
  note-specific envelopes.
- `EditorRealtimeTraceRecorder`
  - Stores bounded raw samples for deferred readers.
  - Is session-local and not a public event channel.
  - Is the default slow-consumer boundary for replay, recognition, and
    diagnostics readers.
- `InkEditorRealtimeTraceRecorder` remains the concrete ink implementation when
  sample shape or retention rules depend on ink semantics.

### 7. Lifecycle and serialization rules

The controller phase model is:

```text
idle -> mutating -> dispatching -> idle
idle -> closing -> disposed
mutating -> closing -> disposed
dispatching -> closing -> disposed
```

Rules:

- Only one transactional mutation may be in flight at a time.
- Reentrant commands issued during `mutating` or `dispatching` are rejected with
  a typed busy outcome unless the controller later adds an explicit queue API.
- explicit session close requests and `dispose()` are the triggers that move the
  controller into `closing`
- `close` or `dispose` cancels active interaction, discards pending drafts, and
  rejects future commands with typed closed or disposed outcomes.
- Runtime listeners may observe or schedule future work, but they do not mutate
  the committed state inline.
- Mid-frame unsubscription must take effect before later callbacks in the same
  frame can observe disposed listeners.

### 8. High-frequency pen input

Pen input should stay split from durable mutation:

- `penMove`
  - Appends to a raw trace recorder.
  - Updates `interaction` state and preview geometry.
  - May emit raw/internal signals.
  - May bump a dedicated canvas or interaction projection notifier.
  - Does not emit default public sample events.
- `penUp`
  - Triggers a command that commits a durable stroke into `document`.
  - Produces public events only after the stroke commit succeeds.

Slow consumers should read recorded ranges by cursor instead of attaching
directly to per-sample public events. That preserves replay and diagnostics
value without forcing the whole app onto the hot path.

The recorder contract is explicit:

- Cursor values are monotonic within a session.
- Storage is bounded and gap-aware, typically as a ring buffer or chunked
  recorder.
- Reads return samples plus the next cursor and any overflow or gap metadata.
- Sample-level runtime raw traces, if still exposed, are an explicit
  diagnostics boundary rather than the default integration path for slow
  consumers.

### 9. Migration and shell compatibility

The controller continues to serve as the editor instance facade during
migration.

- Existing method-based entry points remain supported as adapters onto the new
  command path for the migration window.
- Existing shell-facing projections such as `uiStateListenable` and canvas
  invalidation remain supported as derived views for the migration window.
- Widgets must not become direct state owners simply because the internal model
  changes.
- Existing public return types such as `InkEditorCommandResult` should survive
  as compatibility wrappers or subtypes of the broader root contracts until a
  planned deprecation phase exists.
- Observer-facing runtime access should eventually narrow behind an
  `EditorObserverRuntime`-style facade or equivalent contract so shell code
  cannot publish committed frames directly.
- State-management logic reads and stores root contracts such as `EditorState`,
  `EditorCommitLedger`, `EditorCommand`, and `EditorTransform`.
- Ink-specific mutation code narrows to `InkEditorState` or sibling concrete
  types only after validating that the current editor session is an ink editor.

### 10. Forward-compatible extension seams

The architecture should leave specific seams available even before they are used
by a later change:

- authoritative ingress version migrations
- command and transform registries
- debug command history buffers
- history merge policies
- structural-sharing-aware copy helpers

These seams are intentionally named now so later changes can extend the design
without renaming core concepts again.

## Tradeoffs

### Why add a new capability instead of only modifying existing specs?

The current specs already describe runtime delivery and public event families,
but they do not define the editor-state model itself. A dedicated capability
keeps the state architecture explicit and reusable while avoiding overloading
the runtime spec with state-ownership responsibilities it should not have.

### Why keep collaboration out of scope?

The design note mentions that later sync should exchange committed mutations and
session presence, but the project constraints still prioritize the standalone
ink foundation. The state architecture needs to be valid locally first.

### Why keep `interaction` inside the editor state instead of only in widgets?

Putting transient interaction data inside the editor-owned state keeps preview
behavior, command boundaries, and future replay or diagnostics consistent across
shells. Widgets can still project that state into painter-friendly notifiers.

### Why not copy Unity's `Update` / `FixedUpdate` literally?

Flutter application code does not own the engine's scheduling loop the way a
Unity game does. Copying `Update` and `FixedUpdate` verbatim would be
misleading. The design instead borrows Unity's stronger idea: explicit work
lanes with deterministic ordering, while still running inside Flutter's event
and frame model.

## Validation Strategy

- Unit tests for document, session, and interaction partition behavior.
- Tests for atomic commit of state and ledger metadata.
- Tests proving pending-state changes are not observable until commit.
- Tests for authoritative ingress validation, stale or duplicate rejection, and
  restore validation, including schema version migration or rejection.
- Tests proving reentrant commands are rejected during mutation or dispatch.
- Tests proving closed or disposed controllers reject late work and cancel
  active interaction state.
- Tests for pen preview versus durable stroke commit boundaries.
- Tests for recorder cursor progression, overflow reporting, and deferred
  consumer reads.
- Tests for deferred-consumer termination and terminal indicators on session
  teardown.
- Tests that state transitions preserve structural sharing for unchanged
  partitions where the implementation exposes identity semantics.
- Tests that shell-facing controller shims and compatibility return types remain
  stable during migration.
- Tests that rejected commands emit structured diagnostics while default logs
  stay redacted.
- Regression coverage for runtime post-commit delivery after the controller
  moves to the explicit state model.
