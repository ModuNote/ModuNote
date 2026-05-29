## Context
The current collaboration client uses the FastAPI server only for room
discovery and SDP/ICE signaling. After negotiation, peer data moves over
WebRTC DataChannels:

- realtime pen preview samples over an unreliable unordered lane
- durable editor commands over a reliable ordered lane

Chat is collaboration-session data, but it is not an editor command and should
not enter the note document model. It needs reliable ordered delivery and UI
state, but it does not need server relay or durable storage for the first
milestone.

## Goals / Non-Goals
- Goals:
  - Add first-party in-app chat for the active host/client collaboration room.
  - Keep chat transport separate from preview and editor command lanes.
  - Keep the signaling server free of chat relay responsibilities.
  - Keep chat state session-local and separate from local note collection
    persistence.
  - Provide a compact collaboration panel UI that works beside the document
    page without competing with handwriting controls.
- Non-Goals:
  - Do not add server-stored chat history.
  - Do not add moderation, search, message deletion, attachments, or rich text.
  - Do not use chat messages as editor commands or document annotations.
  - Do not support more than the current one host and one client room topology.

## Decisions
- Decision: Use a third WebRTC DataChannel named for chat.
  - Reason: Chat requires ordered reliable delivery, but it should not share the
    editor command lane because command backpressure or validation failures
    should not block conversation UI, and chat payloads should not be decoded as
    editor mutations.
- Decision: Treat preview and command lanes as the drawing readiness boundary,
  and treat chat lane readiness as a separate UI capability.
  - Reason: Chat should not block the primary collaboration workflow. If the
    chat DataChannel is delayed or unavailable, users should still be able to
    draw collaboratively while the Chat view disables only message composition.
- Decision: Keep chat peer-to-peer and do not change the signaling server.
  - Reason: The collaboration server contract explicitly limits the server to
    discovery and negotiation. Peer-to-peer chat preserves that boundary and is
    enough for the first host/client session.
- Decision: Model chat messages as versioned collaboration envelopes.
  - Reason: The existing collaboration codec already rejects unsupported
    versions and unknown message types. Chat should get the same protocol drift
    protection as previews and commands.
- Decision: Scope local chat and typing message identifiers with the local peer
  identifier.
  - Reason: Host and client sessions each use local deterministic counters. A
    peer-scoped identifier prevents both peers from producing the same visible
    chat message ID, which would otherwise make duplicate suppression drop a
    valid remote message.
- Decision: Do not trust sender display metadata from peer chat envelopes.
  - Reason: Chat messages are not server-stamped. The receiver must validate
    `roomId` and `senderPeerId` against the active session, and derive the
    visible sender role from known room credentials instead of trusting a role
    value supplied by the remote peer.
- Decision: Store chat state in a session-local chat store owned by the
  collaboration coordinator or route.
  - Reason: Chat is scoped to the active room. It should be cleared on session
    stop and should not be written into local note snapshots unless a future
    approved proposal explicitly adds export or persistence.
- Decision: Put the chat UI inside the collaboration panel, not the primary
  handwriting toolbar.
  - Reason: Chat is a session coordination surface. The primary toolbar should
    stay focused on pen, highlighter, eraser, selection, tool options, undo, and
    redo.
- Decision: Use a compact tab or segmented switch inside the collaboration
  panel for Session and Chat views.
  - Reason: The existing collaboration panel already owns host status, room
    code, peer state, and errors. A local panel switch keeps chat discoverable
    without introducing a second floating surface.
- Decision: Show unread state on the collaboration panel action when the panel
  is closed or not showing Chat.
  - Reason: Users need a lightweight signal that a peer has sent a message
    while they are drawing.

## Transport Shape
The peer transport boundary should grow from two logical message lanes to
three:

```text
PeerTransport
  localIceCandidates
  realtimeMessages     -> preview.pen.sample, unreliable unordered
  commandMessages      -> command.*, reliable ordered
  chatMessages         -> chat.*, reliable ordered
  readyStates
  sendRealtime(message)
  sendCommand(message)
  sendChat(message)
```

The WebRTC adapter should create the chat DataChannel during host offer setup
and bind the remote chat DataChannel on the client. The transport should expose
typed readiness for the preview, command, and chat lanes. The collaboration
session may enter the connected drawing state when preview and command lanes are
ready. The Chat composer remains disabled until chat readiness is true.

## Protocol Shape
Initial chat message:

