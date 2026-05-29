## 1. Specification And Runtime Contract
- [x] 1.1 Add the `editor-event-runtime` capability and align
      `editor-interaction-pipeline` so event delivery is owned by a central
      runtime manager.
- [x] 1.2 Define the runtime contracts for dispatch frames, managed components,
      filters, lifecycle hooks, subscription disposal, and centralized log
      policy.
- [x] 1.3 Resolve and document the runtime dispatch timing contract so `raw`
      and `internal` remain synchronous while `public` remains asynchronous for
      compatibility in this migration.

## 2. Runtime Core Implementation
- [x] 2.1 Introduce `InkEditorEventRuntime` and a default in-process runtime
      implementation that owns raw, internal, and public channel dispatch for
      one editor session.
- [x] 2.2 Implement `InkEditorEventDispatchFrame` handling so one controller
      action can dispatch grouped raw traces, internal signals, and public
      events through one managed runtime pass.
- [x] 2.3 Add runtime-managed component registration with deterministic
      priority ordering, channel filtering, lifecycle callbacks, and safe
      unsubscription.
- [x] 2.4 Move event debug logging and per-channel log-level filtering into the
      runtime so logging policy is configured centrally instead of per emitter.
- [x] 2.5 Ensure listener failures, late disposal, and duplicate unsubscribe
      calls are isolated and cannot break committed editor mutations or runtime
      teardown.

## 3. Controller And Workspace Migration
- [x] 3.1 Refactor `InkEditorController` so it reports dispatch frames to the
      runtime instead of writing directly to a standalone publisher.
- [x] 3.2 Preserve simple stream observation by exposing `raw`, `internal`, and
      `public` streams from the runtime for tests and lightweight shell code.
- [x] 3.3 Update workspace/session construction so one runtime instance is
      created, owned, and disposed together with the editor session.
- [x] 3.4 Migrate existing controller and widget tests that observe event
      streams so they consume runtime-provided stream surfaces or equivalent
      runtime-backed controller accessors.

## 4. Validation
- [x] 4.1 Add unit tests for runtime ordering, filters, lifecycle hooks, and
      frame dispatch behavior.
- [x] 4.2 Add unit tests proving listener failures are logged and isolated
      without corrupting controller state or preventing other listeners from
      receiving events.
- [x] 4.3 Add tests for centralized log-policy behavior and debug/release-safe
      defaults.
- [x] 4.4 Run `flutter analyze` and targeted `flutter test` coverage for
      runtime-backed stream compatibility, tool selection, stroke commit,
      erase, and session disposal.
- [x] 4.5 Run a manual workspace smoke checklist covering runtime creation,
      tool selection, stroke commit, erase, event observation, and session
      disposal.
