## 1. Editor Shell Structure
- [x] 1.1 Introduce a dedicated document-first editor shell for library-opened
      notes instead of using the default panes-backed workbench composition.
- [x] 1.2 Replace the note workspace `AppBar` presentation with an
      editor-owned dark top chrome that preserves the existing back action key.
- [x] 1.3 Render a centered paper page on a dark workbench background with
      stable responsive constraints and no decorative card frame.
- [x] 1.4 Move page/status metadata into small floating affordances that do not
      dominate the writing surface.

## 2. Floating Toolbar
- [x] 2.1 Move pen, highlighter, eraser, selection, undo, and redo into a
      compact floating toolbar above the page.
- [x] 2.2 Convert verbose tool controls into icon-led controls with tooltips,
      semantic labels, keyboard focus reachability, and practical hit targets.
- [x] 2.3 Keep contextual brush, eraser, and selection controls available
      through compact inline toolbar sections or popovers without changing
      editor command events.

## 3. Secondary Panels
- [x] 3.1 Hide inspector, extension, and runtime panels by default on the note
      workspace.
- [x] 3.2 Provide icon actions that reveal secondary panels through an overlay,
      drawer, sheet, or collapsible region while preserving contribution
      descriptor and extension command routing behavior.
- [x] 3.3 Keep screenshot selection overlays anchored to the visible editor
      surface after the layout change.
- [x] 3.4 Preserve on-demand bottom-panel access for eligible runtime or
      contribution panels without allocating an always-visible bottom region.

## 4. Responsive Behavior
- [x] 4.1 Ensure wide viewports match the document-first floating-toolbar
      composition.
- [x] 4.2 Ensure compact viewports keep primary handwriting controls reachable
      without overlapping the page or hiding the back action.
- [x] 4.3 Preserve library note open, save acknowledgement, reopen, template,
      and cover flows.

## 5. Tests and Validation
- [x] 5.1 Add or update widget tests for the floating note toolbar visual
      contract, compact behavior, and accessible icon-led controls.
- [x] 5.2 Update tests that previously assumed wide side-pane controls or
      always-visible status pills.
- [x] 5.3 Run `dart format` on changed Dart and test files.
- [x] 5.4 Run `flutter analyze`.
- [x] 5.5 Run focused library/workspace tests covering note open, tool
      selection, undo/redo, snapshot save, and reopen behavior.
- [x] 5.6 Add focused panel tests that open and close inspector, runtime, and
      extension panel affordances, then verify the document-first layout returns
      without losing editor state.
- [x] 5.7 Verify extension panel command routing still dispatches through the
      existing contribution and `WorkspaceBloc` command contracts.
- [x] 5.8 Verify the document-first note shell remains separate from the
      panes-backed layout adapter and does not introduce direct `panes` imports
      outside the approved layout boundary.
- [x] 5.9 Capture wide and compact note workspace screenshots and inspect
      toolbar placement, page framing, text clipping, overlap, and secondary
      panel visibility.
- [x] 5.10 Add targeted safeguards for concrete panes host imports and
      intermediate-width top chrome overlap.
