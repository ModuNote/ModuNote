## 1. Spec
- [x] 1.1 Add extension-host requirements for selecting extension widget panels
      from the inspector list.
- [x] 1.2 Add workbench layout requirements for one fixed auxiliary selection
      and returning to the inspector list.
- [x] 1.3 Add contribution-layer requirements that the selector consumes panel
      descriptors without embedding layout or widget session state.
- [x] 1.4 Run `openspec validate add-inspector-extension-panel-selector --strict`.

## 2. Inspector Extension List
- [x] 2.1 Remove enablement switches from `ExtensionManagerPanel`.
- [x] 2.2 Render enabled extension panel contributions as clickable list rows.
- [x] 2.3 Preserve empty and diagnostic states.
- [x] 2.4 Show disabled extensions as non-selectable status rows without
      creating widget sessions.

## 3. Fixed Auxiliary Panel Selection
- [x] 3.1 Add wide-layout state for the selected auxiliary panel id.
- [x] 3.2 Select an extension panel when its inspector list row is clicked.
- [x] 3.3 Render the selected extension panel through `ExtensionPanelRenderer`.
- [x] 3.4 Add a return action that restores the inspector list.
- [x] 3.5 Reset to the inspector when the selected extension panel disappears or
      is disabled.

## 4. Validation
- [x] 4.1 Add/update extension manager panel widget tests.
- [x] 4.2 Add/update workspace widget tests for selecting and returning from an
      extension panel.
- [x] 4.3 Run focused extension manager, workspace, layout, and architecture
      tests.
- [x] 4.4 Run `flutter analyze`.
- [x] 4.5 Run `openspec validate add-inspector-extension-panel-selector --strict`.
