# Change: Add collaboration chat lane

## Why
Collaboration sessions need lightweight in-app conversation so host and client
can coordinate while drawing without leaving the note workspace or relying on
external messengers.

The existing collaboration architecture already separates low-latency previews
from reliable editor commands over WebRTC DataChannels. Chat should follow the
same peer-owned model instead of making the signaling server a message relay.

## What Changes
- Add a dedicated reliable ordered WebRTC DataChannel for collaboration chat
  messages.
- Extend the peer transport boundary with chat-specific incoming and outgoing
  message APIs, separate from preview and editor command lanes.
- Add typed chat protocol models for text messages, delivery metadata, and
  typing indicators.
- Add a session-local chat store that preserves message order, sender metadata,
  delivery state, unread counts, and typing state for the active room.
- Add a document collaboration panel chat surface with message history,
  participant labels, typing affordance, unread badge, and compact composer.
- Keep chat traffic out of the FastAPI signaling WebSocket and out of local
  note persistence.
- Validate incoming chat room and sender metadata against the active
  collaboration session before updating chat UI state.
- Add focused unit and widget tests for codec behavior, transport lane routing,
  session lifecycle cleanup, and responsive chat UI.

## Impact
- Affected specs: `collaboration-chat`
- Affected code:
  - `lib/workbench/collaboration/collaboration_models.dart`
  - `lib/workbench/collaboration/collaboration_message_codec.dart`
  - `lib/workbench/collaboration/peer_transport.dart`
  - `lib/workbench/collaboration/webrtc_peer_transport.dart`
  - `lib/workbench/collaboration/collaboration_session_coordinator.dart`
  - new chat store and collaboration panel chat widgets under
    `lib/workbench/collaboration/`
  - focused collaboration unit/widget tests under
    `test/workbench/collaboration/`
- Related changes:
  - Builds on `add-realtime-collaboration-network`.
  - Does not require a FastAPI server change because chat is peer-to-peer after
    WebRTC negotiation.
- Non-goals:
  - No server-side chat history, moderation, search, or cross-session message
    persistence in this proposal.
  - No multi-client room fan-out beyond the existing host/client topology.
  - No attachment, image, voice, or rich-text chat payloads.
  - No peer delivery acknowledgement, read receipt, or remote receipt claim.
