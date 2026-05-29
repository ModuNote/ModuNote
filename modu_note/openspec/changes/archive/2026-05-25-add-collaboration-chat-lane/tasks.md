## 1. Protocol Models
- [x] 1.1 Add typed Dart models for `chat.message` and `chat.typing`
      envelopes with explicit field types and documentation comments.
- [x] 1.2 Add JSON encode/decode support for chat envelopes in the
      collaboration message codec.
- [x] 1.3 Validate protocol version, message type, room identifier, remote
      sender identifier, non-empty message body, maximum message length, and
      typing payload shape.
- [x] 1.4 Add codec tests for valid chat messages, typing indicators, malformed
      payloads, unsupported versions, duplicate IDs, spoofed sender metadata,
      empty text, and oversized text.
- [x] 1.5 Scope locally generated chat and typing message identifiers with the
      local peer identifier.

## 2. Peer Transport
- [x] 2.1 Extend `PeerTransport` with `chatMessages` and `sendChat` APIs.
- [x] 2.2 Update fake transports used by tests to model chat lane receive,
      send, close, and failure behavior.
- [x] 2.3 Add a reliable ordered WebRTC chat DataChannel to
      `webrtc_peer_transport.dart`.
- [x] 2.4 Implement lane-specific readiness so preview and command lanes govern
      drawing readiness while chat readiness governs composer availability.
- [x] 2.5 Verify `flutter_webrtc` imports remain isolated to the concrete
      transport adapter.

## 3. Session Chat State
- [x] 3.1 Add a session-local chat store for accepted messages, pending local
      messages, sent-locally messages, failed sends, unread counts, and remote
      typing state.
- [x] 3.2 Wire `CollaborationSessionCoordinator` to send local chat messages
      over `sendChat`.
- [x] 3.3 Wire coordinator chat message subscriptions to decode remote chat
      envelopes and update the chat store.
- [x] 3.4 Reject chat envelopes whose room or sender metadata does not match the
      active session and known remote peer.
- [x] 3.5 Clear chat state, typing indicators, pending sends, and unread counts
      when a collaboration session stops or is disposed.
- [x] 3.6 Add tests for send success, send failure, duplicate remote messages,
      spoofed sender rejection, peer leave cleanup, and session reset cleanup.
- [x] 3.7 Reject malformed chat payloads without surfacing unhandled stream
      errors or closing the collaboration session.
- [x] 3.8 Treat typing transmission as best-effort and ignore send failures.

## 4. Collaboration Panel UI
- [x] 4.1 Add a Chat view inside the existing collaboration panel using a
      compact segmented control or tabs for Session and Chat.
- [x] 4.2 Add a scrollable message list with local/remote alignment, sender role
      labels, timestamps, failed/pending state, and empty state.
- [x] 4.3 Add a bounded composer with a send icon button, disabled states for
      empty input and unavailable chat lane, and retry affordance for failed
      messages.
- [x] 4.4 Add typing indicator display and typing event emission with bounded
      debounce/timeout behavior.
- [x] 4.5 Add unread badges on the collaboration action and Chat segment when
      incoming messages are not visible.
- [x] 4.6 Ensure chat UI remains in the workbench collaboration module and does
      not move chat state into editor core or local collection persistence.

## 5. Responsive and Accessibility Verification
- [x] 5.1 Add widget tests for wide panel layout, compact panel or sheet layout,
      composer reachability, unread badge behavior, and panel close/reopen
      state preservation.
- [x] 5.2 Add accessibility coverage for semantic labels, focus traversal,
      disabled send button state, and keyboard text entry.
- [x] 5.3 Verify chat UI does not overlap the primary handwriting toolbar,
      document page, or secondary panel action cluster.
- [x] 5.4 Verify local note snapshots and remote workspace save/import flows do
      not persist chat messages.

## 6. Validation
- [x] 6.1 Run `dart format` on changed Dart and test files.
- [x] 6.2 Run focused collaboration unit and widget tests.
- [x] 6.3 Run `flutter analyze`.
- [x] 6.4 Run relevant architecture boundary tests for `editor_core`,
      `flutter_webrtc`, and collaboration module imports.
