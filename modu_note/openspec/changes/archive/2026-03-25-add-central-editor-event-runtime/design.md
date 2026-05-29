## Context

The current editor event seam is `InkEditorEventPublisher`, backed by three
broadcast streams. The controller constructs it by default and publishes raw,
internal, and public events directly. That keeps the MVP small, but it leaves
important architecture questions unresolved:

- who owns the listener lifecycle for a workspace session
- how future extensions attach without raw stream wiring inside the shell
- where logging policy, filtering, and ordering are decided
- how one failing listener is isolated from other listeners and the editor
- how to keep hot-path raw/internal observation opt-in without fragmenting the
  event surface

The user direction is also clear: future features should be able to subscribe
to editor events through a central manager, and the controller should notify
that manager instead of distributing directly to listeners.

## Goals / Non-Goals

- Goals:
  - Introduce a central editor event runtime manager per workspace session
  - Keep the existing raw/internal/public channel split
  - Support both simple stream observation and richer managed components
  - Add explicit lifecycle hooks for event-driven editor components
  - Centralize debug logging and channel-level log filtering
  - Guarantee deterministic dispatch ordering and safe teardown
  - Ensure listener failures do not break committed editor mutations
- Non-Goals:
  - Build a remote extension host or cross-process plugin sandbox
  - Turn every raw sample into a public event
  - Redesign the public event payload schema in this change
  - Introduce network sync transport in the same milestone

## Decisions

### Decision: Replace the thin publisher seam with a runtime manager

The editor will move from a passive publisher model to an active runtime
manager model:

- `InkEditorController` remains the source of document mutations and input
  processing
- `InkEditorEventRuntime` becomes the central owner of delivery policy,
  listener registration, lifecycle coordination, logging, and teardown
- shells, overlays, analytics hooks, and future extension components subscribe
  through the runtime instead of wiring directly to controller-local streams

The runtime may still expose streams for compatibility and simple observation,
but those streams become one output surface of the runtime rather than the
runtime itself.

### Decision: Dispatch editor output as runtime-managed frames

One controller action can generate multiple outputs across multiple channels.
For example, a stroke commit can produce:

- internal lifecycle signals
- optional raw trace terminal boundaries
- one or more public mutation events

Instead of treating those as unrelated writes, the controller should submit
them as one runtime-managed dispatch frame. A frame groups the outputs from one
editor command or input boundary and allows the runtime to provide:

- `beforeDispatch(frame)` and `afterDispatch(frame)` lifecycle hooks
- stable per-frame ordering
- centralized logging and diagnostics once per frame
- future tracing or correlation without retrofitting every controller method

The first implementation may keep channel-specific helper methods internally,
but the public contract should be frame-oriented.

### Decision: Support both managed components and simple streams

The runtime should serve two consumer shapes:

- simple observers that only need `raw`, `internal`, or `public` streams
- managed components that need lifecycle hooks and filtered delivery

This prevents over-engineering basic tests or simple shell wiring while still
giving the project a clean extension seam.

Managed components should register with:

- channel interests: `raw`, `internal`, `public`
- optional event-name or scope filters for public events
- a priority value for deterministic ordering

The runtime returns a disposal handle so unsubscription is explicit and safe.

Compatibility stream surfaces are part of the contract, not an incidental
implementation detail. Existing controller tests, widgets, and lightweight
diagnostics code can keep observing `raw`, `internal`, and `public` streams
through the runtime while richer components adopt the managed lifecycle API.

### Decision: Add engine-style lifecycle hooks for managed components

The runtime will provide explicit lifecycle boundaries inspired by
component-oriented runtimes:

- `attach`: component is registered with the runtime
- `activate`: component becomes active for the current editor session
- `beforeDispatch(frame)`: component can prepare for one frame
- `onEvent(...)`: component receives matching channel events
- `afterDispatch(frame)`: component observes frame completion
- `deactivate`: runtime session is shutting down
- `detach`: component is removed or runtime is disposed

The hooks are intentionally limited. Components remain observers and
coordinators; durable editor mutations still go through controller commands.

Lifecycle hooks apply to frame-managed delivery for `internal` and `public`
channel outputs. Raw traces remain opt-in diagnostics and should not force a
`beforeDispatch` or `afterDispatch` callback for every raw-only sample frame.
When a dispatch frame contains raw traces alongside internal or public events,
the lifecycle boundary applies once to the full frame, not once per raw trace.

