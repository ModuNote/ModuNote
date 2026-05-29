# collaboration-chat Specification

## Purpose
TBD - created by archiving change add-collaboration-chat-lane. Update Purpose after archive.
## Requirements
### Requirement: Dedicated peer chat lane
The Flutter app SHALL provide a dedicated reliable ordered WebRTC DataChannel
for collaboration chat traffic, separate from realtime preview and durable
editor command lanes.

#### Scenario: Open chat lane with peer transport
- **WHEN** a host/client WebRTC collaboration session is negotiated
- **THEN** the peer transport SHALL create or bind a chat DataChannel
- **AND** the chat DataChannel SHALL use reliable ordered delivery semantics
- **AND** chat traffic SHALL NOT be sent over the realtime preview lane or
  durable editor command lane

#### Scenario: Keep chat out of signaling server
- **WHEN** the user sends or receives an in-app chat message
- **THEN** the app SHALL exchange the message over the WebRTC chat DataChannel
- **AND** the app SHALL NOT send `chat.*` messages to the FastAPI signaling
  WebSocket

### Requirement: Typed chat protocol envelopes
The Flutter app SHALL encode and decode chat traffic using versioned typed
collaboration envelopes.

#### Scenario: Send text chat message
- **WHEN** the local user sends a non-empty chat message during a connected
  collaboration session
- **THEN** the app SHALL encode a `chat.message` envelope containing
  `protocolVersion`, `type`, `messageId`, `roomId`, `senderPeerId`,
  `body`, and `sentAt`
- **AND** the `messageId` SHALL be scoped by the local peer identifier so local
  chat counters cannot collide with remote peer chat counters
- **AND** the app SHALL send the encoded envelope over the chat DataChannel

#### Scenario: Send typing state
- **WHEN** the local user starts or stops typing in the chat composer
- **THEN** the app SHALL encode a `chat.typing` envelope containing
  `protocolVersion`, `type`, `messageId`, `roomId`, `senderPeerId`,
  `isTyping`, and `sentAt`
- **AND** the `messageId` SHALL be scoped by the local peer identifier so local
  typing counters cannot collide with remote peer typing counters
- **AND** the app SHALL send the encoded envelope over the chat DataChannel
  using bounded debounce or timeout behavior

#### Scenario: Reject invalid chat payload
- **WHEN** the app receives a chat envelope with a missing or unsupported
  `protocolVersion`, unsupported `type`, missing sender metadata, empty body,
  or oversized body
- **THEN** the app SHALL reject the envelope with a structured collaboration
  error
- **AND** the rejected payload SHALL NOT create or update a visible chat message
- **AND** the rejected payload SHALL NOT surface an unhandled stream error or
  close the collaboration session

#### Scenario: Reject spoofed chat sender metadata
- **WHEN** a remote chat envelope contains a `roomId` that does not match the
  active collaboration room
- **OR** the envelope contains a `senderPeerId` that does not match the known
  remote peer for the active session
- **OR** the envelope contains a `senderPeerId` that matches the local peer
- **THEN** the app SHALL reject the chat envelope with a structured
  collaboration diagnostic
- **AND** the rejected envelope SHALL NOT create a visible chat message, typing
  indicator, unread count, or delivery state
- **AND** the collaboration session SHALL remain active unless the transport
  itself fails

#### Scenario: Derive sender role from session state
- **WHEN** the app renders an accepted chat message or typing indicator
- **THEN** the app SHALL derive the visible sender role from active room
  credentials and known peer state
- **AND** the app SHALL NOT trust a peer-supplied role value from the chat
  envelope for display or authorization decisions

### Requirement: Session-local chat store
The Flutter app SHALL store collaboration chat state only for the active
collaboration session.

#### Scenario: Accept remote chat message
- **WHEN** a valid remote `chat.message` envelope is received
- **THEN** the app SHALL add one visible message to the active session chat
  store
- **AND** the app SHALL retain sender role, sender peer identifier, message
  body, send timestamp, and receive state for display

#### Scenario: Drop duplicate chat message
- **WHEN** a remote chat envelope arrives with a `messageId` already accepted in
  the active session
- **THEN** the app SHALL ignore the duplicate envelope
- **AND** the visible message list SHALL NOT show another copy of the message

#### Scenario: Clear chat on session stop
- **WHEN** the collaboration session is stopped, closed, or disposed
- **THEN** the app SHALL clear session-local chat messages, pending sends,
  failed send state, unread counts, and typing indicators
