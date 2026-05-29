## Context
`note.PNG` shows an editor workspace closer to GoodNotes than an IDE: the page
is the dominant object, chrome is dark and compact, and drawing controls are
available in a floating toolbar. The current workspace was built around an
engineering-oriented fixed pane layout: a Flutter `AppBar`, a wide controls
pane, optional auxiliary panels, optional bottom panel, and visible diagnostic
status pills.

That existing layout is useful for extension/runtime development, but it is too
visually heavy for the default note-writing route opened from the library.

## Goals
- Make the note page feel like the primary product surface.
- Match the reference layout direction: dark workbench, centered page,
  floating top toolbar, compact icon groups, and low visual noise.
- Keep all editor command behavior routed through the existing
  `WorkspaceBloc` and `InkEditorController`.
- Preserve library editor handoff, snapshot save acknowledgement, note reopen,
  template/cover restore, and screenshot selection behavior.
- Keep extension/inspector/runtime surfaces available without making them the
  default visual structure.
- Verify both wide and compact editor layouts through stable widget assertions
  and screenshot inspection.

## Non-Goals
- Do not rebuild the ink engine, pointer pipeline, stroke model, undo/redo
  model, or selection semantics.
- Do not introduce a new router, state-management layer, or drawing package.
- Do not add external design-system or icon dependencies.
- Do not implement full multi-page document navigation beyond small page/status
  affordances already representable from current document state.
- Do not remove extension/runtime/inspector capability; only change default
  placement and visibility.

## Decisions
- The library-opened note route should use a dedicated document-first editor
  shell rather than the current developer-oriented panes composition as the
  first screen.
- The document-first editor shell should not use `PanesWorkbenchLayoutHost` as
  its default layout mechanism. The panes adapter remains available for
  workbench/panel-oriented hosts and for explicitly revealed secondary panels
  only where it still fits the boundary.
- Wide screens should default to centered paper plus floating controls; side
  panes may appear only when explicitly requested through a compact icon action.
- Compact screens should keep the same document-first model, with toolbar
  groups wrapping or scrolling horizontally instead of reverting to verbose
  labeled controls.
- Toolbar buttons should be icon-led with tooltips and semantic labels. Labels
  may stay inside tests through stable keys and hidden/secondary status
  surfaces, but they should not dominate the visual layout.
- Existing contribution descriptors should remain source-of-truth for commands,
  but their panels should be hosted in overlays/drawers/sheets instead of
  always occupying visible layout columns.

## Risks / Trade-offs
- Hiding panels by default can make extension/runtime debugging less immediate.
  Mitigation: provide a clear icon action for opening those surfaces, preserve
  panel descriptors, and keep tests for panel availability.
- Moving controls from a side pane to a floating toolbar creates a second
  editor layout path. Mitigation: document the note route as a separate
  document-first shell, keep the concrete panes dependency boundary intact, and
  test that the note shell does not regress the existing pane adapter contract.
- Icon-led controls can become inaccessible if semantics are omitted.
  Mitigation: require tooltips or semantic labels, focus traversal, and minimum
  hit targets in the spec and tests.
- The active page surface can clip on smaller screens if fixed dimensions are
  too rigid. Mitigation: use responsive constraints and aspect ratio, then
  verify wide and compact screenshots for overlap/clipping.

## Verification
- Run `dart format` on changed Dart and test files.
- Run `flutter analyze`.
- Run focused workspace/library tests that cover:
  - opening a note from the library,
  - returning after snapshot save acknowledgement,
  - tool selection and undo/redo reachability,
  - template/cover status preservation,
  - compact toolbar behavior,
  - hidden panel affordance availability.
- Capture wide and compact note workspace screenshots and inspect them for:
  - centered page framing,
  - dark workbench background,
  - floating toolbar placement,
  - absence of default `AppBar`/developer side panel clutter,
  - no text clipping or overlapping controls.
