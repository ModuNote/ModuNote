# realtime-collaboration-client Specification

## Purpose
TBD - created by archiving change add-realtime-collaboration-network. Update Purpose after archive.
## Requirements
### Requirement: Signaling client boundary
The Flutter app SHALL provide a typed signaling client boundary for creating
rooms, listing rooms, registering peers, connecting to a room WebSocket, and
exchanging SDP and ICE signaling messages with the FastAPI server.

#### Scenario: Join a room and receive peer presence
- **WHEN** the user joins an existing collaboration room
- **THEN** the app SHALL register a peer with the signaling server
- **AND** the app SHALL connect to the room WebSocket using the active room
  credentials
- **AND** peer join and leave messages SHALL update collaboration session
  presence without mutating the editor document

#### Scenario: Reject malformed signaling message
- **WHEN** the signaling server sends a malformed or unsupported message
- **THEN** the app SHALL surface a structured collaboration error
- **AND** the app SHALL NOT pass the malformed payload into WebRTC or editor
  command handling

### Requirement: Room-scoped peer credentials
The Flutter app SHALL use the peer identifier and opaque peer token returned by
the signaling server when opening a room WebSocket.

#### Scenario: Host connects with room creation credentials
- **WHEN** the host creates a room successfully
- **THEN** the app SHALL store the returned room identifier, host peer
  identifier, host role, and host peer token as the active room credentials
- **AND** the app SHALL use the host peer token through WebSocket subprotocols
  rather than URL query strings when opening the room WebSocket
- **AND** the app SHALL expect the accepted WebSocket subprotocol to be
  `modu-note.v1`

#### Scenario: Client connects with join credentials
- **WHEN** the client joins a room successfully
- **THEN** the app SHALL store the returned room identifier, client peer
  identifier, client role, and client peer token as the active room credentials
- **AND** the app SHALL use the client peer token through WebSocket
  subprotocols rather than URL query strings when opening the room WebSocket
- **AND** the app SHALL expect the accepted WebSocket subprotocol to be
  `modu-note.v1`

#### Scenario: Stop on invalid peer token
- **WHEN** the signaling server rejects a room WebSocket because the peer token
  is missing, invalid, or mismatched
- **THEN** the app SHALL surface a structured credential error
- **AND** the app SHALL NOT start WebRTC negotiation for that connection

#### Scenario: Redact peer credentials from diagnostics
- **WHEN** the app logs, displays, reports, or tests a signaling credential
  failure
- **THEN** the app SHALL NOT include raw peer token values in logs, UI errors,
  crash diagnostics, or test failure messages

### Requirement: Signaling wire contract
The Flutter app SHALL match the FastAPI signaling server's WebSocket message
contract for SDP and ICE exchange.

#### Scenario: Send minimal client signaling envelope
- **WHEN** the app sends `signal.offer`, `signal.answer`, or
  `signal.iceCandidate` to the signaling server
- **THEN** the app SHALL include `protocolVersion`, `type`, `messageId`,
  `toPeerId`, and `payload`
- **AND** the app SHALL omit `roomId`, `fromPeerId`, and `sentAt` from the
  client-sent envelope

#### Scenario: Consume server-stamped signaling relay
- **WHEN** the app receives a relayed signaling envelope from the server
- **THEN** the app SHALL read the server-stamped `roomId`, `fromPeerId`,
  `toPeerId`, `sentAt`, and `payload`
- **AND** the app SHALL use `fromPeerId` as the authoritative remote peer
  identity for that signaling message

#### Scenario: Keep editor traffic out of signaling WebSocket
- **WHEN** the app sends realtime previews or durable editor commands
- **THEN** the app SHALL send them over WebRTC DataChannels
- **AND** the app SHALL NOT send `preview.*` or `command.*` messages to the
  FastAPI signaling WebSocket

#### Scenario: Handle signaling error envelopes
- **WHEN** the app receives a connected WebSocket message with `type: "error"`
- **THEN** the app SHALL surface a structured signaling error
- **AND** the app SHALL NOT pass that error payload into WebRTC or editor
  command handling

### Requirement: Two-peer host-client flow
The Flutter app SHALL support the first collaboration milestone as one host peer
and one client peer in a room.

#### Scenario: Host creates WebRTC offer
- **WHEN** the local peer is the room host and a client joins
- **THEN** the app SHALL create the WebRTC SDP offer
- **AND** the app SHALL send the offer through the signaling client