- **AND** cleared chat state SHALL NOT be written to local note snapshots or the
  local collection

### Requirement: Chat delivery and failure state
The Flutter app SHALL expose local delivery state for outbound chat messages.

#### Scenario: Show pending local message
- **WHEN** the local user submits a chat message while the chat lane is open
- **THEN** the app SHALL append a local pending message to the chat store
- **AND** the app SHALL mark the message `sentLocally` after the chat lane
  accepts the encoded payload
- **AND** the app SHALL NOT claim that the remote peer has received, delivered,
  or read the message

#### Scenario: Mark failed local message
- **WHEN** sending a chat message fails because the chat lane is unavailable or
  the transport rejects the send
- **THEN** the app SHALL keep the local message visible with a failed state
- **AND** the app SHALL provide a retry affordance while the collaboration
  session remains active

#### Scenario: Ignore typing send failure
- **WHEN** the app attempts to send a `chat.typing` envelope and the chat lane
  rejects the send
- **THEN** the app SHALL treat the typing signal as best-effort
- **AND** the app SHALL NOT create a visible failed chat message
- **AND** the app SHALL NOT surface an unhandled future error or close the
  collaboration session

#### Scenario: Keep drawing connected when chat lane is unavailable
- **WHEN** preview and command lanes are open but the chat lane is not open
- **THEN** the app SHALL allow collaborative drawing to remain connected
- **AND** the Chat composer SHALL remain disabled
- **AND** the Chat view SHALL show chat unavailable without closing the
  collaboration session

### Requirement: Collaboration panel chat UI
The Flutter app SHALL expose chat inside the document collaboration panel
without placing chat controls in the primary handwriting toolbar.

#### Scenario: Switch between session and chat views
- **WHEN** the collaboration panel is open
- **THEN** the panel SHALL provide a compact segmented control or tabs for
  Session and Chat views
- **AND** the Session view SHALL continue to show room code, peer status,
  connection state, and structured errors
- **AND** the Chat view SHALL show chat history, typing state, and the message
  composer

#### Scenario: Compose and send message
- **WHEN** the Chat view is visible
- **THEN** the panel SHALL show a bounded text composer and send icon button
- **AND** the send button SHALL be disabled for empty text or unavailable chat
  lane
- **AND** submitting a valid message SHALL clear the composer without changing
  the active drawing tool

#### Scenario: Display chat messages
- **WHEN** chat messages are present
- **THEN** the Chat view SHALL render a scrollable message list
- **AND** local messages SHALL be visually distinguishable from remote messages
- **AND** each message SHALL expose sender role and timestamp without clipping
  or overlapping the composer

### Requirement: Chat unread and typing affordances
The Flutter app SHALL surface incoming chat activity without interrupting
drawing.

#### Scenario: Show unread badge while chat is hidden
- **WHEN** a remote chat message arrives while the collaboration panel is closed
  or while the Chat view is not active
- **THEN** the app SHALL increment an unread count for the active session
- **AND** the collaboration panel action or Chat segment SHALL show an unread
  badge

#### Scenario: Mark messages read when chat is visible
- **WHEN** the user opens the Chat view and incoming messages become visible
- **THEN** the app SHALL clear the unread count for those messages
- **AND** the collaboration action badge SHALL be removed or updated

#### Scenario: Show remote typing indicator
- **WHEN** a valid remote `chat.typing` envelope indicates that the peer is
  typing
- **THEN** the Chat view SHALL show a compact typing indicator above the
  composer
- **AND** the indicator SHALL clear when a message arrives from the same peer,
  the peer leaves, or the typing timeout expires

### Requirement: Responsive chat layout
The Flutter app SHALL keep the chat panel usable on wide and compact document
workspaces without overlapping core writing controls.

#### Scenario: Render chat in wide document workspace
- **WHEN** the document workspace is rendered on a wide viewport
- **THEN** the Chat view SHALL fit within the existing secondary collaboration
  panel surface
- **AND** the message list and composer SHALL remain within stable panel bounds
- **AND** the panel SHALL NOT cover the primary handwriting toolbar

#### Scenario: Render chat in compact document workspace
- **WHEN** the document workspace is rendered on a compact viewport
- **THEN** the Chat view SHALL remain reachable through the collaboration
  action
- **AND** the composer SHALL remain reachable above the keyboard or compact
  overlay boundary
- **AND** the Chat view SHALL NOT hide the back action, primary handwriting
  controls, or active document page in an incoherent overlap

