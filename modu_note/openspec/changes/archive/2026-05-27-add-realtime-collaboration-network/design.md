## Context
The existing editor architecture already separates hot pointer input from
`WorkspaceBloc`. `InkEditorController` emits raw realtime traces for pen
movement and public events for durable document mutations. Collaboration should
reuse those surfaces instead of pushing pointer samples through application
state.

The FastAPI server will provide only room discovery and WebSocket signaling.
After WebRTC negotiation, all realtime previews and commands move directly
between Flutter peers.

## Goals / Non-Goals
- Goals:
  - Add a workbench-owned collaboration network boundary.
  - Connect to the FastAPI signaling server for room and SDP/ICE exchange.
  - Support the first milestone topology of one host and one client per room.
  - Establish WebRTC peer connections with STUN-based ICE candidates.
  - Send pen preview samples over an unreliable unordered lane.
  - Send durable commands over a reliable ordered lane.
  - Remove session-local remote previews when their final command envelope is
    accepted by the collaboration coordinator.
- Non-Goals:
  - Do not route canvas pointer samples through `WorkspaceBloc`.
  - Do not implement TURN relay in this milestone.
  - Do not implement multi-user conflict resolution beyond host/client P2P.
  - Do not introduce a monorepo or shared protocol package yet.
  - Do not render the host document in the client workspace in this milestone.
  - Do not import or save remote session data into the local collection in this
    milestone.

## Decisions
- Decision: Keep Flutter and server in separate repositories for now.
  - Reason: Both projects already have separate git repositories and OpenSpec
    roots. Matching change IDs give enough coordination without a monorepo
    migration.
- Decision: Model the user's UDP/TCP split as two WebRTC DataChannels.
  - Reason: Raw UDP/TCP has poor NAT and mobile network behavior. WebRTC
    provides ICE/STUN traversal while still allowing unreliable and reliable
    channel semantics.
- Decision: Use `flutter_webrtc` for the first concrete WebRTC adapter.
  - Reason: The project is a Flutter app, and `flutter_webrtc` provides
    `RTCPeerConnection`, SDP offer/answer handling, ICE candidate callbacks, and
    `RTCDataChannel` support needed by this milestone.
- Decision: Limit the first client flow to one host and one client per room.
  - Reason: Two-peer P2P matches the initial signaling server contract and keeps
    command authority, offer routing, and conflict semantics tractable.
- Decision: Treat room creation as host peer registration.
  - Reason: The host must have a peer identifier and peer token before opening
    the signaling WebSocket. Using the credentials returned by `POST /rooms`
    avoids a second ambiguous host registration call.
- Decision: Use peer tokens for signaling WebSocket connections.
  - Reason: `peerId` alone does not prove ownership of a registered peer. The
    client must use the opaque token returned by the signaling server to connect
    as that peer.
- Decision: Send peer tokens through WebSocket subprotocols, not URL query
  strings.
  - Reason: Query strings are frequently captured by logs and diagnostics.
    Subprotocols keep peer tokens out of the URL while remaining portable for
    Flutter WebSocket clients.
- Decision: The host creates the WebRTC offer and the client returns the answer.
  - Reason: Fixed role behavior prevents offer glare in the first milestone and
    makes tests deterministic.
- Decision: Require `protocolVersion: 1` on every signaling and peer message.
  - Reason: Versioned envelopes keep Flutter validation aligned with the
    separate FastAPI server repository.
- Decision: Put collaboration orchestration under `lib/workbench/collaboration`.
  - Reason: Signaling, WebRTC sessions, and peer lifecycle are app-shell
    concerns that may depend on packages outside `editor_core`.
- Decision: Keep `flutter_webrtc` imports inside the concrete transport adapter.
  - Reason: The rest of the collaboration layer should depend on the
    `PeerTransport` abstraction so tests can use fakes and `editor_core` remains
    free of concrete network package imports.
- Decision: Keep editor-domain message DTOs independent from concrete WebRTC
  and WebSocket packages.
  - Reason: Protocol tests can validate message shape without requiring live
    network transports.
- Decision: Use `interactionId` to correlate realtime previews with durable
  commands.
  - Reason: The receiver can remove speculative preview strokes exactly when
    the authoritative command arrives, even when unreliable packets arrive late
    or out of order.
