## 1. Specification
- [x] 1.1 Update `realtime-collaboration-client` requirements for editable
  joined workspaces and bidirectional durable command flow.
- [x] 1.2 Validate the change with `openspec validate update-collaborative-peer-editing --strict`.

## 2. Collaboration Session Flow
- [x] 2.1 Extend `CollaborationSessionCoordinator` so both host and client roles
  can attach an editable controller and send local preview/command events.
- [x] 2.2 Add echo prevention around authoritative remote command replay.
- [x] 2.3 Track accepted remote command identifiers before applying preview
  finalization or advancing remote/session state.
- [x] 2.4 Implement host-authoritative acceptance/resync behavior for stale
  client-origin durable commands.
- [x] 2.5 Track pending, accepted, and rejected local command states so
  host-accepted copies of client commands acknowledge instead of reapplying.
- [x] 2.6 Add durable command origin metadata and preserve it through host
  acceptance, authoritative replay, undo, and redo.
- [x] 2.7 Scope collaborative undo/redo to local-origin accepted commands.
- [x] 2.8 Add `document.resync` reliable-lane envelope handling with
  `rejectedCommandIds`, embedded snapshot, reason, and sent timestamp.

## 3. Joined Client Workspace
- [x] 3.1 Replace the read-only joined canvas with the document-first editor
  shell once a valid snapshot is applied.
- [x] 3.2 Keep waiting, connection error, and document error states visible
  before the editable workspace is ready.
- [x] 3.3 Preserve explicit Save copy and Import behavior without automatic
  local collection writes.
- [x] 3.4 Surface a non-fatal diagnostic when stale resync rejects pending local
  edits.

## 4. Tests
- [x] 4.1 Add coordinator tests for host-to-client and client-to-host editing.
- [x] 4.2 Add tests for duplicate command and echo-loop prevention.
- [x] 4.3 Add stale revision/resync tests for client-origin commands.
- [x] 4.4 Add widget tests that prove joined clients can access normal editor
  controls after snapshot bootstrap.
- [x] 4.5 Add tests that host-accepted pending client commands do not reapply
  the local mutation.
- [x] 4.6 Add tests for collaborative undo/redo ownership behavior.
- [x] 4.7 Add tests that stale resync rejects only matching pending command
  identifiers from `document.resync`.
- [x] 4.8 Add tests that command origin metadata survives host acceptance and
  authoritative replay.
- [x] 4.9 Add tests that redo cannot apply remote-origin commands or send a
  durable redo command when no local-origin redo is available.
- [x] 4.10 Add strict `document.resync` validation tests for rejected command
  identifiers, embedded snapshot, reason, and sent timestamp.
- [x] 4.11 Add tests that malformed `document.resync` does not reject pending
  commands or replace session-local document state.

## 5. Verification
- [x] 5.1 Run `dart format` on changed Dart files.
- [x] 5.2 Run focused collaboration widget/unit tests.
- [x] 5.3 Run `flutter analyze` or document why it could not be run.
