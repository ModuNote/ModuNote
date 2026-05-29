## ADDED Requirements

### Requirement: Remote document bootstrap
The Flutter app SHALL bootstrap a joined client workspace with a reliable host
document snapshot before rendering the host note or applying durable remote
commands.

#### Scenario: Host sends initial snapshot after peer connection
- **WHEN** the host and client WebRTC command lane becomes ready
- **THEN** the host SHALL send a `document.snapshot` envelope over the reliable
  command lane
- **AND** the snapshot SHALL include the host document identifier, active page
  identifier, current revision, snapshot identifier, and structured document
  payload
- **AND** the snapshot SHALL include a required `documentPayloadVersion`
  identifying the editor document serialization format
- **AND** the current supported `documentPayloadVersion` SHALL be `1`
- **AND** the snapshot SHALL NOT be sent through the FastAPI signaling
  WebSocket

#### Scenario: Client waits for snapshot
- **WHEN** a client has connected to the host but has not received a valid
  document snapshot
- **THEN** the remote workspace SHALL show a waiting-for-snapshot state
- **AND** the workspace SHALL NOT render stale local notes or mutate the local
  note collection

#### Scenario: Reject invalid snapshot
- **WHEN** a client receives a missing, malformed, unsupported-version, or
  wrong-document snapshot payload
- **THEN** the app SHALL surface a structured collaboration error
- **AND** the app SHALL keep the remote workspace out of the ready document
  state

#### Scenario: Reject unsupported document payload version
- **WHEN** a client receives a `document.snapshot` with a missing or unsupported
  `documentPayloadVersion`
- **THEN** the app SHALL reject the snapshot with a structured document payload
  version error
- **AND** the app SHALL NOT create session-local document state from that
  payload
- **AND** the remote workspace SHALL remain in a non-ready state

### Requirement: Session-local remote document state
The Flutter app SHALL store joined remote document state in a session-local
controller that is separate from local `LibraryNoteEntry` persistence.

#### Scenario: Apply first valid snapshot
- **WHEN** the client receives a valid `document.snapshot`
- **THEN** the remote session controller SHALL create session-local document
  state from the snapshot payload
- **AND** the controller SHALL record the snapshot revision as the current
  accepted remote revision
- **AND** the remote workspace SHALL become ready to render the host document

#### Scenario: Reject command before snapshot
- **WHEN** a durable command arrives before the first valid snapshot is applied
- **THEN** the app SHALL reject the command with a structured `missingSnapshot`
  diagnostic
- **AND** the app SHALL NOT buffer or apply the command in this milestone
- **AND** the app SHALL NOT record the command identifier as accepted
- **AND** the app SHALL NOT finalize preview overlays for that command
- **AND** the app SHALL NOT mutate any local collection document

### Requirement: Remote workspace canvas
The Flutter app SHALL render the host document in the joined client workspace
using the existing document page rendering system.

#### Scenario: Render host page after snapshot
- **WHEN** the first valid snapshot is applied
- **THEN** the remote workspace SHALL render the snapshot's active page in the
  canvas area
- **AND** the workspace SHALL use the existing document-first visual system
  rather than a separate collaboration-only canvas implementation
- **AND** the workspace SHALL NOT require a local note to be selected before
  rendering

#### Scenario: Hide local editing tools for client sessions
- **WHEN** the user is viewing a joined client workspace
- **THEN** the app SHALL hide or disable local editing toolbar controls that
  would create client-originated document mutations
- **AND** the app MAY expose non-mutating controls such as back, connection
  status, zoom, Save a copy, and Import

### Requirement: Remote preview overlay rendering
The Flutter app SHALL render realtime remote preview samples as transient
overlay content separate from durable document state.

#### Scenario: Draw preview overlay
- **WHEN** the client receives `preview.pen.sample` messages for an active
  interaction
- **THEN** the remote workspace SHALL draw the preview samples above the
  rendered page
- **AND** the preview overlay SHALL be keyed by `interactionId`
- **AND** the preview overlay SHALL NOT create durable document strokes by
  itself

#### Scenario: Remove finalized preview overlay
- **WHEN** a durable command arrives with `finalizesInteractionId`
- **THEN** the app SHALL remove the matching preview overlay entry after the
  command is accepted
- **AND** late preview samples for that finalized interaction SHALL be discarded

### Requirement: Durable remote command ingress
The Flutter app SHALL apply durable remote commands through an editor-owned
command ingress that validates metadata before mutating session-local remote
document state.

