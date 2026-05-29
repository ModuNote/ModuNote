## ADDED Requirements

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
