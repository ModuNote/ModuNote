## 1. Specification And Model Foundations
- [x] 1.1 Introduce root editor-state abstractions such as `EditorState`,
      `EditorDocumentState`, `EditorSessionState`, and
      `EditorInteractionState`, then define ink-specific subclasses for one
      workspace session.
- [x] 1.2 Introduce a controller-owned `EditorCommitLedger` root contract plus
      an ink-specific implementation for revision, undo or redo, and
      authoritative dedupe bookkeeping.
- [x] 1.2.1 Define how document replacement, restore, and page-identity changes
      reset, remap, or re-epoch ledger state so history and authoritative
      dedupe never outlive the committed document snapshot.
- [x] 1.2.2 Document and implement the default policy that full document
      replacement starts a new authoritative dedupe epoch and drops
      incompatible undo or redo entries unless an explicit remapping contract
      exists.
- [x] 1.3 Choose and document the initial structural-sharing strategy for
      immutable commits, starting with shallow partition replacement such as
      `copyWith`-style updates unless profiling requires stronger persistent
      structures.
- [x] 1.4 Refactor `InkEditorController` so one controller-owned current state
      plus commit ledger become the authoritative source for document, tool,
      selection, preview, and revision data.
- [x] 1.5 Add controller read and update surfaces or equivalent internal
      structure that enforce immutable committed snapshots, internal pending
      drafts, shell-facing projection adapters, and root-type state storage.

## 2. Mutation Pipeline And Execution Lanes
- [x] 2.1 Introduce root command and transform abstractions such as
      `EditorCommand` and `EditorTransform`.
- [x] 2.2 Implement the hot-path ink commands first for stroke commit, erase,
      and related preview-to-commit transitions that currently mutate
      controller fields directly.
- [x] 2.3 Implement the remaining ink-specific command families for tool,
      selection, page, restore, and authoritative replay flows.
- [x] 2.4 Add update-tag or equivalent provenance surfaces for history merge,
      history push, restore, and authoritative replay semantics.
- [x] 2.5 Add transform hook surfaces so derived updates such as smoothing,
      dirty-region calculation, history merge, and selection transfer complete
      before commit in a documented deterministic order.
- [x] 2.6 Define controller lifecycle guards so only one transactional mutation
      is in flight and reentrant or late commands are rejected with typed
      outcomes.
- [x] 2.7 Keep `InkEditorEventRuntime` post-commit only so runtime listeners and
      stream observers never own or patch authoritative editor state directly.
- [x] 2.7.1 Narrow runtime publication so frame dispatch remains
      controller-private or behind an observer-only runtime facade.
- [x] 2.7.2 Reserve or introduce an `EditorObserverRuntime`-style root contract
      for shell-facing observer access during the migration away from the
      publish-capable runtime surface.
- [x] 2.8 Introduce an `EditorCommandResult` root contract plus ink-specific
      concrete result types so command outcomes stay extensible without forcing
      ink-shaped payload fields into the root pipeline.

## 3. Realtime Input, Validation, And Deferred Consumption
- [x] 3.1 Introduce an interaction-state-backed raw trace recorder or equivalent
      recording boundary for high-frequency pen samples with bounded retention.
- [x] 3.2 Ensure pen preview updates stay on the realtime interaction path while
      public events remain focused on committed mutations and lifecycle
      boundaries.
- [x] 3.3 Add a monotonic cursor- or range-based consumption contract for slow
      consumers such as replay, diagnostics, or recognition workers, including
      overflow or gap reporting.
- [x] 3.4 Add a validated authoritative ingress for replay, restore, and future
      sync envelopes before they enter the shared root command path.
- [x] 3.4.1 Add schema-version validation and explicit migration or rejection
      for restored or imported serialized payloads.
- [x] 3.4.2 Add session or document provenance binding checks so authoritative
      envelopes cannot mutate the wrong editor session.
- [x] 3.4.3 Define whether validated restore or replay batches can flush one
      projection boundary instead of one flush per item.
- [x] 3.5 Define teardown behavior for deferred consumers so recorder reads
      receive a terminal or gap indicator instead of touching disposed session
      state after controller shutdown.
- [x] 3.6 Restrict sample-level runtime raw traces to explicit diagnostics
      boundaries unless a later capability broadens them for non-debug slow
      consumers.
- [x] 3.7 Add structured rejection diagnostics with correlation metadata while
      keeping default runtime logs redacted from full stroke payloads and raw
      point traces.

## 4. Migration And Validation
- [x] 4.1 Preserve or adapt existing controller-facing shell projections such as
      `uiStateListenable`, canvas invalidation, and command-style methods during
      the refactor.
- [x] 4.1.1 Keep compatibility wrappers for existing public result types such as
      `InkEditorCommandResult` until downstream callers get an explicit
      deprecation path.
- [x] 4.2 Add tests that root state-management code stores and transports
      `EditorState`-family contracts while ink-specific behavior narrows to
      concrete subclasses only where needed.
- [x] 4.3 Add unit tests for state partitioning, atomic state plus ledger
      commits, command commit visibility, and transform-before-runtime ordering.
- [x] 4.4 Add tests for pen preview versus durable stroke commit boundaries,
      deferred raw-trace consumption, and recorder overflow or cursor semantics.
- [x] 4.5 Add tests that unchanged partitions preserve identity or equivalent
      structural-sharing guarantees where the implementation exposes those
      semantics, and that projection adapters use those guarantees for
      invalidation.
- [x] 4.6 Add tests for authoritative ingress validation, stale or duplicate
      rejection, restore validation, and reentrant command rejection.
- [x] 4.6.1 Add tests for schema-version migration or rejection and for wrong
      session or document provenance on authoritative envelopes.
- [x] 4.7 Add tests for deferred-consumer termination on dispose and for
      deterministic transform ordering where multiple transforms participate in
      one transaction.
- [x] 4.7.1 Add tests that mid-frame component disposal or unsubscription
      suppresses later callbacks in the same runtime frame.
- [x] 4.8 Update controller, runtime, and widget coverage that depends on direct
      controller fields so it validates the new state architecture and
      projection adapters.
- [x] 4.8.1 Add tests that shell-facing compatibility adapters remain available
      during migration and that default diagnostics stay redacted while
      rejected commands remain observable.
- [x] 4.9 Run `flutter analyze` and targeted `flutter test` coverage for the
      affected ink-core and runtime paths.
