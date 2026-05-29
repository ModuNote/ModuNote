## Context
The current client flow proves signaling and WebRTC connection setup. The
remote route intentionally avoids local notes, so it has no document model to
render after connection. A visible remote session therefore needs one more
application layer: host document bootstrap, session-local document state,
preview overlay rendering, and explicit local save/import controls.

The existing editor already owns document rendering and command application.
This change should reuse those surfaces instead of adding a second canvas
implementation inside collaboration widgets.

## Goals / Non-Goals
- Goals:
  - Render the host's active note in the connected client workspace.
  - Preserve the existing document-first visual system and canvas renderer.
  - Keep remote sessions session-local until explicit Save a copy or Import.
  - Apply realtime previews separately from durable document state.
  - Reject stale, duplicate, wrong-document, or wrong-page durable commands
    before they mutate the remote document.
  - Provide user-facing states for waiting on snapshot, connected, disconnected,
    command rejection, and save/import.
- Non-Goals:
  - Do not add TURN relay.
  - Do not persist remote sessions automatically.
  - Do not support multi-client merge or conflict resolution.
  - Do not make the client co-edit the host document unless a later proposal
    defines permission and command authority.

## Decisions
- Decision: Bootstrap client rendering with a reliable document snapshot.
  - Reason: Signaling only establishes peers, and previews are not authoritative
    document state. The client needs the host's current document before durable
    command replay can be meaningful.
- Decision: Version the document payload independently with
  `documentPayloadVersion`.
  - Reason: The collaboration envelope can stay on protocol version 1 while the
    editor's serialized document format evolves. Unsupported document payloads
    must fail before the client enters the ready state.
- Decision: Send the snapshot over the reliable WebRTC command lane.
  - Reason: The snapshot is peer-private document data and must be ordered with
    later durable commands. The FastAPI server remains signaling-only.
- Decision: Reject durable commands before the first valid snapshot.
  - Reason: Buffering commands would require timeout, size, reconnect, and
    revision policies. The first visible-session milestone is simpler and safer
    if pre-snapshot commands fail with `missingSnapshot` and wait for a fresh
    snapshot.
- Decision: Treat the remote workspace as session-local editor state.
  - Reason: A joining client has not selected a local note. The route should
    render host state without mutating the user's library.
- Decision: Reuse the existing document renderer and editor controller where
  possible.
  - Reason: Rendering two independent note engines will drift. A thin remote
    session controller can adapt host snapshots and remote commands into the
    same document model used by local notes.
- Decision: Keep preview rendering as an overlay.
  - Reason: Unreliable preview samples can arrive out of order or be abandoned.
    They should be removable without touching durable document history.
- Decision: Keep Save a copy and Import explicit.
  - Reason: Remote sessions can contain host-owned content. The user must
    choose when that content becomes part of their collection.

## Protocol Additions
Document snapshot envelope over the reliable command lane:

```json
{
  "protocolVersion": 1,
  "type": "document.snapshot",
  "messageId": "msg-snapshot-1",
  "snapshotId": "snapshot-1",
  "documentId": "doc-host-1",
  "activePageId": "page-1",
  "revision": 41,
  "documentPayloadVersion": 1,
  "payload": {
    "document": {}
  },
  "sentAt": "2026-05-27T12:00:00Z"
}
```

The snapshot payload should use the editor's structured document serialization
format rather than canvas pixels. The `documentPayloadVersion` field is
required, and version 1 is the only supported document payload version for this
milestone. A client that receives commands before the first snapshot rejects
them with a structured `missingSnapshot` diagnostic and does not buffer them.

## Remote Workspace State
```text
Join room
  -> connect signaling/WebRTC
  -> waitingSnapshot
  -> ready(document snapshot applied)
  -> render document + preview overlay
  -> apply reliable commands
  -> saveCopy/import only after explicit action
```

The route owns a remote session controller. The controller owns:

- active room and peer credentials
- `PeerTransport`
- latest accepted document revision
- session-local document model
- `RemotePreviewStore`
- accepted command identifiers
- save/import status

## UI Shape
The remote route should keep the latest document-first shell language while
removing local-note affordances that do not apply.

- Top chrome: back action, room status, host/client connection state, and
  compact overflow controls.
- Canvas area: host document page rendered with the existing page renderer.
- Preview overlay: transient remote pen/highlighter samples above the page.
- Local collection actions: Save a copy and Import remain disabled until the
  first valid snapshot is applied.
- Empty states:
  - waiting for host snapshot
  - host disconnected before snapshot
  - unsupported document snapshot
  - command rejected because the session is out of sync

The client workspace must not show the full local editing toolbar unless a later
permission proposal allows client-originated edits. Basic navigation, zoom, and
copy/import actions are allowed because they do not mutate the host document.

## Testing Strategy
- Codec tests for `document.snapshot`, malformed snapshot payloads, unknown
  document payload versions, missing `documentPayloadVersion`, and
  command envelope decoding without snapshot state assumptions.
- Coordinator tests for host snapshot publish, client snapshot apply, command
  rejection before snapshot, duplicate command rejection, and
  preview finalization.
- Widget tests for waiting snapshot, ready remote document, disconnected, and
  save/import states.
- Architecture tests to ensure remote workspace UI does not import
  `flutter_webrtc` directly and local library persistence is not called without
  explicit save/import.
- Network hardening tests for existing foundation behavior that is required by
  the visible remote workspace, including room-full rejection, invalid peer token
  handshake failures, close-code 1008 mapping, and connected signaling error
  envelopes.
