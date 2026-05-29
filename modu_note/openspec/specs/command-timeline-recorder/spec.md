# command-timeline-recorder Specification

## Purpose
TBD - created by archiving change add-command-timeline-recorder-extension-widget. Update Purpose after archive.
## Requirements
### Requirement: Command Timeline Recorder Extension Package
The system SHALL provide a project-local TypeScript HTML extension widget for
recording and replaying a timeline of widget-triggered editor commands, and its
user-facing copy SHALL make that limited scope clear.

#### Scenario: Discover the command macro panel
- **WHEN** the extension host scans the project-local `extensions/` directory
- **THEN** it SHALL discover a valid command macro extension package
- **AND** the package SHALL contribute one right-panel HTML widget panel for
  recording and replaying widget-triggered undo/redo command macros
- **AND** the package SHALL contribute a widget-owned command
  `command-timeline-recorder.record` with `handler: "widget"`
- **AND** the package SHALL declare exactly these command execution
  capabilities: `commands:execute:editor.history.undo` and
  `commands:execute:editor.history.redo`
- **AND** the package SHALL NOT require raw pointer, stroke, file-system,
  global host command-observation, state snapshot, capture, clipboard, external
  open, or background runtime capabilities

#### Scenario: Render through the extension widget layer
- **WHEN** the workbench renders the command macro panel
- **THEN** the panel SHALL load through the existing extension widget layer
- **AND** the recorder SHALL use the existing ModuNote command bridge for
  command execution
- **AND** the recorder SHALL use the typed widget-owned command invocation API
  for commands contributed by its own manifest
- **AND** the recorder SHALL NOT create a second host bridge, WebView
  controller, or workbench layout lifecycle outside the extension widget layer

### Requirement: Time-Based Command Capture
The command recorder widget SHALL capture widget-triggered editor commands as
ordered elapsed-time entries.

#### Scenario: Start a new command recording
- **WHEN** the user presses Record while no recording is active
- **THEN** the widget SHALL clear all existing recorded command entries, replay
  cursor state, replay entry statuses, and command-error state
- **AND** it SHALL begin a new command timeline at elapsed time `0`
- **AND** it SHALL create a new recording generation identity so delayed bridge
  responses from earlier recordings cannot append entries to the new timeline
- **AND** Stop SHALL be enabled
- **AND** Replay SHALL be disabled until at least one command has been recorded
  and recording has stopped

#### Scenario: Record a widget-triggered undo command
- **WHEN** recording is active and the user presses the widget Undo control
- **THEN** the widget SHALL capture the command invocation elapsed time before
  awaiting bridge completion
- **AND** it SHALL capture the current recording generation identity for that
  pending command
- **AND** it SHALL execute `editor.history.undo` through
  `moduNote.commands.execute`
- **AND** only after receiving a successful bridge response it SHALL append a
  recorded entry containing the pre-captured invocation elapsed milliseconds,
  command id `editor.history.undo`, and structured arguments
- **AND** it SHALL append the entry only when the pending command's captured
  recording generation still matches the current recording generation
- **AND** if the bridge response is a failure, the widget SHALL show a
  command-error state and SHALL NOT append the failed command to the replayable
  timeline
- **AND** the entry SHALL NOT include direct editor controller objects, raw
  pointer traces, or note document payloads

#### Scenario: Record a widget-triggered redo command
- **WHEN** recording is active and the user presses the widget Redo control
- **THEN** the widget SHALL capture the command invocation elapsed time before
  awaiting bridge completion
- **AND** it SHALL capture the current recording generation identity for that
  pending command
- **AND** it SHALL execute `editor.history.redo` through
  `moduNote.commands.execute`
- **AND** only after receiving a successful bridge response it SHALL append a
  recorded entry containing the pre-captured invocation elapsed milliseconds,
  command id `editor.history.redo`, and structured arguments
- **AND** it SHALL append the entry only when the pending command's captured
  recording generation still matches the current recording generation
