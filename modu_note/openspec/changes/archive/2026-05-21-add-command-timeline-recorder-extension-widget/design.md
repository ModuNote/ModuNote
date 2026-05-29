## Context
The current extension host discovers project-local npm packages under
`extensions/`, adapts enabled HTML panel contributions into the workbench
catalog, and renders panel content through the dedicated extension widget
layer. Extension widgets can execute approved public commands through
`moduNote.commands.execute` when the extension manifest declares the matching
command capabilities.

The requested recorder can be delivered as a self-contained extension widget by
recording the time at which the widget itself invokes existing undo/redo
commands. It does not need raw editor input, command-observation events, or a
background extension runtime.

## Goals / Non-Goals
- Goals:
  - Add a side-loaded TypeScript HTML widget that records widget-triggered
    editor commands with elapsed timestamps.
  - Support undo and redo command buttons that execute immediately and are
    recorded while recording is active.
  - Replay recorded commands with their original relative timing through the
    existing command bridge.
  - Keep recording and playback state inside the widget process.
  - Validate the widget with TypeScript-level tests and extension build checks.
- Non-Goals:
  - Record app toolbar commands executed outside the widget.
  - Record editor canvas raw pointer traces, handwriting strokes, or video.
  - Persist recordings to disk or synchronize them between sessions.
  - Add a new background extension runtime or privileged host API.

## Decisions
- Decision: Implement as a TypeScript HTML extension package.
  - Reason: This matches the existing `lecture-timer` extension package shape
    and exercises the current extension widget path.
- Decision: Record only widget-triggered commands in the first version.
  - Reason: The current bridge can execute commands but does not expose a host
    command execution event stream. Recording only widget-triggered commands
    keeps the feature implementable without host API changes.
- Decision: Store entries as `{ elapsedMs, commandId, arguments }`.
  - Reason: This keeps the timeline generic enough for undo/redo now and future
    allowed commands later.
- Decision: Record only successful live command executions.
  - Reason: The bridge returns structured success or failure responses. Keeping
    failed live commands out of the replayable timeline avoids replaying actions
    that never actually affected the editor during recording.
- Decision: Use command invocation time as the recorded elapsed timestamp.
  - Reason: Replay should preserve the user's command timing rather than adding
    bridge response latency to the macro timeline.
- Decision: Guard pending command responses with a recording generation token.
  - Reason: Bridge responses can resolve after Stop, Clear, or a new Record
    action. A generation token prevents stale successful responses from earlier
    or cleared timelines from mutating the current timeline.
- Decision: Replay by scheduling command execution from elapsed timestamps.
  - Reason: The feature is a macro replay, not a visual timeline render, so the
    recorded command times are the source of truth.

## Risks / Trade-offs
- Risk: Users may expect toolbar undo/redo actions to be recorded.
  - Mitigation: Label the widget controls clearly and document that only actions
    triggered through the recorder are captured in the first version.
- Risk: Undo/redo replay may produce different results when editor history has
  changed since recording.
  - Mitigation: Show the number of recorded commands and keep replay semantics
    explicit as command re-execution against the current document state.
- Risk: Replay scheduling may drift under heavy UI load.
  - Mitigation: Calculate each scheduled delay from the recorded elapsed time
    and cancel pending timers when Stop or Clear is pressed.
- Risk: New recordings may accidentally append to an old timeline if reset
  behavior is underspecified.
  - Mitigation: Treat Record as replacing the current timeline by clearing
    entries, replay cursor/status state, and command-error state before starting.
- Risk: Delayed successful bridge responses from a previous recording may arrive
  after a new recording starts.
  - Mitigation: Capture the current recording generation for each pending live
    command and append success entries only when that generation still matches.
- Risk: Delayed successful bridge responses may arrive after the user clears the
  timeline.
  - Mitigation: Treat Clear as invalidating the current recording generation so
    pre-clear pending command responses cannot repopulate the cleared timeline.
- Risk: The extension package can pass TypeScript tests but fail host discovery
  because of manifest, capability, or bridge contract drift.
  - Mitigation: Require focused host discovery and bridge integration tests in
    addition to package-local TypeScript tests.

## Migration Plan
No data migration is required. The feature adds a new extension package and can
be removed by deleting that package without changing existing notes or host
state.

## Open Questions
- Should a later version expose a host-owned command execution event stream so
  recorder widgets can observe toolbar-triggered commands?
- Should recordings be exportable or persist across app restart?
