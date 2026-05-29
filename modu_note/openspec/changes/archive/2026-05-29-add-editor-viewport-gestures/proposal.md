# Change: Add editor viewport pan and zoom gestures

## Why
The note page is currently rendered as a fixed canvas surface, which makes
large pages difficult to inspect, position, and edit comfortably across
desktop, laptop, tablet, and stylus workflows. Users need viewport-level pan and
zoom that works with touchpads and touch gestures without corrupting page-local
ink coordinates or stealing stylus input from handwriting.

## What Changes
- Add a viewport interaction layer around the note canvas so users can pan and
  zoom the visible page independently from the persisted document geometry.
- Support platform-appropriate gestures:
  - Touch devices: one-finger pan and two-finger pinch zoom, while stylus input
    remains dedicated to ink, eraser, and selection tools.
  - Laptop trackpads: two-finger scroll pans the page, pinch zoom scales the
    page, and Ctrl/Cmd plus wheel or scroll zooms as a desktop fallback.
  - Mouse: wheel pans vertically, Shift plus wheel pans horizontally, and
    Ctrl/Cmd plus wheel zooms.
- Keep viewport changes session-local and out of the durable note document,
  undo/redo history, and default public document mutation stream.
- Preserve existing stylus and mouse drawing behavior by routing drawing input
  through the current canvas input adapter after converting visible positions
  back into page-local coordinates.

## Impact
- Affected specs: `editor-interaction-pipeline`
- Affected code:
  - `lib/editor_core/rendering/ink_canvas.dart`
  - `lib/editor_core/input/ink_canvas_input_adapter.dart`
  - `lib/workbench/workspace/widgets/blank_note_workspace_screen.dart`
  - `test/features/ink/presentation/blank_note_workspace_screen_test.dart`
  - Possible focused tests under `test/features/editor/input/`
