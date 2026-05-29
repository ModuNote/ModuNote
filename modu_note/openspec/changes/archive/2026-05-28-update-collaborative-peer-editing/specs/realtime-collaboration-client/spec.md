## MODIFIED Requirements
### Requirement: Remote workspace canvas
The Flutter app SHALL render the host document in the joined client workspace
using the existing document page rendering and editing system.

#### Scenario: Render editable host page after snapshot
- **WHEN** the first valid snapshot is applied
- **THEN** the remote workspace SHALL render the snapshot's active page in the
  canvas area
- **AND** the workspace SHALL use the existing document-first visual system
  rather than a separate collaboration-only canvas implementation
- **AND** the workspace SHALL expose the normal note editing controls available
  to local notes, including drawing tools, tool options, undo, redo, and
  collaboration panel access
- **AND** the workspace SHALL NOT require a local note to be selected before
  rendering or editing

#### Scenario: Keep client persistence explicit
- **WHEN** the user edits a joined client workspace
- **THEN** the app SHALL keep those edits in the active collaboration session
  document state
- **AND** the app SHALL NOT save joined session data into the local note
  collection unless the user explicitly chooses Save copy or Import

### Requirement: Durable remote command ingress
The Flutter app SHALL apply durable remote commands through an editor-owned
command ingress that validates metadata before mutating the active collaboration
document state for either peer role.

#### Scenario: Apply valid durable command
- **WHEN** a durable command references the current collaboration document, an
  applicable document page or page lifecycle operation, and the next accepted
  revision
- **THEN** the command ingress SHALL apply the command to the active editor
  document state
- **AND** the controller SHALL advance the accepted document revision
- **AND** the command identifier SHALL be recorded for duplicate rejection
- **AND** the controller SHALL derive the resulting active page from editor
  state after the command is applied
- **AND** applying the remote command SHALL NOT emit a new outbound peer command
  for the same editor event

#### Scenario: Reject invalid durable command
- **WHEN** a durable command references a duplicate command identifier, wrong
  document identifier, wrong page identifier, stale incompatible revision, or
  unsupported payload
- **THEN** the app SHALL reject the command with a structured diagnostic
- **AND** the app SHALL NOT mutate active collaboration document state for the
  rejected command
- **AND** the app SHALL keep enough diagnostic context to debug room, peer,
  document, page, and command identifiers without exposing peer tokens

#### Scenario: Reject mismatched command revision metadata
- **WHEN** a durable command envelope carries a missing editor event revision or
  an editor event revision that differs from the envelope revision
- **THEN** the app SHALL reject the command before editor mutation
- **AND** the command identifier SHALL NOT be recorded as accepted
- **AND** the accepted collaboration document revision SHALL NOT advance

#### Scenario: Validate page identity without active-page coupling
- **WHEN** a durable command targets a page that exists in the current
  collaboration document but is not the currently active page
- **THEN** the app SHALL NOT reject the command only because the page is not
  active
- **AND** the app SHALL allow the editor-owned command ingress to apply valid
  page focus, page creation, page deletion, page reorder, and page mutation
  events
- **AND** the app SHALL reject commands that reference a non-existent page when
  the command type requires a pre-existing page

## ADDED Requirements
### Requirement: Bidirectional peer editing
The Flutter app SHALL allow both peers in a connected host/client collaboration
session to create local editor mutations and exchange them over the existing
peer transport.

#### Scenario: Client sends local editor changes
- **WHEN** a joined client has applied a valid host snapshot and edits the
  collaboration document
- **THEN** the client SHALL encode local realtime previews as preview messages
  on the unreliable peer lane
- **AND** the client SHALL encode local durable editor events as command
  messages on the reliable peer lane
- **AND** the client SHALL NOT write the edit to the local note collection
  merely because it was sent to the host

#### Scenario: Host applies client editor changes
- **WHEN** the host receives a valid client-origin durable command
- **THEN** the host SHALL validate the command against the active host document
  and accepted command identifiers