#### Scenario: Apply valid durable command
- **WHEN** a durable command references the current remote document, an
  applicable document page or page lifecycle operation, and the next accepted
  revision
- **THEN** the command ingress SHALL apply the command to session-local document
  state
- **AND** the controller SHALL advance the accepted remote revision
- **AND** the command identifier SHALL be recorded for duplicate rejection
- **AND** the controller SHALL derive the resulting active page from editor
  state after the command is applied

#### Scenario: Reject invalid durable command
- **WHEN** a durable command references a duplicate command identifier, wrong
  document identifier, wrong page identifier, stale incompatible revision, or
  unsupported payload
- **THEN** the app SHALL reject the command with a structured diagnostic
- **AND** the app SHALL NOT mutate session-local document state for the rejected
  command
- **AND** the app SHALL keep enough diagnostic context to debug room, peer,
  document, page, and command identifiers without exposing peer tokens

#### Scenario: Reject mismatched command revision metadata
- **WHEN** a durable command envelope carries a missing editor event revision or
  an editor event revision that differs from the envelope revision
- **THEN** the app SHALL reject the command before editor mutation
- **AND** the command identifier SHALL NOT be recorded as accepted
- **AND** the accepted remote revision SHALL NOT advance

#### Scenario: Validate page identity without active-page coupling
- **WHEN** a durable command targets a page that exists in the current remote
  document but is not the currently active page
- **THEN** the app SHALL NOT reject the command only because the page is not
  active
- **AND** the app SHALL allow the editor-owned command ingress to apply valid
  page focus, page creation, page deletion, page reorder, and page mutation
  events
- **AND** the app SHALL reject commands that reference a non-existent page when
  the command type requires a pre-existing page

### Requirement: Peer lane error handling
The Flutter app SHALL handle malformed or wrong-lane peer DataChannel payloads
without leaking uncaught asynchronous listener failures.

#### Scenario: Drop malformed realtime preview
- **WHEN** the app receives malformed, unsupported, or wrong-lane payloads on
  the unreliable realtime preview lane
- **THEN** the app SHALL discard the payload
- **AND** the app SHALL NOT mutate durable document state
- **AND** the current collaboration session status SHALL NOT be changed only
  because a transient preview payload was malformed

#### Scenario: Fail malformed durable command
- **WHEN** the app receives malformed, unsupported, or wrong-lane payloads on
  the reliable command lane
- **THEN** the app SHALL transition both the collaboration session state and
  remote document state to an error state with a structured collaboration
  diagnostic
- **AND** subsequent DataChannel readiness updates SHALL NOT overwrite that
  error state as connected
- **AND** the remote workspace SHALL NOT continue rendering a ready canvas after
  the fatal reliable command lane error
- **AND** the app SHALL NOT finalize preview overlays or mutate session-local
  document state for the rejected durable payload

#### Scenario: Fail rejected command-lane snapshot
- **WHEN** a decoded `document.snapshot` payload is rejected by the remote
  document controller
- **THEN** the app SHALL transition both the collaboration session state and
  remote document state to an error state
- **AND** the app SHALL preserve the structured snapshot rejection diagnostic
- **AND** the remote workspace SHALL NOT continue rendering a ready canvas from
  a previous snapshot

### Requirement: Remote workspace injection contract
The Flutter app SHALL keep injected remote workspace test dependencies paired so
the rendered remote document controller is the same controller used by the
coordinator.

#### Scenario: Reject unpaired coordinator injection
- **WHEN** a remote workspace is constructed with an injected collaboration
  coordinator
- **THEN** the caller SHALL also provide the remote session controller owned by
  that coordinator
- **AND** debug builds SHALL assert if a coordinator is injected without the
  matching remote session controller

### Requirement: Explicit local save or import
The Flutter app SHALL keep remote session data out of the local note collection
until the user explicitly chooses Save a copy or Import.

#### Scenario: Disable persistence before snapshot
- **WHEN** the joined client workspace has not applied a valid snapshot
- **THEN** Save a copy and Import actions SHALL be disabled
- **AND** the app SHALL NOT call local collection persistence APIs for the
  remote session

#### Scenario: Save remote session as local copy
- **WHEN** the user explicitly chooses Save a copy or Import after a valid
  snapshot has been applied
- **THEN** the app SHALL create a detached local copy from the current
  session-local document state
- **AND** subsequent local edits to that copy SHALL NOT mutate the live remote
  collaboration session unless a later proposal adds that behavior
