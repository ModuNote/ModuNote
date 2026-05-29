# Change: Enable collaborative peer editing

## Why
Joined collaboration clients can currently view the host note but cannot use
the normal note editor controls. This makes collaboration asymmetric: the host
can edit and broadcast changes, while the client can only watch, save a copy, or
import after the session.

## What Changes
- Replace the read-only joined client workspace with an editable document-first
  workspace after the initial host snapshot is applied.
- Allow both host and client peers to attach their active editor controller to
  the collaboration coordinator and send local realtime previews and durable
  editor commands over the existing WebRTC lanes.
- Apply valid remote durable commands into the active local or session-local
  editor for both roles while preventing echo loops and duplicate command
  application.
- Keep client remote session persistence explicit: joined edits remain
  session-local until the user chooses Save copy or Import.
- Add conflict handling for concurrent durable edits by introducing a
  host-authoritative ordering/resync path for the first editable milestone.

## Impact
- Affected specs: `realtime-collaboration-client`
- Affected code:
  - `lib/workbench/collaboration/collaboration_session_coordinator.dart`
  - `lib/workbench/collaboration/remote_collaboration_session_controller.dart`
  - `lib/workbench/collaboration/widgets/remote_collaboration_workspace_page.dart`
  - `lib/workbench/workspace/widgets/blank_note_workspace_screen.dart`
  - `test/workbench/collaboration/*`
