# Change: Add remote collaboration workspace UI

## Why
The collaboration client can now connect to a host room, but the joined client
still sees an isolated placeholder instead of the host's note. The next
milestone needs a remote workspace that bootstraps from host document state,
renders the host page, shows realtime pen previews, and keeps local collection
writes explicit.

## What Changes
- Send an initial host document snapshot over the reliable WebRTC command lane
  once the peer connection is ready.
- Version the snapshot's document payload separately from the collaboration
  envelope so unsupported document serialization formats can be rejected
  deterministically.
- Replace the connected-client placeholder with a remote workspace canvas that
  renders the host document without requiring a local `LibraryNoteEntry`.
- Render unreliable pen previews as a transient overlay above the remote
  document, keyed by `interactionId`.
- Apply durable remote commands through an editor-owned command ingress that
  validates document, page, revision, and duplicate command metadata before
  mutating the remote session document.
- Reject durable commands that arrive before the first valid snapshot with a
  structured `missingSnapshot` diagnostic in this milestone.
- Keep client sessions read-only with respect to the user's local collection
  until the user explicitly chooses Save a copy or Import.
- Add loading, waiting, disconnected, rejected-command, and save/import UI
  states for the remote workspace.

## Impact
- Affected specs: `realtime-collaboration-client`
- Affected code: `lib/workbench/collaboration`, remote workspace route,
  document snapshot encoding, editor command ingress adapters, preview overlay,
  and collaboration tests
- Depends on: `add-realtime-collaboration-network`