- **AND** if the bridge response is a failure, the widget SHALL show a
  command-error state and SHALL NOT append the failed command to the replayable
  timeline
- **AND** entries SHALL remain ordered by elapsed time

#### Scenario: Stop command recording
- **WHEN** the user presses Stop during an active recording
- **THEN** the widget SHALL end the recording timeline without discarding
  captured command entries
- **AND** Replay SHALL be enabled when at least one command entry exists
- **AND** Record SHALL be available to replace the current timeline with a new
  recording
- **AND** successful responses from commands invoked during the stopped
  generation MAY still append to that stopped timeline only if the user has not
  started a newer recording generation

### Requirement: Command Timeline Replay
The command recorder widget SHALL replay captured commands using their recorded
elapsed timing.

#### Scenario: Replay a captured command timeline
- **WHEN** the user presses Replay after a command timeline exists
- **THEN** the widget SHALL execute each recorded command through
  `moduNote.commands.execute` according to the command entry's elapsed
  timestamp
- **AND** replay SHALL start from the first recorded command
- **AND** replay SHALL end after the final recorded command and return the
  widget to a stopped state

#### Scenario: Prevent conflicting actions during replay
- **WHEN** replay is active
- **THEN** Record and Clear SHALL be disabled or SHALL first stop replay before
  mutating command entries
- **AND** pressing Stop SHALL cancel replay and leave the captured command
  entries available for another replay
- **AND** pending command timers SHALL be cancelled when replay stops

#### Scenario: Clear a command timeline
- **WHEN** the user presses Clear after command entries exist
- **THEN** the widget SHALL remove all recorded command entries, reset replay
  state, and show an empty state
- **AND** it SHALL invalidate the current recording generation so delayed
  successful responses from commands invoked before Clear cannot append entries
  to the cleared timeline
- **AND** Replay SHALL be disabled until another command recording is captured

### Requirement: Recorder Scope And Isolation
The command recorder widget SHALL keep recordings local to commands initiated by
the widget unless a future approved host API is added.

#### Scenario: Ignore commands outside the recorder widget
- **WHEN** the user invokes undo or redo through first-party toolbar controls,
  keyboard shortcuts, or another extension
- **THEN** the command recorder SHALL NOT record those commands in the first
  version
- **AND** the absence of host command-observation APIs SHALL NOT be treated as a
  widget failure
- **AND** panel copy and status text SHALL not imply that global host commands
  are being observed

#### Scenario: Avoid raw editor input capture
- **WHEN** the widget records a command timeline
- **THEN** it SHALL record only command ids, elapsed milliseconds, and
  structured command arguments initiated by its own controls or its own
  widget-owned command contribution
- **AND** it SHALL NOT request raw editor pointer traces, direct Dart
  controller objects, unrestricted file handles, or note mutation authority

#### Scenario: Surface command execution failures
- **WHEN** a recorded or live command execution fails through the command bridge
- **THEN** the widget SHALL show a command-error state or timeline entry status
  without corrupting the remaining recorded command entries
- **AND** failed live command executions SHALL NOT be added to the replayable
  timeline
- **AND** failed replay command executions SHALL mark the replay entry failed
  for the current replay attempt without deleting the recorded entry
- **AND** subsequent valid command executions SHALL remain possible after the
  error is cleared or superseded

### Requirement: Widget-Owned Macro Command Entry Point
The command macro widget SHALL handle its manifest-declared widget-owned command
through the typed ModuNote widget command invocation API.

#### Scenario: Start recording from a workbench command invocation
- **WHEN** the workbench invokes the command macro extension's widget-owned
  record command
- **THEN** the active widget SHALL receive the command through the typed widget
  invocation API
- **AND** it SHALL start a new recording generation using the same state
  transition as pressing the panel Record control
- **AND** no recording SHALL start when the widget session is inactive or the
  extension is disabled

