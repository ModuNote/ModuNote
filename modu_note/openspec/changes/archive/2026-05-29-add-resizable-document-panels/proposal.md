# Change: Add resizable document-first panels

## Why
The document-first note shell exposes inspector, runtime, collaboration, and
extension panels from compact buttons in the top-right chrome. Those panels use
a fixed overlay width, so users cannot make dense inspector or extension
content wider, nor can they reclaim space when a smaller panel is enough.

## What Changes
- Add a drag handle on the left edge of the document-first secondary panel.
- Let users resize the visible panel horizontally on wide viewports while
  keeping a bounded minimum and maximum width.
- Preserve the current compact behavior where the panel already fills nearly
  the available width and should not compete with the page surface through a
  fine resize interaction.
- Share the resized width across inspector, runtime, collaboration, and
  extension panels for the active editor session.
- Add focused widget tests covering drag-to-resize growth and minimum-width
  clamping.

## Impact
- Affected specs: `workbench-layout-adapter`
- Affected code:
  - `lib/workbench/workspace/widgets/blank_note_workspace_screen.dart`
  - `test/features/ink/presentation/blank_note_workspace_screen_test.dart`
