# Change: Add JSON-RPC script runtime panel

## Why
ModuNote needs a workspace bottom panel where users can run Python or
JavaScript snippets and let those runtimes communicate with the Flutter app
through a stable protocol. The current workbench has contribution and layout
boundaries, but it does not yet define a script runtime host, JSON-RPC
transport, or bottom-panel surface.

## What Changes
- Add a `json-rpc-script-runtime` capability for Python and JavaScript runtime
  hosts controlled by the workbench.
- Define JSON-RPC request, response, notification, cancellation, timeout, and
  diagnostics behavior for runtime execution.
- Add a first-stage workspace bottom panel that can display runtime status,
  language selection, execution controls, and output history.
- Keep runtime state outside `WorkspaceBloc` and outside the editor drawing hot
  path.
- Keep runtime implementation details behind replaceable host adapters so the
  first implementation can use desktop subprocesses while later mobile
  implementations can use embedded runtimes.
- Extend workbench contribution and layout specs so bottom-panel contributions
  can be selected without leaking concrete layout-engine state.

## Impact
- Affected specs:
  - `json-rpc-script-runtime`
  - `workbench-contribution-layer`
  - `workbench-layout-adapter`
  - `editor-code-organization`
- Affected code:
  - `lib/workbench/runtime/` for runtime models, bloc/service, host adapters,
    and JSON-RPC client transport.
  - `lib/workbench/workspace/widgets/` for the workspace bottom panel and
    runtime console UI.
  - `lib/workbench/workspace/workspace_contributions.dart` for first-party
    runtime panel registration.
  - `lib/workbench/layout/` for selecting and rendering a bottom panel slot.
  - `runtime_hosts/` for desktop Python and JavaScript JSON-RPC host scripts.
  - `test/workbench/runtime/`, `test/workbench/layout/`, and workspace widget
    tests for runtime behavior and panel rendering.

## Assumptions
- The first implementation targets Flutter desktop where subprocess runtime
  hosts can be launched from the app.
- Python and JavaScript execution are local developer/workspace tools, not a
  remote marketplace or untrusted extension distribution system.
- Mobile support is reserved through adapter boundaries, but the first change
  does not have to embed mobile runtimes.
- Runtime stdout/stderr and JSON-RPC protocol traffic must be separated or
  framed so user output cannot corrupt the control channel.

## Open Questions
- Whether the first milestone should bundle Python/Node/QuickJS binaries or
  discover installed executables from the developer machine.
- Whether JavaScript should start with Node.js compatibility or a smaller
  QuickJS-style runtime.
- Which workspace APIs, if any, scripts may call through JSON-RPC in the first
  milestone beyond execution, cancellation, diagnostics, and output delivery.
