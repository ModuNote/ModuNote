# json-rpc-script-runtime Specification

## Purpose
TBD - created by archiving change add-json-rpc-script-runtime-panel. Update Purpose after archive.
## Requirements
### Requirement: Workbench-owned script runtime lifecycle
The system SHALL manage Python and JavaScript runtime hosts through a
workbench-owned runtime controller that is separate from editor session state
and drawing input paths.

#### Scenario: Start a runtime host
- **WHEN** the user opens the runtime console and requests execution for a
  supported language
- **THEN** the workbench SHALL start or reuse a runtime host for that language
- **AND** runtime lifecycle state SHALL be tracked outside `WorkspaceBloc`
- **AND** runtime process handles, embedded interpreter handles, and transport
  objects SHALL NOT be stored in `WorkspaceState`

#### Scenario: Dispose runtime hosts with the workspace
- **WHEN** the active workspace is shut down or the runtime panel is disposed
- **THEN** the workbench SHALL dispose active runtime hosts
- **AND** host disposal SHALL cancel in-flight execution before releasing
  transport resources
- **AND** duplicate disposal attempts SHALL be safe no-ops

### Requirement: JSON-RPC runtime protocol
The system SHALL use JSON-RPC 2.0 compatible messages as the app-to-runtime
protocol for initialization, execution, cancellation, disposal, status checks,
output, and diagnostics.

#### Scenario: Execute script through JSON-RPC
- **WHEN** the user runs Python or JavaScript code from the runtime console
- **THEN** the app SHALL send a JSON-RPC execution request containing the
  selected language, code, execution identifier, workspace scope, and timeout
- **AND** the runtime host SHALL return a structured completion result or a
  structured JSON-RPC error
- **AND** the app SHALL correlate the result with the original execution
  request before updating runtime UI state

#### Scenario: Receive runtime notifications
- **WHEN** a runtime host produces stdout, stderr, diagnostics, start, or finish
  events during execution
- **THEN** the host SHALL deliver those events as structured runtime
  notifications
- **AND** the app SHALL append those notifications to the matching execution
  output history without treating them as editor events

#### Scenario: Handle malformed protocol input
- **WHEN** the app receives malformed JSON-RPC data or a response that cannot be
  correlated to an active request
- **THEN** the runtime controller SHALL surface a typed protocol diagnostic
- **AND** the editor session state SHALL remain unchanged
- **AND** the affected runtime host MAY be restarted or marked unavailable

### Requirement: Isolated JSON-RPC control channel
The system SHALL keep JSON-RPC control messages isolated from arbitrary user
script output so runtime stdout or stderr cannot corrupt the app-to-runtime
protocol.

#### Scenario: Capture user output without corrupting JSON-RPC
- **WHEN** Python or JavaScript user code writes to stdout or stderr
- **THEN** the runtime host SHALL capture that output and forward it through
  structured `runtime.output` notifications
- **AND** user output SHALL NOT be written unframed onto the JSON-RPC control
  stream
- **AND** malformed user output SHALL NOT be parsed as JSON-RPC protocol data

#### Scenario: Drain host diagnostics
- **WHEN** a desktop subprocess host writes host-level diagnostics to stderr
- **THEN** the app SHALL continuously drain that stream
- **AND** it SHALL surface diagnostics through typed runtime diagnostic entries
- **AND** stderr backpressure SHALL NOT block runtime shutdown or completion

### Requirement: Runtime execution control
The system SHALL provide explicit execution control for long-running or failed
script execution, including timeout, cancellation, and visible failure states.

#### Scenario: Cancel an active execution
- **WHEN** the user cancels an active script execution
- **THEN** the app SHALL send a cancellation request to the matching runtime
  host when the host is still reachable
- **AND** the runtime state SHALL transition to a cancelled or idle state after
  the host acknowledges cancellation or is terminated
- **AND** later output from the cancelled execution SHALL be ignored or marked
  stale

#### Scenario: Enforce execution timeout
- **WHEN** a script execution exceeds its configured timeout
- **THEN** the app SHALL mark the execution as timed out
- **AND** the runtime host SHALL be asked to cancel or terminate the active
  execution
- **AND** the user SHALL see a diagnostic that identifies the timeout without
  exposing sensitive environment values

### Requirement: Runtime host adapter replaceability
The system SHALL hide interpreter-specific details behind runtime host adapters
so desktop subprocess hosts and future embedded hosts can implement the same
workbench-facing contract.

#### Scenario: Use a desktop subprocess host
- **WHEN** the app runs on a desktop platform with subprocess execution enabled
- **THEN** the Python or JavaScript runtime adapter MAY launch a local runtime
  host process
- **AND** the adapter SHALL expose only the typed runtime host contract to the
  workbench controller
- **AND** process IO details SHALL remain outside UI widgets and contribution
  descriptors

#### Scenario: Reserve an embedded runtime path
- **WHEN** a future platform cannot or should not launch subprocesses
- **THEN** an embedded Python or JavaScript adapter MAY provide the same
  runtime host contract through sockets, WebSockets, or an in-process bridge
