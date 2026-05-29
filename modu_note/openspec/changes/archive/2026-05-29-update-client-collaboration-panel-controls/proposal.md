# Change: Move client collaboration controls into the collaboration panel

## Why
The joined client workspace currently keeps room status, connection metadata, and
Save copy/Import actions in a persistent header above the editable note shell.
After client editing was enabled, that header consumes vertical space that should
belong to the document canvas and normal note controls.

## What Changes
- Remove the always-visible client remote-session header from the editable
  remote collaboration workspace.
- After a valid remote snapshot renders the editable note shell, show client
  room, peer, connection status, Save copy, and Import controls only inside the
  existing Collaboration panel when the user opens it.
- Make the Collaboration panel role-aware so host sessions keep host controls
  while joined client sessions show client session controls.
- Preserve the existing explicit persistence behavior: Save copy and Import are
  not available until a valid remote snapshot exists, and become disabled while
  a persistence request is in flight.
- Keep waiting, closed, and error document states visible in the workspace body
  without requiring the persistent header or a separate pre-snapshot
  Collaboration panel entry point.

## Impact
- Affected specs: `realtime-collaboration-client`
- Affected code:
  - `lib/workbench/collaboration/widgets/remote_collaboration_workspace_page.dart`
  - `lib/workbench/collaboration/widgets/collaboration_panel.dart`
  - `lib/workbench/workspace/widgets/blank_note_workspace_screen.dart`
  - `test/workbench/collaboration/remote_collaboration_workspace_page_test.dart`
  - `test/features/ink/presentation/blank_note_workspace_screen_test.dart`
