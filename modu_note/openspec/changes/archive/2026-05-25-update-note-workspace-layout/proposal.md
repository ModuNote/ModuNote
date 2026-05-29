# Change: Update the note workspace layout

## Why
The library shell now has the intended dark, polished visual direction, but the
opened note workspace still reads like a developer test harness. Its default
`AppBar`, side controls pane, inspector/runtime panels, labeled status pills,
and rounded canvas container make the editor feel like a tool demo rather than
a production note-taking surface.

The provided `note.PNG` reference points to a document-first workspace: dark
surrounding chrome, a centered paper page, compact floating toolbars, icon-led
actions, and secondary panels hidden until needed.

## What Changes
- Replace the note editor route chrome with a document-first dark workbench
  layout.
- Treat the library-opened note editor as a dedicated document-first editor
  shell rather than as the default panes-backed workbench layout.
- Remove the default Flutter `AppBar` treatment from the note workspace and
  render compact top chrome directly inside the editor shell.
- Move pen, highlighter, eraser, selection, undo, redo, and contextual brush
  controls into a floating toolbar above the page instead of a wide side pane.
- Center the active note page as a stable white paper surface on a dark canvas
  background, with page/status affordances placed as small floating overlays.
- Hide inspector, extension, and runtime panels by default behind icon actions
  or collapsible overlays so the primary note page remains the first visual
  priority.
- Preserve existing `WorkspaceBloc`, `InkEditorController`, library note
  snapshot save/restore, screenshot selection, extension command routing, and
  contribution descriptor contracts.
- Update widget tests and visual verification to cover the new note workspace
  layout, toolbar reachability, editor handoff, and compact behavior.

## Impact
- Affected specs:
  - `pen-tool-workbench`
  - `workbench-layout-adapter`
- Affected code:
  - `lib/workbench/workspace/widgets/blank_note_workspace_screen.dart`
  - `lib/workbench/library/widgets/library_note_editor_page.dart`
  - `lib/workbench/layout/*` only if tests or boundaries need updates to keep
    the panes adapter separate from the document-first editor shell
  - `test/workbench/library/note_library_shell_screen_test.dart`
  - focused workspace/layout widget tests under `test/workbench/`
- Non-breaking behavior:
  - Existing ink commands, tool selection, undo/redo, eraser modes, selection
    editing, snapshot save, and note reopening behavior remain unchanged.