- **AND** the runtime console UI SHALL NOT need to change for that transport
  replacement

### Requirement: Runtime workspace execution policy
The system SHALL treat first-stage desktop script execution as trusted local
code execution with explicit environment constraints, not as a filesystem
sandbox.

#### Scenario: Prepare a trusted local execution environment
- **WHEN** the app builds a runtime execution request for a desktop subprocess
  host
- **THEN** it SHALL set the runtime working directory to the active workspace or
  collection root
- **AND** it SHALL identify the workspace root in the execution request
- **AND** it SHALL NOT claim that subprocess code is prevented from reading
  files outside that directory
- **AND** it SHALL pass environment variables through an allowlist rather than
  blindly inheriting the full app environment
- **AND** it SHALL include a timeout or cancellation policy in the execution
  request

#### Scenario: Restrict app-provided workspace APIs
- **WHEN** a runtime host calls an app-provided workspace file API
- **THEN** the app SHALL normalize and validate requested paths against the
  active workspace or collection root
- **AND** it SHALL reject path traversal, absolute paths outside the workspace,
  and symlink escapes when that API is implemented
- **AND** rejecting a workspace file API call SHALL NOT terminate the active
  editor session

#### Scenario: Reject unsupported runtime access
- **WHEN** a script or runtime host requests a workbench API that is not enabled
  for the current milestone
- **THEN** the app SHALL reject the request with a structured JSON-RPC error
- **AND** the rejection SHALL NOT mutate editor state
- **AND** the runtime panel SHALL display a diagnostic suitable for user-facing
  troubleshooting

### Requirement: Runtime console user interface
The system SHALL expose a workspace bottom-panel console for selecting a
language, entering code, running or cancelling execution, and reading structured
output history.

#### Scenario: Render the runtime console
- **WHEN** a ready workspace displays an eligible runtime console contribution
- **THEN** the bottom panel SHALL show Python and JavaScript language options
- **AND** it SHALL show execution controls, runtime status, and output history
- **AND** it SHALL remain visually separate from the editor canvas hot path

#### Scenario: Show execution output
- **WHEN** a runtime execution emits output, a result, or a diagnostic
- **THEN** the runtime console SHALL append an ordered entry to the output
  history
- **AND** stdout, stderr, results, and diagnostics SHALL be distinguishable in
  the UI
- **AND** long output SHALL remain scrollable without resizing the editor canvas
  unpredictably

### Requirement: Extension TypeScript execution remains separate from the runtime console
The system SHALL treat npm/TypeScript extension authoring and HTML widget
execution as a separate extension-host concern rather than overloading the
existing runtime console execution state.

#### Scenario: Load prebuilt TypeScript widget output
- **WHEN** the extension host activates a TypeScript-authored extension package
  whose widget code has already been built to JavaScript and HTML assets
- **THEN** the host SHALL load the prebuilt widget assets through the extension
  HTML widget host
- **AND** it SHALL NOT create a runtime console execution record, output
  history entry, or active script execution for that widget load
- **AND** runtime console run, cancel, timeout, and output state SHALL remain
  scoped to user-initiated console execution

#### Scenario: Reserve future background extension execution
- **WHEN** a future proposal enables background extension JavaScript execution
  through JSON-RPC or another adapter
- **THEN** that execution SHALL use an extension-specific lifecycle and
  permission model
- **AND** it SHALL NOT reuse runtime console UI state as the source of truth for
  extension activation, command permissions, or widget bridge subscriptions

### Requirement: Platform-Gated Process Runtime Availability
The system SHALL expose process-backed JSON-RPC script runtime execution only
on platforms where launching and supervising local subprocess runtime hosts is
supported.

#### Scenario: Disable process runtime on mobile
- **WHEN** the app runs on iPadOS, iOS, Android, or another platform that cannot
  launch local runtime host subprocesses
- **THEN** the workbench SHALL NOT attempt to start Python or JavaScript
  subprocess runtime hosts
- **AND** the runtime console contribution SHALL be hidden or rendered as a
  clearly unavailable surface
- **AND** no runtime UI action on that platform SHALL call the process-backed
  transport starter

#### Scenario: Keep desktop subprocess runtime available
- **WHEN** the app runs on a supported desktop platform with subprocess runtime
  execution enabled
- **THEN** the existing JSON-RPC runtime console MAY launch Python or JavaScript
  host processes through the workbench runtime adapter
- **AND** the adapter SHALL continue to enforce timeout, cancellation,
  diagnostics, and allowlisted environment behavior

#### Scenario: Report runtime unavailability honestly
- **WHEN** a user or contribution tries to access process-backed runtime
  execution on an unsupported platform
- **THEN** the system SHALL return or display a structured unavailable reason
- **AND** it SHALL NOT claim that code execution started
- **AND** editor state and extension widget sessions SHALL remain unchanged

