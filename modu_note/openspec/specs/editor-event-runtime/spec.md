# editor-event-runtime Specification

## Purpose
TBD - created by archiving change add-central-editor-event-runtime. Update Purpose after archive.
## Requirements
### Requirement: Central event runtime ownership
The system SHALL route editor raw traces, internal signals, and public domain
events through a central editor event runtime that owns publication,
subscription, logging, and teardown policy for each editor workspace session.

#### Scenario: Submit a committed mutation frame to the runtime
- **WHEN** a controller command commits a stroke, erase, selection transform,
  tool-state change, or other editor action that produces event output
- **THEN** the controller SHALL submit the resulting event frame to the shared
  runtime instead of iterating listeners or writing directly to widget-managed
  broadcasters
- **AND** the runtime SHALL distribute the frame outputs to eligible
  subscribers through the configured channel surfaces
- **AND** listeners SHALL observe already-committed editor state as the
  authoritative result of the action

#### Scenario: Own one runtime per editor session
- **WHEN** the workspace creates an editor session
- **THEN** the host SHALL create one runtime instance for that session
- **AND** event consumers for that session SHALL attach through the runtime
  rather than through ad hoc controller-local stream ownership
- **AND** disposing the session SHALL dispose runtime-owned delivery resources

### Requirement: Frame-based dispatch lifecycle
The runtime SHALL treat the outputs from one controller command or input
boundary as a dispatch frame so managed subscribers can observe explicit
before/after dispatch boundaries around grouped channel delivery.

#### Scenario: Deliver one stroke commit as one runtime frame
- **WHEN** a stroke commit produces internal signals and one or more public
  events
- **THEN** the runtime SHALL process those outputs as one dispatch frame
- **AND** managed components that opt into lifecycle callbacks SHALL receive a
  pre-dispatch boundary before event delivery begins
- **AND** the same components SHALL receive a post-dispatch boundary after the
  frame finishes

#### Scenario: Keep frame boundaries independent across actions
- **WHEN** the user performs two separate editor actions in sequence
- **THEN** the runtime SHALL dispatch them as distinct frames in the same order
  the controller submitted them
- **AND** components SHALL be able to distinguish the end of the first action
  from the start of the second without inferring boundaries from event names

#### Scenario: Avoid lifecycle hook churn for raw-only trace delivery
- **WHEN** the runtime delivers a frame that contains only opt-in raw trace
  diagnostics and no internal or public channel outputs
- **THEN** the runtime MAY deliver the raw trace data without invoking managed
  component `beforeDispatch` or `afterDispatch` callbacks for that raw-only
  frame
- **AND** raw-only diagnostics SHALL remain observable through raw trace stream
  surfaces and raw-channel subscriptions

### Requirement: Runtime-exposed stream surfaces for lightweight observation
The runtime SHALL expose runtime-owned `raw`, `internal`, and `public` stream
surfaces for lightweight observers that do not need managed component
lifecycle hooks.

#### Scenario: Observe public events without registering a managed component
- **WHEN** a widget test, lightweight shell surface, or diagnostic helper only
  needs the public event stream
- **THEN** the runtime SHALL expose a public stream surface for that consumer
- **AND** the consumer SHALL not need to implement managed component lifecycle
  hooks just to observe public events

#### Scenario: Preserve current channel timing during migration
- **WHEN** the first runtime-backed implementation exposes compatibility stream
  surfaces
- **THEN** the `raw` and `internal` stream surfaces SHALL preserve synchronous
  delivery behavior
- **AND** the `public` stream surface SHALL preserve asynchronous delivery
  behavior
- **AND** the migration SHALL not silently change the timing contract relied on
  by existing tests and lightweight observers

### Requirement: Managed component lifecycle and filtered subscriptions
The runtime SHALL support managed event components and listener subscriptions
with explicit lifecycle boundaries, channel filters, and deterministic delivery
ordering.

#### Scenario: Register a public-only component
- **WHEN** a shell feature, analytics hook, or future extension registers a
  component that only requests public domain events
- **THEN** the runtime SHALL attach that component to the session lifecycle
- **AND** the component SHALL receive public events that match its declared
  filters
- **AND** the component SHALL NOT receive raw traces or internal signals unless
  it explicitly opts into those channels

#### Scenario: Order multiple components deterministically
- **WHEN** two or more eligible components observe the same runtime frame
- **THEN** the runtime SHALL deliver events in descending numeric priority
  order so a larger priority value runs before a smaller one
- **AND** components with the same priority SHALL receive delivery in
  registration order

#### Scenario: Dispatch a frame with no managed components
- **WHEN** the runtime receives a dispatch frame while no managed components
  are currently registered
- **THEN** the runtime SHALL still deliver that frame to any compatible stream
  observers
