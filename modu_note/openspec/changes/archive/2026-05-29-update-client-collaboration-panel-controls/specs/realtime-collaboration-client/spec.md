## ADDED Requirements
### Requirement: Client collaboration controls in panel
The Flutter app SHALL keep joined client collaboration metadata and persistence
actions inside the on-demand Collaboration panel after the editable remote
workspace is ready instead of a persistent header above the workspace.

#### Scenario: Preserve remote workspace canvas space
- **WHEN** a joined client remote collaboration workspace renders after the
  route app bar
- **THEN** the workspace SHALL NOT reserve an always-visible room/status/action
  header above the editable document shell
- **AND** the document canvas, normal note controls, waiting state, closed
  state, and error state SHALL use the recovered vertical space
- **AND** waiting, closed, and error states SHALL remain readable in the
  workspace body without requiring a pre-snapshot Collaboration panel entry
  point
- **AND** after a valid snapshot renders the editable document shell, room,
  peer, connection, Save copy, and Import details SHALL remain reachable
  through the Collaboration panel action

#### Scenario: Show client session details on demand
- **WHEN** a joined client has applied a valid remote snapshot
- **AND** the client opens the Collaboration panel and selects the Session view
- **THEN** the panel SHALL show the current connection status, room identifier,
  and peer connection value for that client session
- **AND** the panel SHALL show Save copy and Import actions for the remote
  document
- **AND** the panel SHALL NOT show host-only room creation controls in that
  client session

#### Scenario: Preserve explicit client persistence semantics
- **WHEN** a joined client opens the Collaboration panel after a valid remote
  snapshot has been applied
- **THEN** Save copy and Import SHALL be visible and enabled unless a
  persistence request is already in flight
- **AND** while a persistence request is in flight, Save copy and Import SHALL
  remain visible but disabled
- **AND** disabled persistence actions SHALL NOT call local collection
  persistence APIs

## MODIFIED Requirements
### Requirement: Explicit local save or import
The Flutter app SHALL keep remote session data out of the local note collection
until the user explicitly chooses Save a copy or Import from an available
client persistence action.

#### Scenario: Disable persistence before snapshot
- **WHEN** the joined client workspace has not applied a valid snapshot
- **THEN** Save copy and Import actions SHALL NOT be available from an
  always-visible remote-session header
- **AND** the app MAY omit Save copy and Import actions from the pre-snapshot
  waiting state entirely
- **AND** if any pre-snapshot persistence affordance is shown, it SHALL be
  disabled
- **AND** the app SHALL NOT call local collection persistence APIs for the
  remote session

#### Scenario: Save remote session as local copy
- **WHEN** the user explicitly chooses Save a copy or Import after a valid
  snapshot has been applied
- **THEN** the app SHALL create a detached local copy from the current
  session-local document state
- **AND** subsequent local edits to that copy SHALL NOT mutate the live remote
  collaboration session unless a later proposal adds that behavior