```json
{
  "protocolVersion": 1,
  "type": "chat.message",
  "messageId": "chat-17",
  "roomId": "room-1",
  "senderPeerId": "peer-host",
  "body": "Can you check the highlighted equation?",
  "sentAt": "2026-05-25T12:00:00Z"
}
```

Typing indicator:

```json
{
  "protocolVersion": 1,
  "type": "chat.typing",
  "messageId": "typing-4",
  "roomId": "room-1",
  "senderPeerId": "peer-client",
  "isTyping": true,
  "sentAt": "2026-05-25T12:00:03Z"
}
```

Receiver behavior:

1. Reject missing or unsupported `protocolVersion`.
2. Reject unknown chat message types without surfacing an unhandled stream
   error or closing the collaboration session.
3. Reject malformed JSON and structurally invalid chat payloads without
   surfacing an unhandled stream error or closing the collaboration session.
4. Reject envelopes whose `roomId` does not match the active room.
5. Reject remote envelopes whose `senderPeerId` does not match the known remote
   peer for the active session.
6. Reject local echo envelopes whose `senderPeerId` matches the local peer.
7. Derive sender role for display from session credentials, not from the chat
   payload.
8. Reject empty text messages and messages over the configured length limit.
9. Drop duplicate `messageId` values without adding another visible message.
10. Order visible messages by accepted receive order, while retaining `sentAt`
   for display.
11. Clear typing indicators when a message arrives from the same peer, when the
   peer leaves, or when the typing timeout expires.
12. Treat typing transmission as best-effort; send failures must not create a
   failed visible message or an unhandled future error.
13. Clear all session-local chat state when the collaboration session stops.

## UI Composition
Document collaboration panel:

```text
Collaboration action button
  - icon: people/message-style collaboration icon
  - badge: unread chat count when panel is closed or Chat is not active

Collaboration panel
  Header
    - room code / connected peer status
    - close button
  Segmented switch
    - Session
    - Chat
  Session view
    - existing host/join status, room code, peer state, structured errors
  Chat view
    - scrollable message list
    - local messages aligned trailing
    - remote messages aligned leading
    - small sender role label and timestamp
    - typing indicator row above composer
    - single-line composer that grows within a bounded height
    - send icon button, disabled for empty text or unavailable chat lane
```

Responsive behavior:

- Wide document view: the panel appears as the existing floating secondary
  panel near the document chrome. Chat history should have a stable max height
  and avoid covering the primary floating handwriting toolbar.
- Compact document view: the panel may render as a bottom sheet or constrained
  overlay. The composer must remain reachable above the keyboard and must not
  overlap the page toolbar.
- Closed panel: incoming messages increment an unread badge on the
  collaboration action.
- Open Session view: incoming messages increment the Chat segment badge.
- Open Chat view: incoming messages append to the list and mark as read after
  they become visible.

Empty and failure states:

- No messages: show a compact empty row inside the message list area, not a
  full-page illustration or marketing copy.
- Disconnected peer: keep history visible and disable the composer with a
  concise status line.
- Send failure: mark the local message as failed and allow retry while keeping
  the text payload local to the session.
- Local send success: mark the local message as `sentLocally`; do not display
  delivered, read, or receipt states in this proposal.

## Risks / Trade-offs
- Extra DataChannel readiness can complicate session status.
  - Mitigation: expose lane-specific readiness and keep drawing connected when
    preview and command lanes are ready, even if chat remains unavailable.
- Chat state can accidentally leak into note persistence.
  - Mitigation: keep chat storage under collaboration session state and add
    tests that local collection snapshots do not include chat messages.
- Reliable chat messages can still fail if the peer disconnects.
  - Mitigation: keep local pending, sent-locally, and failed states; avoid
    claiming remote delivery without a later acknowledgement proposal.
- The collaboration panel can become visually crowded.
  - Mitigation: split Session and Chat views with a compact segmented control,
    keep panel dimensions stable, and verify compact and wide widget layouts.

## Migration Plan
1. Add chat protocol models and codec tests.
2. Extend `PeerTransport` and fake transports with chat lane APIs.
3. Add the WebRTC chat DataChannel in the concrete transport adapter.
4. Add session-local chat store and coordinator send/receive wiring.
5. Add collaboration panel Chat UI and unread badge behavior.
6. Add focused unit/widget tests and run collaboration test coverage.

## Open Questions
- Should failed outbound messages retry automatically after reconnect, or only
  after explicit user action?