- Decision: Expose collaboration through the document-first secondary panel
  action cluster.
  - Reason: Collaboration is a document-session concern, not a handwriting
    tool. Keeping it beside inspector and runtime preserves the primary
    toolbar for pen, highlighter, eraser, selection, tool options, undo, and
    redo while matching the warm cream/coral document shell.
- Decision: Own collaboration session coordinators at the route/session level.
  - Reason: Host sessions must survive panel tab changes, and client join
    sessions must survive the room-code dialog closing. Panels and dialogs
    render state and issue commands, but the document route or remote
    collaboration route owns the actual signaling and WebRTC lifecycle.
  - Consequence: the coordinator must invalidate in-flight start operations
    when stopped or disposed, and route code must detach old editor stream
    subscriptions when replacing coordinators.
  - Consequence: async signaling handlers must capture the active operation
    generation and re-check it after every awaited transport or signaling call
    before sending relays, applying ICE, or emitting state.
- Decision: Buffer remote ICE candidates until the remote SDP description is
  applied.
  - Reason: Signaling messages can arrive before SDP on real networks, so the
    WebRTC adapter must not drop early candidates or fail candidate application
    just because SDP exchange is still in progress.

## Client Architecture
Proposed package layout:

```text
lib/workbench/collaboration/
  collaboration_session_coordinator.dart
  collaboration_message_codec.dart
  signaling_client.dart
  peer_transport.dart
  webrtc_peer_transport.dart
  remote_preview_store.dart
  widgets/collaboration_panel.dart
  widgets/library_join_collaboration_button.dart
  widgets/remote_collaboration_workspace_page.dart
```

`webrtc_peer_transport.dart` is the only planned production module that imports
`flutter_webrtc` in this milestone. Protocol models, message codecs, preview
stores, session coordination, tests with fake transports, and editor core code
should depend on local abstractions rather than `flutter_webrtc` types.

Role flow:

```text
Host creates room
  -> Host receives roomId, hostPeerId, and hostPeerToken
  -> Host opens /rooms/{roomId}/ws?peerId={hostPeerId}
     with subprotocols: modu-note.v1, peer-token.{hostPeerToken}
  -> Client joins room
  -> Client receives clientPeerId and clientPeerToken
  -> Client opens /rooms/{roomId}/ws?peerId={clientPeerId}
     with subprotocols: modu-note.v1, peer-token.{clientPeerToken}
  -> Host receives client presence
  -> Host creates SDP offer
  -> Client receives offer and creates SDP answer
  -> Host and client exchange ICE candidates
  -> WebRTC DataChannels open
```

The signaling server accepts validated WebSockets with only the `modu-note.v1`
subprotocol selected. The `peer-token.*` request subprotocol is credential
material and must not be echoed or logged.

Interaction flow:

```text
InkEditorController rawTraces
  -> CollaborationSessionCoordinator
  -> unreliable realtime DataChannel
  -> remote preview store
  -> follow-up remote workspace UI render overlay

InkEditorController publicEvents
  -> CollaborationSessionCoordinator
  -> reliable command DataChannel
  -> command de-duplication boundary
  -> preview cleanup by interactionId
```

Document shell entry:

```text
Document-first top chrome
  -> primary handwriting toolbar: pen, highlighter, eraser, selection,
     tool options, undo, redo
  -> secondary panel actions: inspector, runtime, collaboration
  -> collaboration panel: Host status, room code, peer status, errors
```

Library join entry:

```text
Library home
  -> Join session
  -> room-code entry
  -> remote collaboration workspace
  -> optional Save a copy / Import only after explicit user action
```

Host sessions start from an opened local note. Client sessions start from the
library because the client is joining the host's document state, not editing a
preselected local note. Remote session commands must stay out of local
collection persistence until the user explicitly imports or saves a copy.

## Shared Protocol Shape
Client-to-server signaling envelope:

```json
{
  "protocolVersion": 1,
  "type": "signal.offer",
  "messageId": "msg-offer-1",
  "toPeerId": "peer-client",
  "payload": {
    "sdp": "offer-sdp",
    "sdpType": "offer"
  }
}
```

Client-to-server signaling messages should omit `roomId`, `fromPeerId`, and
`sentAt`; the server stamps those fields when relaying the message.

Server-to-client signaling relay:

