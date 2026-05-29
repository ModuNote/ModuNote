## Why

- The current `InkEditorController` already owns document, tool, selection,
  history, and active-stroke data, but those concerns are still represented as
  scattered controller fields rather than one explicit editor-state contract.
- The 5-week state design note adopts a Lexical-inspired structure centered on
  `editor instance + editor state + command + transform + listener`, and that
  structure needs to be specified before the controller is refactored around it.
- Lexical's official model provides the strongest local-state baseline for
  immutable committed snapshots, pending mutable updates, transform-before-
  listener ordering, and update tags.
- Unity's official loop model provides the strongest execution baseline for
  separating high-frequency realtime work from transactional or deferred work
  with explicit phases instead of letting every subsystem poll independently.
- Without a spec for state ownership and commit boundaries, future changes risk
  mixing runtime delivery, UI projection, high-frequency pen previews, and
  durable document mutation into the same mutable surface.

## What Changes

- Add a new `editor-state-architecture` capability that defines one
  session-owned `EditorState` root snapshot with explicit `document`, `session`,
  and `interaction` partitions plus an `EditorCommitLedger` root contract that
  commits atomically with the state snapshot.
- Define `InkEditorState`, `InkDocumentState`, `InkSessionState`,
  `InkInteractionState`, and related ink pipeline types as concrete subclasses
  or implementations of broader editor root contracts, so state-management logic
  can operate on root types and narrow only when ink-specific semantics are
  required.
- Specify a Lexical-style `current` / `pending` commit model where committed
  snapshots are immutable, pending drafts are internal-only, transforms
  finalize derived updates before commit, and typed update tags describe
  history, replay, restore, and collaboration provenance.
- Define Unity-inspired execution lanes so the controller separates `realtime`
  preview work, `transaction` commits, `post-commit` runtime delivery, and
  `deferred` recorder consumers instead of treating every event path the same.
- Add a validated authoritative ingress for replay, restore, and future sync
  envelopes so external inputs are normalized before they reach the shared
  command path.
- Align `ink-core` and `editor-interaction-pipeline` so shells read controller
  state projections, high-frequency pen input stays on an interaction path, and
  slow consumers read recorded ranges instead of subscribing to sample-level
  public events.

## Impact

- Affected specs: `editor-state-architecture` (new), `ink-core` (modified), and
  `editor-interaction-pipeline` (modified).
- Affected code areas: `InkEditorController`, future editor-state model types,
  root editor abstractions plus ink-specific subclasses, command/transform
  surfaces, authoritative import and restore validation, raw-trace recording,
  projection adapters, and tests that currently rely on controller-local
  mutable fields.
- Out of scope: collaboration transport, persistence backends, and plugin-host
  execution. This change only defines the local session state architecture those
  later capabilities should build on.
