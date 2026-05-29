## MODIFIED Requirements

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

## ADDED Requirements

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