```json
{
  "protocolVersion": 1,
  "type": "signal.offer",
  "messageId": "msg-offer-1",
  "roomId": "room-1",
  "fromPeerId": "peer-host",
  "toPeerId": "peer-client",
  "sentAt": "2026-05-21T12:00:00Z",
  "payload": {
    "sdp": "offer-sdp",
    "sdpType": "offer"
  }
}
```

The signaling server accepts only `signal.offer`, `signal.answer`, and
`signal.iceCandidate` over the WebSocket. Preview and command messages belong
to peer DataChannels and are rejected by the signaling server.

Realtime preview sample:

```json
{
  "protocolVersion": 1,
  "type": "preview.pen.sample",
  "messageId": "msg-preview-17",
  "interactionId": "peer-a:session-1:pointer-4:stroke-8",
  "seq": 17,
  "documentId": "doc-1",
  "pageId": "page-1",
  "x": 120.4,
  "y": 88.1,
  "pressure": 0.72,
  "sentAt": "2026-05-21T12:00:00Z"
}
```

Durable command:

```json
{
  "protocolVersion": 1,
  "type": "command.stroke.commit",
  "messageId": "msg-command-03",
  "commandId": "cmd-03",
  "interactionId": "peer-a:session-1:pointer-4:stroke-8",
  "finalizesInteractionId": "peer-a:session-1:pointer-4:stroke-8",
  "documentId": "doc-1",
  "pageId": "page-1",
  "baseRevision": 41,
  "payload": {
    "stroke": {}
  },
  "sentAt": "2026-05-21T12:00:01Z"
}
```

Receiver behavior:

1. Reject messages with missing or unsupported `protocolVersion`.
2. Treat WebSocket handshake failures such as invalid tokens or duplicate peer
   connections as close-code `1008` credential/session failures.
3. Treat connected WebSocket errors such as malformed payloads, unsupported
   versions, spoofed senders, unsupported message types, and unavailable targets
   as structured `type: "error"` envelopes.
4. Apply valid preview samples to a session-local remote preview store.
5. Ignore duplicate or stale preview samples by `{interactionId, seq}`.
6. Apply reliable commands through an editor-owned command ingress.
7. Remove the matching preview when `finalizesInteractionId` is present.
8. Remember finalized interaction IDs briefly so late unreliable preview
   packets do not recreate stale previews.
9. Expire previews that never receive a final command.

## Risks / Trade-offs
- WebRTC plugin behavior can differ by platform.
  - Mitigation: keep `PeerTransport` abstract and test codec/coordinator logic
    with fake transports.
- Concrete `flutter_webrtc` types can leak across architecture boundaries.
  - Mitigation: keep imports in `webrtc_peer_transport.dart` and cover the
    boundary with architecture tests.
- Peer credentials can be lost or mixed between rooms.
  - Mitigation: model room-scoped peer credentials explicitly and require the
    signaling client to use the credentials returned by the current room or join
    response.
- Peer tokens can leak through diagnostics.
  - Mitigation: pass tokens through WebSocket subprotocols instead of URL query
    strings and redact raw peer tokens from logs, UI errors, crash diagnostics,
    and test output.
- Reliable commands can arrive before late unreliable preview packets.
  - Mitigation: maintain a finalized-interaction cache and discard late
    previews for finalized IDs.
- Simultaneous offer creation can create WebRTC glare.
  - Mitigation: make host the offerer and client the answerer for the first
    milestone.
- Server and client protocol shapes can drift while repos are separate.
  - Mitigation: require `protocolVersion` on every signaling and peer envelope.
- Remote command replay can conflict with local document state.
  - Mitigation: start with host/client P2P and base revision metadata; defer
    full conflict resolution to a later proposal.

## Migration Plan
1. Add protocol DTOs and codec tests.
2. Add fake signaling and fake peer transport tests.
3. Add WebRTC transport behind the `PeerTransport` interface.
4. Wire raw trace and public event subscriptions through a workbench-owned
   coordinator.
5. Add remote preview cleanup and stale packet tests.

## Open Questions
- Should host authority become mandatory for durable command acceptance, or can
  both peers apply commands optimistically after the two-peer MVP is proven?
- Which later proposal should introduce multi-client rooms: host-authoritative
  star topology or peer mesh?
