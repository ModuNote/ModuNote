## MODIFIED Requirements
### Requirement: Explicit session host lifetime contract during migration
The system SHALL make the editor session lifetime contract explicit while the
screen and application-layer session host boundaries are
still migrating.

#### Scenario: Replace a session host in a mounted screen
- **WHEN** a presentation widget consumes an injected
  `WorkspaceSessionHandle` from an application-layer host
- **THEN** it SHALL either support replacing those objects safely during widget
  updates or document that the widget is session-immutable and must be remounted
  with a new identity to change the session
- **AND** the widget SHALL NOT silently keep routing work to stale session
  objects after the host published a replacement handle
- **AND** the widget MAY live under a workbench-layer folder while the session
  implementation itself remains under `editor_core/session/`

#### Scenario: Route the active workspace session through a bloc host
- **WHEN** the app adopts a bloc-based application host for the blank-note
  workspace
- **THEN** that host SHALL create, expose, replace, and dispose the active
  `WorkspaceSessionHandle` for the session
- **AND** presentation widgets SHALL consume the current session from the host
  state instead of creating default session objects during ordinary builds
- **AND** the active session implementation SHALL remain part of the editor
  core rather than moving into the workbench bloc module
- **AND** incidental widget rebuilds SHALL NOT recreate the active editor
  session

#### Scenario: Preserve caller ownership for borrowed session handles
- **WHEN** the bloc host publishes a `WorkspaceSessionHandle` that was supplied
  by an external caller instead of created by its own factory
- **THEN** the host SHALL treat that handle as caller-owned
- **AND** disposal responsibility SHALL remain with the external caller unless a
  later capability explicitly transfers ownership
