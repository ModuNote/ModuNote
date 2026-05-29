# Change: Add Essential Pen Workbench

## Why
The current editor core already defines highlighter, eraser, selection,
presets, page commands, and PDF lifecycle seams, but the actual workspace still
behaves like a pen-only MVP. The research from week 2 shows that representative
note apps treat highlighter, dual eraser modes, selection, and retained brush
settings as baseline handwriting expectations rather than premium features.

The next approved scope should therefore close the gap between the current core
architecture and the minimum tool workbench users expect from a handwriting app
without trying to absorb every advanced pen feature in one milestone.

## What Changes
- Add a new `pen-tool-workbench` capability that defines the user-facing tool
  surfaces for pen, highlighter, eraser, selection, undo, redo, and per-tool
  brush settings.
- Require retained brush settings and preset application for stroke-capable
  tools so switching between pen and highlighter restores the last effective
  brush snapshot for each tool.
- Require explicit `segment` and `stroke` eraser modes so the editor can
  support both partial erasing and whole-stroke removal through the shared
  command pipeline.
- Require the selection workbench to support committed stroke selection, move,
  and delete actions without promoting preview-only manipulation into durable
  mutations.
- Modify `editor-interaction-pipeline` so session-scoped tool changes can carry
  retained brush state and eraser mode metadata, and durable erase mutations
  can describe partial replacement geometry deterministically.
- Keep straight-line tools, shape tools, rulers, laser pointers, and advanced
  stylus-only features out of scope for this change so the milestone remains
  implementable.

## Impact
- Affected specs:
  - `pen-tool-workbench`
  - `editor-interaction-pipeline`
- Related existing specs:
  - `ink-core`
- Affected code:
  - `lib/features/ink/core/ink_editor_controller.dart`
  - `lib/features/ink/core/model/ink_tool.dart`
  - `lib/features/ink/core/model/ink_brush_style.dart`
  - `lib/features/ink/presentation/blank_note_workspace_screen.dart`
  - future `lib/features/toolbar/` or equivalent pen workbench widgets
  - `test/features/ink/core/ink_editor_controller_test.dart`
  - `test/features/ink/presentation/blank_note_workspace_screen_test.dart`
