# Design: JSON-RPC script runtime panel

## Context
The workbench already separates editor core, workspace orchestration,
contribution descriptors, and the panes layout adapter. A script runtime panel
must fit those boundaries: it is a workbench feature, not an editor-core input
feature, and it must not put high-frequency drawing events or process IO inside
`WorkspaceBloc`.

The desired user-facing surface is a workspace bottom panel that can run Python
and JavaScript. The desired integration boundary is JSON-RPC so the app can
communicate with runtimes through a language-neutral protocol.

## Goals
- Provide a bottom-panel runtime console for Python and JavaScript execution.
- Use JSON-RPC 2.0 as the app-to-runtime protocol.
- Keep runtime lifecycle, execution state, cancellation, diagnostics, and output
  testable without launching real interpreters in most unit tests.
- Allow desktop subprocess hosts first while preserving a path for embedded
  runtimes on mobile.
- Keep runtime transport and interpreter choices out of `editor_core/`,
  `contributions/`, and layout descriptor contracts.

## Non-Goals
- No plugin marketplace, extension signing, or third-party package distribution
  in this change.
- No direct mutation authority from scripts into editor state in the first
  milestone.
- No notebook kernel protocol compatibility in the first milestone.
- No mobile embedded Python or JavaScript implementation is required for the
  first milestone.
- No package manager UI for `pip` or `npm` in the first milestone.

## Architecture
The proposed layering is:

```text
Workspace bottom panel UI
  -> ScriptRuntimeBloc or equivalent workbench runtime controller
    -> ScriptRuntimeService
      -> RuntimeHostRegistry
        -> PythonRuntimeHost
        -> JavaScriptRuntimeHost
          -> JsonRpcRuntimeClient
            -> RuntimeTransport
              -> desktop subprocess stdio host
              -> future embedded or socket-backed host
```

The workbench owns the runtime controller and runtime lifecycle. `WorkspaceBloc`
continues to own editor session lifecycle and shell state only. Runtime state is
separate so long-running script execution does not rebuild or confuse editor
session truth.

## Runtime Host Strategy
The first implementation should define a small typed host interface before
selecting concrete packages:

- `RuntimeHost` starts, stops, and reports availability for one language.
- `JsonRpcRuntimeClient` sends typed requests and receives typed notifications.
- `RuntimeTransport` owns byte or message IO and is replaceable for tests.

For desktop, the default transport should launch a process and communicate over
stdio or an equivalent framed local channel. Python can run a `host.py` script.
JavaScript can run a `host.mjs` script through Node.js or a QuickJS wrapper.

For future mobile support, the same host interface can be backed by an embedded
Python runtime such as `serious_python` or by an embedded JavaScript runtime such
as `flutter_js` or a platform JavaScriptCore bridge. Those implementations may
use loopback sockets, WebSockets, or an in-process message bridge while keeping
the workbench-facing JSON-RPC model stable.

## JSON-RPC Protocol Shape
The protocol should start with a small method set:

- `runtime.initialize`
- `runtime.execute`
- `runtime.cancel`
- `runtime.dispose`
- `runtime.ping`

Execution requests should include:

- language
- code
- working directory or workspace root token
- timeout
- execution id

Runtime-to-app notifications should include:

- `runtime.output`
- `runtime.executionStarted`
- `runtime.executionFinished`
- `runtime.diagnostic`

The host must not mix arbitrary user `print` output with JSON-RPC control
messages. A safe first-stage design is to reserve the control channel for
JSON-RPC, capture user stdout and stderr inside the host, forward user output
through structured `runtime.output` notifications, and separately drain
host-level process stderr for diagnostics.

## Package Choices
The first implementation uses a small in-repo JSON-RPC adapter for request id
correlation, response/error handling, notifications, and unsupported method
responses. This keeps the first-stage protocol surface predictable over the
line-oriented runtime host channel and avoids coupling tests to package-level
peer behavior.

`process_run` is optional. It can help discover executables, but long-running
runtime hosts should be controlled through an explicit process abstraction so
the app can start, cancel, drain output, observe exit codes, and dispose hosts
reliably.

Python embedding packages should not be selected as the default first step
unless mobile support becomes the milestone target. `serious_python` is a
candidate for a later embedded adapter because it expects the Flutter app to
communicate with a Python app through an API such as sockets, REST, files, or
SQLite rather than direct function calls.

JavaScript embedding packages should be evaluated based on the target runtime
contract. Node.js is better for desktop compatibility with Node modules.
QuickJS or JavaScriptCore-backed packages are better for mobile-friendly
lightweight script execution.

## Security And Policy
The first implementation must treat script execution as trusted local code
execution, not as a filesystem sandbox. It should still apply explicit
constraints:

- execution is opt-in from the runtime panel;
- runtime requests set the working directory to the active workspace or
  collection root;
- app-provided workspace APIs validate paths against the active workspace or
  collection root when those APIs are implemented;
- environment variables use an allowlist rather than inheriting all app
  environment values;
- execution has a timeout and a visible cancellation path;
- runtime diagnostics redact sensitive values by default;
- script execution failures never mutate editor state directly.

This is not a complete sandbox. The product should present it as a local
workspace runtime, not as a safe untrusted-code environment.

## UI Model
The bottom panel should provide:

- language selector for Python and JavaScript;
- code input area;
- run and cancel controls;
- runtime status;
- output history with stdout, stderr, result, and diagnostic entries;
- compact fallback behavior when the viewport is too small.

The panel should be rendered through a workbench contribution with
`bottomPanel` placement. The layout adapter chooses the slot; the descriptor
does not store split sizes, pane controllers, process handles, or runtime state.

## Testing Strategy
- Unit test JSON-RPC request id handling, success responses, error responses,
  malformed messages, notifications, timeout, and cancellation.
- Unit test runtime lifecycle state transitions with fake transports and fake
  hosts.
- Widget test the bottom panel's language selection, run/cancel button states,
  output rendering, and failure display.
- Layout test that a bottom-panel contribution is selected and rendered without
  importing concrete panes types into contribution contracts.
- Architecture test that runtime host implementations do not enter
  `editor_core/` and that `contributions/` remains runtime-implementation-free.

## Risks And Trade-Offs
- Bundling interpreters increases app size and platform packaging complexity.
  The first milestone can discover local executables while the host interface
  leaves bundling as a later decision.
- Node.js and QuickJS have different compatibility profiles. The first
  implementation should choose one explicitly and document the limitation.
- Python subprocesses are powerful but not sandboxed. Permissions and UX must
  be honest about local execution.
- Stdio JSON-RPC is simple but easy to corrupt if user output writes to the same
  stream. The implementation must frame output or forward it through structured
  notifications.