#### Scenario: Client answers host offer
- **WHEN** the local peer is the room client and receives a valid host offer
- **THEN** the app SHALL create the WebRTC SDP answer
- **AND** the app SHALL send the answer through the signaling client

#### Scenario: Handle room-full rejection
- **WHEN** peer registration fails because the room already has a host and a
  client
- **THEN** the app SHALL surface a structured room-full collaboration error
- **AND** the app SHALL NOT start WebRTC negotiation

#### Scenario: Cancel stale session startup
- **WHEN** the user leaves a collaboration route or stops the session while room
  registration or signaling connection startup is still awaiting
- **THEN** the app SHALL invalidate the pending startup operation
- **AND** any transport or signaling connection that completes after
  invalidation SHALL be closed instead of becoming the active session
- **AND** stale startup completion SHALL NOT update collaboration UI state

#### Scenario: Ignore stale signaling work after stop
- **WHEN** SDP offer, SDP answer, ICE candidate, or peer presence handling is
  awaiting transport or signaling work
- **AND** the user stops or disposes the collaboration session before that work
  completes
- **THEN** the app SHALL treat the resumed signaling work as stale
- **AND** the stale handler SHALL NOT send signaling messages, apply ICE
  candidates, create offers or answers, or update collaboration UI state
- **AND** any newly created signaling or transport resource from the stale work
  SHALL be closed before returning

### Requirement: Versioned collaboration envelopes
The Flutter app SHALL require a supported `protocolVersion` on every signaling
and peer collaboration envelope.

#### Scenario: Decode supported protocol version
- **WHEN** the app receives a signaling, preview, or command envelope with
  `protocolVersion` set to `1`
- **THEN** the app SHALL decode the envelope according to version 1 rules

#### Scenario: Reject unsupported protocol version
- **WHEN** the app receives a collaboration envelope with a missing or
  unsupported `protocolVersion`
- **THEN** the app SHALL reject the envelope with a structured protocol version
  error
- **AND** the app SHALL NOT relay, render, or apply the payload

### Requirement: Dual-lane WebRTC peer transport
The Flutter app SHALL establish WebRTC peer transport with separate lanes for
unreliable realtime preview traffic and reliable durable command traffic.

#### Scenario: Use flutter_webrtc behind the transport boundary
- **WHEN** the first concrete WebRTC transport is implemented
- **THEN** the app SHALL use `flutter_webrtc` to create and manage
  `RTCPeerConnection` and `RTCDataChannel` instances
- **AND** concrete `flutter_webrtc` types SHALL remain behind the local
  `PeerTransport` abstraction

#### Scenario: Send realtime preview over unreliable lane
- **WHEN** the local editor emits a pen preview sample
- **THEN** the collaboration client SHALL encode it as a realtime preview
  message
- **AND** the client SHALL send it over an unordered unreliable DataChannel

#### Scenario: Send durable command over reliable lane
- **WHEN** the local editor emits a durable document command event
- **THEN** the collaboration client SHALL encode it as a command message
- **AND** the client SHALL send it over an ordered reliable DataChannel

### Requirement: Interaction identity and preview finalization
The Flutter app SHALL assign a stable interaction identifier to each local
preview sequence and SHALL include that identifier in the durable command that
finalizes the preview.

#### Scenario: Remove finalized remote preview
- **WHEN** a remote command arrives with `finalizesInteractionId`
- **THEN** the app SHALL remove the matching remote preview from the
  session-local preview store after the command envelope is accepted
- **AND** preview cleanup SHALL remain separate from durable editor rendering
- **AND** the app SHALL NOT create durable document strokes from preview data
  alone

#### Scenario: Ignore late preview after final command
- **WHEN** a preview packet arrives for an interaction that was already
  finalized by a reliable command
- **THEN** the app SHALL discard that preview packet
- **AND** the app SHALL NOT recreate the removed preview

### Requirement: Editor architecture boundary
The collaboration client SHALL keep signaling, WebRTC adapters, and peer
session orchestration outside `editor_core` while allowing editor-owned command
and event surfaces to remain the source of truth.

#### Scenario: Keep hot path out of WorkspaceBloc
- **WHEN** local pointer samples are produced during drawing
- **THEN** they SHALL flow from the editor raw trace stream to the collaboration
  coordinator
- **AND** they SHALL NOT be represented as `WorkspaceBloc` events or bloc state
  fields
- **AND** replacing or disposing the route-scoped coordinator SHALL detach the
  previous coordinator from editor streams before attaching the next one

