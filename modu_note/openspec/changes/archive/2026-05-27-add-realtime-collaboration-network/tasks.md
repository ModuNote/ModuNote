## 1. Protocol Models
- [x] 1.1 Define typed collaboration message models for signaling relays,
  preview samples, durable command envelopes, chat messages, and structured
  errors.
- [x] 1.2 Require `protocolVersion: 1` on signaling-facing and peer DataChannel
  envelopes, and reject missing or unsupported versions.
- [x] 1.3 Model client-to-server signaling envelopes without `roomId`,
  `fromPeerId`, or `sentAt`, and model server-to-client signaling envelopes with
  server-stamped `roomId`, `fromPeerId`, and `sentAt`.
- [x] 1.4 Add JSON codec tests for valid payloads, unknown message types,
  malformed fields, peer message shapes, and protocol version handling.
- [x] 1.5 Document public collaboration Dart types and declare explicit return
  types.

## 2. Signaling Client
- [x] 2.1 Define a signaling client interface for room creation, room listing,
  peer registration, WebSocket connection, and SDP/ICE message exchange.
- [x] 2.2 Model first-milestone room roles as one host and one client.
- [x] 2.3 Treat room creation responses as host peer registration credentials
  containing room ID, host peer ID, host role, and host peer token.
- [x] 2.4 Treat room join responses as client peer registration credentials
  containing room ID, client peer ID, client role, and client peer token.
- [x] 2.5 Require the signaling adapter to pass the current peer token through
  WebSocket subprotocols instead of URL query strings.
- [x] 2.6 Require the signaling adapter to expect only `modu-note.v1` as the
  accepted WebSocket subprotocol.
- [x] 2.7 Redact raw peer tokens from logs, UI errors, diagnostics, and test
  output.
- [x] 2.8 Implement a FastAPI-compatible signaling adapter behind the interface.
- [x] 2.9 Add fake-client tests for room lifecycle, credential storage,
  peer presence, stale startup, disconnect, and malformed signaling errors at
  the coordinator boundary.
- [x] 2.10 Add signaling tests for client-sent envelopes omitting `roomId`,
  `fromPeerId`, and `sentAt`; server-stamped relays; allowed signaling types;
  peer-message rejection from signaling codecs; protocol version handling; and
  connected `error` envelopes.

## 3. Peer Transport
- [x] 3.1 Define a `PeerTransport` abstraction with separate realtime and
  command lanes.
- [x] 3.2 Make the host peer create SDP offers and the client peer create SDP
  answers.
- [x] 3.3 Add `flutter_webrtc` as the concrete WebRTC implementation dependency
  for this milestone.
- [x] 3.4 Implement `webrtc_peer_transport.dart` with `flutter_webrtc`
  `RTCPeerConnection`, SDP offer/answer handling, ICE candidate exchange, and
  DataChannel creation.
- [x] 3.5 Configure the realtime DataChannel as unordered and unreliable, and
  configure the command DataChannel as ordered and reliable.
- [x] 3.6 Keep `flutter_webrtc` imports out of protocol models, message codecs,
  session coordination, preview storage, and `editor_core`.
- [x] 3.7 Add fake-transport tests for role-based offer/answer flow, lane
  selection, ordering assumptions, disconnect behavior, and send failure
  handling.
- [x] 3.8 Buffer remote ICE candidates until the remote SDP description is set.

## 4. Editor Integration
- [x] 4.1 Add a workbench-owned collaboration session coordinator that subscribes
  to editor raw traces and public events without routing pointer samples through
  `WorkspaceBloc`.
- [x] 4.2 Assign stable `interactionId` values at preview start and preserve the
  same ID on the final durable command.
- [x] 4.3 Apply remote preview messages to a session-local preview store while
  keeping visual remote canvas rendering in the follow-up workspace UI proposal.
- [x] 4.4 Reject duplicate durable remote command envelopes and finalize matching
  preview entries while keeping editor-owned document command ingress in the
  follow-up workspace UI proposal.
- [x] 4.5 Keep session coordinator ownership at the document or remote
  collaboration route instead of inside transient panels or dialogs.
- [x] 4.6 Invalidate pending session startup when a coordinator is stopped or
  disposed, and close late-arriving signaling or transport resources.
- [x] 4.7 Detach old editor stream subscriptions when coordinator ownership
  changes or the workspace route is disposed.
- [x] 4.8 Guard async signaling handlers with operation generation checks so
  stopped sessions cannot send stale offers, answers, ICE candidates, or state
  updates after awaited transport work resumes.
- [x] 4.9 Add host-side delayed startup tests for `createRoom` and signaling
  `connect`, matching the existing client-side stale startup coverage.

## 5. Preview Finalization
- [x] 5.1 Remove remote previews when a command with `finalizesInteractionId`
  applies successfully.
- [x] 5.2 Ignore late unreliable preview packets for recently finalized
  interaction IDs.
- [x] 5.3 Expire abandoned remote previews after a bounded timeout.

## 6. Document Shell UI
- [x] 6.1 Add a first-party collaboration panel contribution that appears in
  the document-first secondary panel action cluster beside inspector and
  runtime.
- [x] 6.2 Keep collaboration out of the primary handwriting toolbar.
- [x] 6.3 Keep the document collaboration panel Host-only with room-code
  controls reserved for the signaling client.
- [x] 6.4 Keep collaboration panel UI in the workbench collaboration module
  instead of embedding it directly in the document shell file.
- [x] 6.5 Wire pending, connected, and error states to the collaboration session
  coordinator once the signaling client exists.
- [x] 6.6 Verify compact and mid-width layouts keep collaboration reachable
  without overlapping handwriting controls or the note page.

## 7. Library Join UI
- [x] 7.1 Add a library-home Join collaboration action for client sessions that
  do not start from a local note.
- [x] 7.2 Add a room-code entry flow that enables Join once a room code is
  present and signaling is wired.
- [x] 7.3 Verify the library Join collaboration flow remains reachable on
  compact screens.
- [x] 7.4 Add a remote collaboration workspace route that is not backed by a
  local `LibraryNoteEntry`.
- [x] 7.5 Keep remote sessions isolated from local collection writes; explicit
  Save a copy or Import behavior is covered by the follow-up workspace UI
  proposal.

## 8. Verification
- [x] 8.1 Run focused collaboration unit tests.
- [x] 8.2 Run architecture boundary tests to ensure `editor_core` does not
  import workbench, signaling, `flutter_webrtc`, or WebRTC adapters.
- [x] 8.3 Run relevant Flutter tests with `flutter test`.