- **AND** the host SHALL apply the command through editor-owned authoritative
  ingress when it is compatible with the current document revision
- **AND** the host SHALL broadcast the accepted authoritative command to the
  client so both peers converge on the same document state

#### Scenario: Client applies host editor changes
- **WHEN** the client receives a valid host-origin or host-accepted durable
  command
- **THEN** the client SHALL apply the command through editor-owned authoritative
  ingress
- **AND** the client SHALL ignore any replayed local public event produced by
  the authoritative apply path
- **AND** the client SHALL remove any finalized preview overlay after the
  command is accepted

### Requirement: Pending local command acknowledgement
The Flutter app SHALL reconcile host-accepted durable commands with pending
local commands without applying the same edit twice.

#### Scenario: Acknowledge pending client command
- **WHEN** a client receives a host-accepted durable command whose command
  identifier matches a pending local command
- **THEN** the client SHALL mark the pending command as accepted
- **AND** the client SHALL update accepted revision metadata from the
  host-accepted command
- **AND** the client SHALL NOT apply the editor mutation a second time
- **AND** the client SHALL clear any finalized preview for that command

#### Scenario: Apply non-local accepted command
- **WHEN** a peer receives a valid durable command whose command identifier does
  not match a pending local command
- **THEN** the peer SHALL apply the command through editor-owned authoritative
  ingress
- **AND** the peer SHALL record the command identifier as accepted before
  advancing preview finalization state

### Requirement: Collaborative command echo prevention
The Flutter app SHALL prevent remote command replay from being re-sent to the
peer as a new local command.

#### Scenario: Do not echo authoritative replay
- **WHEN** a peer applies a remote durable command to its active editor
- **THEN** public events emitted by that authoritative replay SHALL be scoped as
  remote replay work
- **AND** the collaboration coordinator SHALL NOT encode or send those replayed
  events as outbound command messages
- **AND** the original remote command identifier SHALL remain recorded for
  duplicate rejection

#### Scenario: Drop duplicate remote command
- **WHEN** the app receives a durable command identifier that has already been
  accepted in the active collaboration session
- **THEN** the app SHALL reject the duplicate before editor mutation
- **AND** the app SHALL NOT finalize preview overlays for the duplicate
  command
- **AND** the collaboration session SHALL remain active unless the duplicate
  indicates a broader command-lane integrity failure

### Requirement: Collaborative command origin tracking
The Flutter app SHALL attach stable origin metadata to durable editor commands
while a collaboration session is active.

#### Scenario: Tag local durable command origin
- **WHEN** a peer creates a local durable editor command during collaboration
- **THEN** the command SHALL include the local peer identifier as origin
  metadata
- **AND** the app SHALL preserve that origin metadata when the host accepts and
  rebroadcasts the command
- **AND** receiving peers SHALL store the origin metadata with the editor
  history state used by undo and redo

#### Scenario: Preserve origin through authoritative replay
- **WHEN** a peer applies a remote authoritative command
- **THEN** the resulting editor history entry SHALL remain tagged with the
  command's origin peer identifier
- **AND** replayed events SHALL NOT be retagged as local-origin work

### Requirement: Collaborative undo and redo ownership
The Flutter app SHALL scope undo and redo to commands created by the local peer
during collaboration.

#### Scenario: Undo local-origin accepted edit
- **WHEN** a peer invokes undo during an active collaboration session
- **AND** the next undoable accepted command is tagged with the local peer
  identifier
- **THEN** the app SHALL create a durable undo command
- **AND** the app SHALL send that undo command through the reliable peer lane
- **AND** the host SHALL order that undo command like any other durable edit
- **AND** the undo command SHALL preserve origin metadata so peers can reconcile
  acknowledgement, duplicate rejection, and redo state

#### Scenario: Do not undo remote-origin edit
- **WHEN** a peer invokes undo during an active collaboration session
- **AND** there is no undoable accepted command tagged with the local peer
  identifier
- **THEN** the app SHALL NOT mutate the document
- **AND** the undo affordance SHALL be disabled or surface a non-fatal
  diagnostic explaining that only local edits can be undone in this milestone

