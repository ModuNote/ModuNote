## 1. Protocol And Snapshot Models
- [x] 1.1 Add a typed `document.snapshot` peer message model with
  `snapshotId`, `documentId`, `activePageId`, `revision`, structured document
  payload, `documentPayloadVersion`, `messageId`, `protocolVersion`, and
  `sentAt`.
- [x] 1.2 Extend the collaboration message codec to encode and decode
  `document.snapshot` on the reliable command lane only.
- [x] 1.3 Reject missing, malformed, unsupported-version, or wrong-lane
  snapshot envelopes, including missing or unsupported `documentPayloadVersion`,
  with structured collaboration errors.
- [x] 1.4 Add codec tests for valid snapshots, malformed payloads, unsupported
  document payload versions, missing `documentPayloadVersion`, unknown message
  types, and command envelope decoding without snapshot state assumptions.

## 2. Host Snapshot Publishing
- [x] 2.1 Add a host-side document snapshot provider that serializes the active
  local note through the existing editor document serialization surface.
- [x] 2.2 Send the initial snapshot after the reliable command DataChannel is
  ready and before sending subsequent durable commands.
- [x] 2.3 Re-send a fresh snapshot when a client reconnects with a new peer
  session instead of relying on stale client state.
- [x] 2.4 Add host coordinator tests for snapshot publish order, reconnect
  snapshot refresh, and snapshot send failure diagnostics.

## 3. Remote Session Document State
- [x] 3.1 Add a remote session controller that owns session-local document state,
  accepted command IDs, current revision, active page, and save/import status.
- [x] 3.2 Apply the first valid snapshot before rendering the remote canvas or
  accepting durable commands.
- [x] 3.3 Reject durable commands that arrive before the first valid snapshot
  with a structured `missingSnapshot` diagnostic; do not buffer commands in this
  milestone.
- [x] 3.4 Reject duplicate commands, wrong-document commands, wrong-page
  commands, stale revisions, and unsupported command payloads before mutating
  the session-local document, without coupling valid commands to the currently
  active page.
- [x] 3.5 Add controller tests for snapshot apply, command apply, stale command
  rejection, duplicate command rejection, command-before-snapshot rejection,
  accepted command ID integrity, and disconnect cleanup.

## 4. Remote Workspace UI
- [x] 4.1 Replace the connected-client placeholder with a remote workspace shell
  that renders waiting, ready, disconnected, and error states.
- [x] 4.2 Render the host document page using the existing document page
  renderer once the first snapshot is applied.
- [x] 4.3 Keep local editing toolbar controls hidden or disabled for client
  sessions until a later permission proposal allows client-originated edits.
- [x] 4.4 Assert that injected remote workspace coordinators are paired with the
  same remote session controller used for rendering.
- [x] 4.5 Provide compact and desktop layouts that keep the canvas visible,
  avoid overlap, and follow the latest document-first warm cream/coral UI
  system.
- [x] 4.6 Add widget tests for waiting snapshot, ready document, disconnected,
  command rejection, and compact layout states.

## 5. Preview Overlay
- [x] 5.1 Connect `RemotePreviewStore` to a remote page overlay that draws
  realtime preview samples without committing them to the document model.
- [x] 5.2 Remove preview overlay entries when matching durable commands finalize
  the same `interactionId`.
- [x] 5.3 Discard late preview samples after finalization and expire abandoned
  preview entries after the configured timeout.
- [x] 5.4 Add rendering and store integration tests for preview display,
  finalization, wrong document/page filtering, and late preview discard.
- [x] 5.5 Add store-level tests for abandoned preview cleanup.

## 5A. Peer Lane Error Handling
- [x] 5A.1 Drop malformed realtime preview payloads without changing durable
  document state or session status.
- [x] 5A.2 Fail malformed reliable command payloads with structured diagnostics
  instead of leaking async stream listener errors.
- [x] 5A.3 Keep fatal collaboration errors from being overwritten by subsequent
  DataChannel readiness updates.
- [x] 5A.4 Mark the remote document controller as errored when reliable command
  lane payloads fail before command decoding or application.
- [x] 5A.5 Reject durable commands whose envelope revision and embedded editor
  event revision differ.
- [x] 5A.6 Mark both coordinator and remote document state as errored when a
  decoded command-lane snapshot is rejected.

## 6. Save Copy And Import
- [x] 6.1 Keep remote session data out of local library persistence until the
  user explicitly selects Save a copy or Import.
- [x] 6.2 Enable Save a copy and Import only after a valid snapshot has been
  applied.
- [x] 6.3 Save or import a detached copy using the current session-local
  document state and preserve source room metadata for diagnostics.
- [x] 6.4 Add tests proving remote session startup, snapshot apply, previews, and
  commands do not call local collection persistence before explicit save/import.

## 7. Verification
- [x] 7.1 Run focused collaboration unit and widget tests.
- [x] 7.2 Run architecture boundary tests for editor core, workbench
  collaboration, WebRTC adapter imports, and local persistence isolation.
- [x] 7.3 Run `flutter analyze`.
- [x] 7.4 Run the relevant `flutter test` suite.

## 8. Network Foundation Hardening
- [ ] 8.1 Add focused tests for room-full rejection mapping from signaling
  responses into structured collaboration errors.
- [ ] 8.2 Add focused tests for invalid or missing peer-token WebSocket
  handshake failures, including close-code 1008 mapping.
- [ ] 8.3 Add focused tests for connected signaling `error` envelopes so they
  update collaboration state without entering WebRTC or editor command
  handling.
