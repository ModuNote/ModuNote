# Change: Add a library-first note shell

## Why
The current ModuNote app opens directly into the blank-note editor workspace.
That is useful for validating the ink engine, but it does not yet present the
product as an organized note app with folders, recent items, or a clear
document-entry surface.

The user requested a Goodnotes-like home flow: a left sidebar with recent items
and menus, a main area that lays out folders, a floating create action for
folders and notes, and a dedicated editor surface when a note is opened. This
matches common note-app patterns seen in current products:

- Goodnotes emphasizes a library surface with folder organization and a clear
  create affordance.
- Apple Notes uses a sidebar-first organization model with folders, recents,
  and gallery/list presentation controls.
- Notion uses a strong sidebar plus gallery-style cards to make content easier
  to scan visually.
- OneNote keeps a clear notebook/section/page hierarchy rather than dropping
  the user directly into an isolated editor.
- Bear emphasizes pinned access, sidebar organization, and quick-open search.
- Evernote emphasizes search-first navigation, shortcuts, and customizable
  sidebar sections.
- Obsidian emphasizes file-tree navigation, bookmark groups, and fast note
  switching.
- UpNote emphasizes nested notebooks, sorting controls, and a clean sidebar.
- Craft emphasizes visual gallery cards, spaces, and quick-open navigation.

ModuNote needs a library-first shell so the existing handwriting editor can sit
inside a product-shaped app rather than remaining a standalone canvas demo.

## What Changes
### Phase 1 Scope
- Add a new `note-library-shell` capability for the app's library-first home
  surface.
- Introduce a modern left sidebar that combines primary library navigation,
  recent-note access, and inline search or quick-open entry.
- Add quick-access shell affordances such as pinned or shortcut sections and
  clear current-section focus without requiring dedicated secondary views.
- Make notebooks and folders the primary content on the home surface through a
  responsive main-pane grid with concise summary metadata.
- Add a richer main-pane header with current location context plus sort or
  view controls for the current library container.
- Add a lower-right floating create affordance for:
  - folders
  - blank notes
- Open newly created or selected notes into the existing blank-note editor
  surface instead of keeping the user in the library pane.
- Add a clear return path from the editor back to the library shell.
- Define the first milestone navigation mechanism explicitly around Flutter's
  built-in `Navigator` and `PageRoute` surfaces so library-to-editor
  transitions stay simple and testable without introducing a new router
  dependency.
- Keep the library shell visually modern and premium through focused styling
  on the sidebar, cards, and overlays, with responsive behavior for wide and
  compact widths.
- Keep folders as the dominant home-screen content while using recents,
  pinned items, and quick-open patterns as secondary access layers.
- Keep the first milestone lightweight by treating the library shell as a
  local-first app surface; sync, collaboration, and advanced document types
  remain future work.
- Preserve note edits across library-editor-library transitions by storing a
  runtime-local restore snapshot per note identity while allowing inactive
  editor sessions to be disposed after handoff.
- Define stable runtime identities for folders and notes so recents,
  shortcuts, reopen flows, and restore payloads all point at the same entities
  within one app run.
- Modify `application-bloc-orchestration` so the app root boots into the
  library shell and triggers editor-session creation when a note is created or
  selected, rather than mounting a blank-note workspace immediately at launch.

### Deferred Beyond Phase 1
- Quick Access carousel for recently edited notebooks.
- Template or cover chooser during note creation.
- Dedicated Favorites or Starred view.
- Dedicated Trash or Recently Deleted view.
- Dedicated global search results layout beyond inline quick-open.
- Dedicated Settings page or modal for stylus, theme, and template
  preferences.

## Impact
- Affected specs:
  - `note-library-shell` (new)
  - `application-bloc-orchestration`
- Affected code:
  - `lib/app/app.dart`
  - new `lib/workbench/library/` module(s)
  - `lib/workbench/workspace/` session boot and editor handoff surfaces
  - app and widget tests that currently assume direct blank-note startup
- Assumptions:
  - the first version is optimized for desktop and landscape-tablet layouts,
    with compact-width fallback behavior instead of a separate mobile-first
    redesign
  - the first version may keep library metadata and editor restore state local
    to the app runtime rather than introducing durable disk persistence in the
    same change
  - the first version keeps navigation on Flutter's built-in route stack unless
    a later change demonstrates a concrete need for a higher-level router
