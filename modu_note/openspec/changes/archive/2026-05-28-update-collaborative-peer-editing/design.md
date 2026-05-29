## Context
The current collaboration implementation already has the necessary transport
lanes for bidirectional traffic: an unreliable realtime preview DataChannel and
a reliable durable command DataChannel. The asymmetry is in the application
layer. Host routes attach a local `InkEditorController` to the
`CollaborationSessionCoordinator`, but joined client routes render a separate
read-only remote canvas and do not attach a mutating editor session.

The existing remote document controller applies host snapshots and host-origin
commands into session-local state. It is a good base for client editing, but it
must no longer be treated as a passive view model only.

## Goals
- Let host and client use the same note editor UI and interaction model during
  a connected collaboration session.
- Reuse the existing editor command/event surfaces rather than creating a
  collaboration-only editing stack.
- Preserve the existing local collection boundary for joined clients.
- Prevent command echo loops and duplicate remote application.
- Provide a deterministic first milestone for concurrent edits.

## Non-Goals
- Multi-user rooms beyond the existing one-host/one-client room model.
- Full CRDT/OT merge semantics.
- Automatic saving of joined client sessions into the local collection.
- Server-side durable document storage.

## Decisions
### Shared editable editor surface
Joined clients should transition from the waiting-for-snapshot state into a
normal document-first workspace backed by the session-local controller created
from the host snapshot. The client workspace should expose the same editing
toolbar and document controls as a local library note, with persistence actions
remaining explicit.

### Coordinator owns collaboration event flow
Both roles should call `attachEditor()` with the active editable
`InkEditorController`. The coordinator should continue to listen to
`rawTraces` for preview traffic and `publicEvents` for durable command traffic.
Remote commands should be applied through editor-owned authoritative ingress,
then marked accepted before any preview finalization.

### Echo prevention
When a remote command is applied authoritatively, any public events emitted by
that replay must not be sent back to the peer as new local commands. The
coordinator should track a scoped "applying remote command" state and accepted
command identifiers so replayed events and duplicates are ignored.

### Pending local command acknowledgement
Client editing should be optimistic: a local pen stroke or editor command should
appear immediately in the client workspace, then be tracked as pending until the
host broadcasts the accepted durable command. If the accepted command identifier
matches a pending local command, the client treats it as an acknowledgement and
updates revision metadata without applying the same mutation a second time.

The coordinator should track local command states:

- `pending`: sent locally but not yet accepted by the host.
- `accepted`: ordered by the host and safe to keep in the active document.
- `rejected`: discarded because the host could not merge it for this milestone.

### Command origin metadata
Every durable collaboration command should carry an `originPeerId` while a
collaboration session is active. The host must preserve this origin when it
accepts and rebroadcasts client commands, and authoritative replay must keep the
history entry tagged with the command's original peer rather than retagging it
as local work. Undo, redo, acknowledgement, and duplicate rejection should use
this origin metadata.

### Host-authoritative ordering for the first editable milestone
Concurrent edits can generate commands with incompatible document revisions.
For this milestone, the host remains the ordering authority:

- Host-origin commands use the host editor revision directly.
- Client-origin commands are sent to the host as proposed durable commands.
- The host applies accepted client commands to the host editor, then broadcasts
  the accepted authoritative command with the resulting revision.
- If a client command cannot be applied because its base revision is stale, the
  host sends a `document.resync` envelope with rejected command identifiers and
  a fresh snapshot; the client rejects the matching pending commands, replaces
  its session-local document state, and continues editing from that revision.

This keeps the first implementation deterministic without introducing CRDT or
operational transform complexity.

### Collaborative undo and redo
Undo and redo should not silently revert the other peer's work. For this
milestone, collaborative undo/redo is scoped to local-origin accepted commands.
Remote-origin commands can remain visible in editor history for rendering and
diagnostics, but the active undo/redo affordance should only mutate the document
when the next command belongs to the local peer and has already been accepted.
Redo follows the same ownership rule as undo: it may only operate on
local-origin accepted commands. If no redoable local-origin accepted command
exists, the action must not mutate the document or send a durable command.
The implementation must provide command origin ownership before enabling
collaborative undo/redo.

### Stale edit resync
When the host rejects stale client-origin commands, the client should not lose
optimistic edits silently. The resync path should use a structured
`document.resync` envelope containing `rejectedCommandIds`, an embedded
replacement snapshot, a reason, and a sent timestamp. The client should reject
only matching pending commands, clear their transient previews, replace the
session-local document from the embedded snapshot, and surface a non-fatal
collaboration diagnostic. The first milestone should not automatically replay
rejected commands after resync; that behavior would require a more complete
merge model.

`document.resync` is reserved for host-authoritative rejection of stale
client-origin commands. It must include at least one rejected command
identifier. Generic document refresh should continue to use snapshot behavior or
a future separate envelope.

## Risks
- Applying remote commands into the same editor that emits public events can
  create command loops if echo prevention is incomplete.
- Some existing UI widgets assume a route-scoped `WorkspaceBloc` owns the
  editor session; the remote client editor must either reuse that path or expose
  an equivalent session handle cleanly.
- Revision mismatch handling must fail closed: rejected command-lane payloads
  should not leave the document visually ready while the durable state is unsafe.
- Optimistic client edits can appear to disappear after host resync unless the
  rejection diagnostic is visible and pending command state is cleared
  consistently.
- Enabling undo/redo without command origin ownership can allow one peer to
  revert another peer's accepted work.

## Test Strategy
- Unit tests for bidirectional coordinator behavior:
  - client local editor events are sent over the command lane,
  - host receives client-origin commands and applies them to the host editor,
  - client receives accepted host/authoritative commands and applies them once,
  - host-accepted copies of pending client commands acknowledge instead of
    reapplying the local mutation,
  - replayed remote events are not echoed,
  - command origin metadata is preserved through host acceptance and
    authoritative replay,
  - stale client commands trigger `document.resync` instead of corrupting state,
  - stale resync marks rejected command identifiers as rejected,
  - undo/redo only applies local-origin accepted commands during collaboration,
  - malformed `document.resync` does not reject pending commands or replace
    session-local document state.
- Widget tests for joined client workspace:
  - waiting state before snapshot,
  - normal editor toolbar and canvas interaction after snapshot,
  - Save copy and Import remain disabled before snapshot and enabled after,
  - undo/redo affordances are disabled or diagnostic-producing when there is no
    local-origin accepted operation to undo or redo,
  - local collection is not mutated unless the user explicitly persists.
