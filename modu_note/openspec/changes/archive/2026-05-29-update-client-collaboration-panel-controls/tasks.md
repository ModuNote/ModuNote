## 1. Implementation
- [x] 1.1 Extend the collaboration panel API so a remote client workspace can
      provide client-only persistence actions and readiness state without
      coupling the panel to library persistence internals.
- [x] 1.2 Render role-aware Session tab content in `CollaborationPanel`: host
      controls for host/local-note sessions and client connection/persistence
      controls for joined client sessions.
- [x] 1.3 Remove the persistent `_RemoteSessionHeader` from
      `RemoteCollaborationWorkspacePage` so the editable workspace receives the
      recovered vertical space.
- [x] 1.4 Route Save copy and Import callbacks from the remote page into the
      Collaboration panel while preserving disabled states during in-flight
      persistence.
- [x] 1.5 Keep waiting, closed, and error remote document states readable in the
      workspace body after the header is removed, without adding a separate
      pre-snapshot Collaboration panel entry point.

## 2. Tests
- [x] 2.1 Update remote workspace widget tests to assert Save copy and Import
      are not always visible above the document.
- [x] 2.2 Add coverage that opening the Collaboration panel in a joined client
      workspace after a valid snapshot shows room, peer/status, Save copy, and
      Import controls.
- [x] 2.3 Update persistence tests to invoke Save copy and Import through the
      Collaboration panel and verify existing persistence semantics are
      unchanged.
- [x] 2.4 Add coverage that the pre-snapshot waiting state does not show an
      always-visible header or persistence actions.
- [x] 2.5 Run focused collaboration workspace tests and `flutter analyze`.