### Decision: Keep raw/internal observation opt-in and lightweight

Raw traces and internal signals are hot-path surfaces. The runtime should not
turn them into a default extension firehose. The design therefore requires:

- raw/internal subscriptions must be explicit
- public-only components must not receive raw/internal traffic
- default shells and future extension work should prefer public events unless
  they truly need hot-path observation

This preserves the current performance intent while still allowing specialized
tools such as replay, diagnostics, or live preview helpers to opt in.

For compatibility, the first runtime implementation should preserve current
channel timing semantics unless a later approved change says otherwise:

- `raw` and `internal` stream surfaces remain synchronous
- `public` stream surfaces remain asynchronous

This keeps existing test timing and shell behavior stable during the runtime
migration.

### Decision: Centralize logging in the runtime

Logging policy should not live inside individual emitters. The runtime will own:

- whether event logging is enabled at all
- minimum log level thresholds
- per-channel default levels
- the concrete sink such as `dart:developer.log`

This keeps the decision in one place and lets the host configure development,
test, and release behavior consistently.

### Decision: Fail listeners safely and continue dispatch

Managed listeners are not trusted to be perfect. When one listener throws or a
stream consumer is disposed late, the runtime must:

- isolate the failure from the editor mutation that already committed
- continue dispatching to other eligible listeners
- record the failure through the runtime diagnostic logging path
- allow redundant disposal or teardown to become a safe no-op

The runtime must not let observer bugs corrupt controller state.

### Decision: Use deterministic ordering

Listener ordering must be explicit so overlays, analytics, and future sync or
presentation components do not depend on incidental registration timing.

Dispatch order will be:

1. higher priority first
2. within the same priority, earlier registration first

The same rule applies within each channel delivery pass for one frame.

## Architecture Sketch

### Core flow

1. The controller performs input validation and document mutation.
2. The controller builds a dispatch frame containing any raw traces, internal
   signals, and public events produced by that action.
3. The controller submits the frame to the session runtime.
4. The runtime:
   - logs the frame according to centralized policy
   - notifies managed components through lifecycle hooks
   - fans out channel events to filtered subscribers in deterministic order
   - updates any stream surfaces exposed for simple observers
5. The runtime records listener failures without aborting other delivery.

### Proposed runtime types

- `InkEditorEventRuntime`
  - central session manager interface
- `InkEditorEventDispatchFrame`
  - grouped outputs from one command or input boundary
- `InkEditorEventComponent`
  - managed subscriber with lifecycle hooks
- `InkEditorEventSubscription`
  - disposal handle returned from registration
- `InkEditorEventFilter`
  - channel and event-name/scope filtering contract
- `InkEditorEventLogPolicy`
  - centralized logging configuration

The existing `InkEditorEventPublisher` will become a temporary internal
compatibility adapter under the runtime during migration. The controller should
stop depending on it directly. Once runtime-backed stream surfaces fully
replace controller-facing publisher usage, the standalone publisher seam can be
reduced or removed in a follow-up cleanup change.

## Risks / Trade-offs

- The runtime adds architecture surface area.
  - Mitigation: keep the contract focused on in-process delivery and do not mix
    transport concerns into this change.
- Lifecycle hooks can be abused as a backdoor mutation system.
  - Mitigation: keep specs explicit that durable state changes still belong to
    controller commands.
- Deterministic ordering introduces priority rules that consumers must respect.
  - Mitigation: keep the rule small and document it clearly.
- Frame dispatch is more structured than the current direct publish calls.
  - Mitigation: allow implementation to adapt existing helpers incrementally as
    long as the external contract becomes runtime-managed.

## Migration Plan

1. Introduce runtime contracts alongside the current publisher seam.
2. Add runtime-managed stream surfaces so current tests and widgets can keep
   observing events without immediate large-scale rewrites.
3. Refactor controller publish helpers to build and submit dispatch frames to
   the runtime.
4. Move debug logging policy into the runtime and remove channel logging from
   direct controller emit paths.
5. Add managed component registration and lifecycle hooks for future extension
   consumers.
6. Migrate workspace construction to own a single runtime instance per editor
   session.
7. Preserve current synchronous `raw` and `internal` stream timing plus
   asynchronous `public` timing while existing tests and widgets migrate.
8. Validate ordering, filtering, teardown, failure isolation, and compatibility
   stream behavior with tests before allowing new extension-style components to
   depend on the seam.