#### Scenario: Keep WebRTC out of editor core
- **WHEN** the collaboration transport implementation imports concrete
  signaling, `flutter_webrtc`, or WebRTC packages
- **THEN** those imports SHALL remain in workbench-owned collaboration modules
- **AND** `editor_core` SHALL NOT import workbench, signaling, `flutter_webrtc`,
  or WebRTC
  implementation modules

### Requirement: Remote command de-duplication boundary
The Flutter app SHALL reject duplicate remote durable command identifiers before
any later editor document ingress is allowed to apply them.

#### Scenario: Reject duplicate remote command
- **WHEN** a remote command references an already accepted command identifier
- **THEN** the app SHALL reject the command with a structured diagnostic
- **AND** the app SHALL NOT forward that duplicate command to editor document
  ingress

### Requirement: Abandoned preview cleanup
The Flutter app SHALL expire remote previews that do not receive a final command
within a bounded timeout.

#### Scenario: Expire preview without command
- **WHEN** realtime preview samples stop arriving and no matching durable
  command arrives before the timeout
- **THEN** the app SHALL remove the abandoned preview from the session-local
  preview store
- **AND** the app SHALL NOT create a durable document stroke from preview data
  alone

### Requirement: Document-shell collaboration entry surface
The Flutter app SHALL expose collaboration as a document-session panel action in
the document-first note shell, aligned with the warm cream/coral workbench
visual system.

#### Scenario: Show collaboration in secondary panel actions
- **WHEN** a library note renders in the document-first shell
- **THEN** the app SHALL expose a compact icon action for collaboration in the
  secondary panel action cluster beside inspector and runtime actions
- **AND** the app SHALL NOT place collaboration inside the primary handwriting
  toolbar that contains pen, highlighter, eraser, selection, tool options, undo,
  and redo controls

#### Scenario: Open collaboration panel on demand
- **WHEN** the user activates the collaboration panel action
- **THEN** the app SHALL reveal a floating document panel using the same warm
  elevated surface, hairline, rounded shape, and coral active affordance as
  other document-first panels
- **AND** the panel SHALL close without losing editor state or changing the
  active drawing tool
- **AND** collaboration panel UI SHALL live under the workbench collaboration
  module rather than being implemented directly inside the document shell file

#### Scenario: Present host session controls
- **WHEN** the collaboration panel is open before a peer session is connected
- **THEN** the panel SHALL present Host controls for the currently opened local
  note
- **AND** Host controls SHALL reserve room creation, room-code display, peer-waiting,
  connected, and error states
- **AND** the panel SHALL NOT present Client Join controls because Client join
  starts from the library home surface
- **AND** unavailable network actions SHALL remain disabled or surface a
  structured collaboration error until the signaling client is wired

#### Scenario: Preserve compact editor usability
- **WHEN** the document-first shell is rendered on a compact viewport
- **THEN** the collaboration action SHALL remain reachable from the secondary
  panel action cluster
- **AND** the primary handwriting controls SHALL remain reachable without
  overlapping the collaboration action or the document page
- **AND** the wide chrome breakpoint SHALL account for the collaboration action
  width before placing title, toolbar, and panel actions on one row

### Requirement: Library collaboration join entry surface
The Flutter app SHALL expose Client join from the library home surface because a
joining client does not start from one of the user's local notes.

#### Scenario: Start client join from the library
- **WHEN** the user is on the library home surface
- **THEN** the app SHALL expose a Join collaboration action near other library
  header actions
- **AND** activating the action SHALL show a room-code entry flow
- **AND** the flow SHALL NOT require selecting, opening, or mutating a local
  note before attempting to join

#### Scenario: Keep client sessions separate from local collection writes
- **WHEN** a client joins a host collaboration session
- **THEN** the app SHALL open a remote collaboration workspace backed by host
  session data rather than a local `LibraryNoteEntry`
- **AND** remote commands SHALL NOT be saved into the user's collection unless a
  later explicit Save a copy or Import action is approved

#### Scenario: Join after entering a room code
- **WHEN** the room-code entry flow is shown after the signaling client is wired
- **AND** the user enters a non-empty room code
- **THEN** the Join action SHALL open the remote collaboration workspace for
  that room instead of opening a local note
- **AND** the remote workspace SHALL register a client peer with the signaling
  server
- **AND** the remote workspace SHALL open the room signaling WebSocket with
  peer-token subprotocol credentials
- **AND** the remote workspace SHALL surface pending, connected, and structured
  error states without writing to the local note collection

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

