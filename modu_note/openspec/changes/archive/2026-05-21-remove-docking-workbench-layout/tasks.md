## 0. Prerequisite
- [x] 0.1 Archive, abandon, or explicitly supersede
      `add-docking-workbench-layout` before applying this change so active
      OpenSpec changes do not simultaneously require and remove docking-backed
      behavior.

## 1. Dependency And File Removal
- [x] 1.1 Remove the `docking` package from `pubspec.yaml` and regenerate
      `pubspec.lock`.
- [x] 1.2 Delete the concrete docking adapter implementation file.
- [x] 1.3 Delete focused docking adapter tests and replace only the coverage
      still relevant to the fixed panes layout.
- [x] 1.4 Update architecture tests so `docking` imports are forbidden
      everywhere and `panes` remains the only approved concrete layout
      dependency.

## 2. Fixed Workbench Layout Restoration
- [x] 2.1 Update the wide workspace to render through
      `PanesWorkbenchLayoutHost`.
- [x] 2.2 Keep the left controls pane, primary editor region, right auxiliary
      panel, and optional bottom runtime panel in deterministic fixed slots.
- [x] 2.3 Remove docking open/selected/close state models that are no longer
      used by the fixed layout.
- [x] 2.4 Remove or rename internal dock-specific APIs such as
      `WorkbenchDockPanelState`, `WorkbenchDockPanelArea`,
      `dockablePanelDescriptorsForArea`, and
      `openDockPanelDescriptorsForArea`; fixed-pane helpers must not keep dock
      terminology or closeable dock-item semantics.
- [x] 2.5 Preserve compact viewport fallback behavior.

## 3. Extension Panel Behavior
- [x] 3.1 Keep selected extension HTML panels routed through
      `ExtensionPanelRenderer` and `HtmlExtensionWidgetHost`.
- [x] 3.2 Verify that installing extensions does not create repeated widget
      sessions from parent layout rebuilds.
- [x] 3.3 Verify that note controls remain clickable while extensions are
      installed and while extension panel launchers are visible.
- [x] 3.4 Preserve native-window HTML widget behavior; do not reintroduce
      embedded WebView surfaces into the workbench layout.
- [x] 3.5 Document and test that the fixed layout supports one selected
      auxiliary panel at a time, with multi-extension tab switching deferred to a
      later non-docking proposal.

## 4. Spec And Documentation Cleanup
- [x] 4.1 Update, archive, abandon, or supersede OpenSpec deltas that describe
      docking-backed behavior, including `add-docking-workbench-layout`.
- [x] 4.2 Ensure canonical specs describe fixed panes as the active layout and
      docking as deferred future work.
- [x] 4.3 Search project code, tests, and specs for stale `docking` references
      and remove or reword them.

## 5. Validation
- [x] 5.1 Run focused layout, workspace, extension widget, and architecture
      tests.
- [x] 5.2 Run `flutter analyze`.
- [x] 5.3 Run `flutter build macos --debug`.
- [x] 5.4 Run `openspec validate remove-docking-workbench-layout --strict`.