#### Scenario: Redo local-origin accepted edit
- **WHEN** a peer invokes redo during an active collaboration session
- **AND** the next redoable accepted command is tagged with the local peer
  identifier
- **THEN** the app SHALL create a durable redo command
- **AND** the app SHALL send that redo command through the reliable peer lane
- **AND** the host SHALL order that redo command like any other durable edit

#### Scenario: Do not redo remote-origin edit
- **WHEN** a peer invokes redo during an active collaboration session
- **AND** there is no redoable accepted command tagged with the local peer
  identifier
- **THEN** the app SHALL NOT mutate the document
- **AND** the redo affordance SHALL be disabled or surface a non-fatal
  diagnostic explaining that only local edits can be redone in this milestone

### Requirement: Host-authoritative edit ordering
The Flutter app SHALL use the host as the durable command ordering authority for
the first bidirectional editing milestone.

#### Scenario: Host accepts compatible client command
- **WHEN** a client-origin durable command is compatible with the host's current
  document revision
- **THEN** the host SHALL apply the command to the host editor
- **AND** the host SHALL broadcast the accepted command with authoritative
  revision metadata
- **AND** the client SHALL treat the host-accepted command as the durable
  version of its edit

#### Scenario: Host resyncs stale client command
- **WHEN** a client-origin durable command is stale relative to the host's
  current document revision
- **THEN** the host SHALL reject the stale proposal without mutating the host
  document
- **AND** the host SHALL send a `document.resync` envelope over the reliable
  command lane
- **AND** the `document.resync` envelope SHALL include the rejected command
  identifiers and a fresh document snapshot for the authoritative host state
- **AND** the client SHALL replace its session-local document state from the
  resync snapshot before continuing to send durable edits

#### Scenario: Client handles rejected pending edits during resync
- **WHEN** the client receives a valid `document.resync` envelope
- **THEN** the client SHALL read the rejected command identifiers, snapshot,
  reason, and sent timestamp
- **AND** the client SHALL mark matching pending local commands as rejected
- **AND** the client SHALL leave unrelated pending commands pending unless they
  are invalidated by the replacement snapshot
- **AND** the client SHALL remove previews associated with rejected commands
- **AND** the client SHALL replace session-local document state from the
  resync snapshot
- **AND** the client SHALL surface a non-fatal collaboration diagnostic that the
  local edit could not be merged
- **AND** the collaboration session SHALL remain active after the resync

### Requirement: Host-authoritative resync envelope
The Flutter app SHALL use a structured reliable-lane resync envelope when stale
client commands cannot be accepted.

#### Scenario: Encode host resync envelope
- **WHEN** the host rejects one or more stale client-origin commands
- **THEN** the host SHALL encode a `document.resync` envelope with
  `rejectedCommandIds`, `snapshot`, `reason`, and `sentAt`
- **AND** the embedded snapshot SHALL use the supported document payload version
- **AND** the host SHALL NOT mutate the host document for rejected commands

#### Scenario: Decode host resync envelope
- **WHEN** the client receives a valid `document.resync` envelope
- **THEN** the client SHALL reject matching pending local commands before
  applying the replacement snapshot
- **AND** the client SHALL apply the embedded snapshot using the same validation
  rules as `document.snapshot`
- **AND** the client SHALL surface a non-fatal diagnostic for the rejected local
  edits

#### Scenario: Reject malformed host resync envelope
- **WHEN** the client receives a `document.resync` envelope with missing,
  malformed, or empty `rejectedCommandIds`
- **OR** the envelope has a missing, malformed, or unsupported-version snapshot
- **OR** the envelope has an empty `reason`
- **OR** the envelope has a missing or malformed `sentAt`
- **THEN** the client SHALL reject the resync envelope with a structured
  collaboration diagnostic
- **AND** the client SHALL NOT mark pending local commands as rejected
- **AND** the client SHALL NOT replace session-local document state from that
  envelope
