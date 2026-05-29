## 1. Specification And Model Updates
- [x] 1.1 Add the `pen-tool-workbench` capability and align the editor event
      contract with retained brush state and dual eraser modes.
- [x] 1.2 Define the session-state model for per-tool brush retention and the
      document mutation shape for `segment` versus `stroke` erase results,
      including a defaultable hit-profile contract for segment erase.

## 2. Controller And Domain Implementation
- [x] 2.1 Extend `InkEditorController` so pen and highlighter restore their
      last effective brush snapshot when the user switches tools.
- [x] 2.2 Add explicit eraser mode selection and deterministic segment-erase
      mutation handling that remains undoable and replay-safe, with a
      parameterized hit-testing profile path for future eraser thickness
      settings.
- [x] 2.3 Ensure selection delete routes through the same durable mutation
      paths as other destructive editing commands.

## 3. Workspace Shell
- [x] 3.1 Replace the pen-only toolbar with an essential pen workbench surface
      for pen, highlighter, eraser, selection, undo, and redo.
- [x] 3.2 Add UI affordances for brush settings, presets, and eraser mode
      changes without moving mutation logic out of the controller.
- [x] 3.3 Surface selection actions for committed move and delete flows while
      keeping preview-only interaction outside durable mutation state.

## 4. Validation
- [x] 4.1 Add or update controller tests for retained brush restoration,
      segment erase, stroke erase, and selection delete behavior.
- [x] 4.2 Add or update widget tests for the pen workbench tool surfaces and
      essential tool switching flows.
- [ ] 4.3 Run `flutter test` and manual stylus or mouse verification for the
      new workbench interactions.
