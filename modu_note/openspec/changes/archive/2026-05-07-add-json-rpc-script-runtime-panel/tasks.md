## 1. Proposal Approval
- [x] 1.1 Review and approve the JSON-RPC runtime scope, assumptions, and open
      questions.
- [x] 1.2 Decide the first JavaScript host target: Node.js subprocess or
      QuickJS-style lightweight runtime.
- [x] 1.3 Decide whether the first Python host discovers a local interpreter or
      bundles an interpreter with the app.

## 2. Runtime Contracts
- [x] 2.1 Add typed runtime language, request, response, output, diagnostic,
      lifecycle, and execution result models with public API doc comments.
- [x] 2.2 Add a runtime host interface and host registry with explicit return
      types and injectable dependencies.
- [x] 2.3 Add a JSON-RPC client adapter over a fakeable transport boundary.
- [x] 2.4 Add tests for request id correlation, notifications, protocol errors,
      timeout, cancellation, and host disposal.

## 3. Desktop Host Adapters
- [x] 3.1 Add a desktop process transport that drains protocol and diagnostic
      streams without blocking.
- [x] 3.2 Add the first Python JSON-RPC host script and host adapter.
- [x] 3.3 Add the first JavaScript JSON-RPC host script and host adapter.
- [x] 3.4 Add host smoke tests or integration fixtures that execute simple
      Python and JavaScript snippets when interpreters are available.

## 4. Runtime Safety Policy
- [x] 4.1 Add tests that desktop subprocess requests set the working directory
      to the active workspace or collection root without claiming filesystem
      sandboxing.
- [x] 4.2 Add tests that runtime environment variables are built from an
      allowlist and do not inherit sensitive process environment values by
      default.
- [x] 4.3 Add tests that unsupported app or workbench API calls return
      structured JSON-RPC errors and do not mutate editor state.
- [x] 4.4 Add tests that timeout diagnostics redact environment values and
      include enough execution context for troubleshooting.
- [x] 4.5 Add tests that user stdout and stderr are delivered as structured
      output notifications and cannot corrupt the JSON-RPC control channel.

## 5. Workbench Runtime State
- [x] 5.1 Add a `ScriptRuntimeBloc` or equivalent controller outside
      `WorkspaceBloc`.
- [x] 5.2 Route run, cancel, language selection, host startup, host shutdown,
      output, and diagnostics through typed runtime events and state.
- [x] 5.3 Ensure workspace shutdown disposes active runtime hosts without
      putting runtime process handles in `WorkspaceState`.
- [x] 5.4 Add bloc or controller tests for ready, running, failed, cancelled,
      timed out, and disposed states.

## 6. Bottom Panel UI
- [x] 6.1 Register a first-party runtime console bottom-panel contribution.
- [x] 6.2 Extend the workbench layout adapter to render an optional bottom panel
      below the editor region.
- [x] 6.3 Add the runtime console panel widget with language selection, code
      input, run/cancel controls, status, and output history.
- [x] 6.4 Add widget tests for default rendering, language switching, run/cancel
      state, output rendering, and error display.

## 7. Boundary And Documentation
- [x] 7.1 Update architecture docs and maintainer guidance to place runtime
      workbench code under `workbench/runtime`.
- [x] 7.2 Add or update architecture tests so runtime host implementations do
      not leak into `editor_core/`, `contributions/`, or layout contracts.
- [x] 7.3 Document desktop-first limitations and later embedded runtime adapter
      options.

## 8. Validation
- [x] 8.1 Run `dart format` on changed Dart files.
- [x] 8.2 Run `flutter analyze`.
- [x] 8.3 Run focused runtime, layout, workspace widget, and architecture tests.
- [x] 8.4 Run the broader Flutter test suite relevant to workbench behavior.