- **AND** the dispatch SHALL complete without treating the absence of managed
  components as an error

#### Scenario: Remove a component safely
- **WHEN** a component unsubscribes or the runtime disposes the current editor
  session
- **THEN** the runtime SHALL deactivate and detach that component exactly once
- **AND** duplicate disposal attempts SHALL become safe no-ops

### Requirement: Centralized event logging and diagnostics policy
The runtime SHALL centrally control whether editor event logging is enabled and
which channel events are emitted at which log level.

#### Scenario: Apply one runtime log policy to all channels
- **WHEN** the host configures debug logging for an editor session
- **THEN** the runtime SHALL apply the configured logging policy to raw,
  internal, and public channel delivery
- **AND** controller code and individual listeners SHALL not need to redefine
  per-emitter logging rules

#### Scenario: Suppress low-priority traces outside a debug session
- **WHEN** the runtime log policy disables debug tracing or raises the minimum
  accepted log level
- **THEN** matching low-priority channel logs SHALL be suppressed centrally
- **AND** the runtime SHALL continue delivering the actual editor events to
  subscribers

### Requirement: Fault-isolated dispatch and teardown
The runtime SHALL isolate subscriber failures and teardown edge cases from
editor mutation delivery so observer bugs cannot corrupt editor state.

#### Scenario: Continue dispatch after one listener fails
- **WHEN** an eligible listener throws while handling a runtime frame
- **THEN** the runtime SHALL record the failure through its diagnostic path
- **AND** the runtime SHALL continue delivering that frame to other eligible
  listeners
- **AND** the already-committed editor mutation SHALL remain authoritative

#### Scenario: Dispose after listeners are already gone
- **WHEN** the workspace disposes the runtime after some listeners already
  unsubscribed themselves
- **THEN** runtime teardown SHALL complete without throwing
- **AND** any already-released subscriptions SHALL not be treated as an error

### Requirement: Transactional managed component registration
The runtime SHALL treat managed component registration as an atomic lifecycle
operation so failed or late registration attempts cannot leave stale or
half-initialized registrations behind.

#### Scenario: Reject registration after runtime disposal
- **WHEN** a caller attempts to register a managed component after the session
  runtime has already been disposed
- **THEN** the runtime SHALL reject that registration without mutating the live
  registration set
- **AND** the runtime SHALL NOT return a live subscription that appears
  attached

#### Scenario: Roll back failed activation
- **WHEN** a managed component throws during `attach` or `activate`
- **THEN** the runtime SHALL treat the registration as failed
- **AND** it SHALL remove or avoid adding the corresponding registration before
  later dispatch frames run
- **AND** later dispatch SHALL NOT traverse that failed component as if it were
  active

### Requirement: Actionable and redacted runtime diagnostics
The runtime SHALL preserve actionable delivery diagnostics without exposing
stable event identifiers, payload-shape hints, or other correlatable metadata
by default in ordinary debug logs.

#### Scenario: Emit a default runtime failure log
- **WHEN** stream delivery or a managed component callback fails
- **THEN** the runtime SHALL emit a diagnostic that identifies the failing
  action and preserves actionable failure context such as the exception and
  usable stack-trace information
- **AND** the default diagnostic log SHALL omit stable event identifiers,
  document revisions, and payload-key lists unless an explicit verbose or
  structured diagnostic policy enables them

#### Scenario: Enable verbose diagnostics intentionally
- **WHEN** a host explicitly opts into deeper runtime diagnostics for local
  debugging or controlled support workflows
- **THEN** the runtime MAY include richer correlation or payload-shape details
- **AND** the opt-in path SHALL remain explicit rather than the default log
  behavior for all sessions

### Requirement: Extension event bridge consumes public runtime events only
The system SHALL connect extension widget event subscriptions to the editor
event runtime public channel and SHALL keep raw trace and internal signal
channels unavailable to extension widgets by default.

#### Scenario: Deliver a public event to an authorized extension widget
- **WHEN** an active extension widget subscribes to a public event allowed by
  its manifest capabilities
- **THEN** the extension bridge SHALL subscribe through the editor event
  runtime public stream or managed public-only component path
- **AND** matching public events SHALL be serialized and forwarded to the
  widget after the editor mutation has already committed
- **AND** bridge delivery failures SHALL be recorded as extension diagnostics
  without failing the editor runtime dispatch frame

#### Scenario: Prevent extension access to non-public channels
- **WHEN** an extension widget requests raw traces, internal signals, or
  sample-level input events
- **THEN** the bridge SHALL reject the request before registering any runtime
  listener
- **AND** the runtime SHALL continue delivering those channels only to eligible
  first-party or explicitly approved diagnostic consumers
