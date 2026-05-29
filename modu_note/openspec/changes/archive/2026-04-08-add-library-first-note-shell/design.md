## Context
ModuNote currently launches directly into `BlankNoteWorkspaceScreen`. That
keeps the product focused on handwriting validation, but it skips the
organizational shell users expect from a note app. The requested product shape
is library-first: sidebar on the left, folders in the main area, a floating
create action, and a dedicated editor screen when a note is opened.

This change is cross-cutting because it affects the app root, the workbench
shell, and how the existing workspace session is entered. It also needs to stay
aligned with the current layered architecture, where the editor hot path
remains inside `editor_core/` and low-frequency shell state lives in
`workbench/`.

## Reference Patterns
- Goodnotes: library-oriented entry with a strong create affordance and folder
  organization.
  Source: https://support.goodnotes.com/hc/en-us/articles/360000629636-Moving-documents-and-or-folders-to-another-folder-in-GoodNotes-5
- Apple Notes: sidebar-first folder organization, pinned/recent note behavior,
  and gallery/list viewing.
  Source: https://support.apple.com/en-lb/guide/ipad/ipadc44c8c4a/ipados
- Notion: visually scannable gallery cards paired with persistent sidebar
  navigation.
  Source: https://www.notion.com/en-gb/help/guides/gallery-view-databases
- OneNote: explicit notebook/section/page hierarchy instead of direct editor
  boot.
  Source: https://support.microsoft.com/en-us/office/use-a-screen-reader-to-explore-and-navigate-onenote-4097a3f7-067d-4a81-a0c1-1afa4a15dffb
- Bear: a focused sidebar with built-in note groupings, pinned items, nested
  organization, and quick-open search.
  Sources:
  - https://bear.app/faq/about-the-sidebar-in-bear/
  - https://bear.app/faq/pin-notes-and-tags/
  - https://bear.app/faq/how-to-search-notes-in-bear/
- Evernote: search-first navigation, shortcuts, customizable sidebar sections,
  and multiple note-list view modes.
  Sources:
  - https://help.evernote.com/hc/en-us/articles/221189627-Sidebar-and-Navbar-Overview
  - https://help.evernote.com/hc/en-us/articles/209004637-Create-shortcuts
  - https://help.evernote.com/hc/en-us/articles/209005647-Find-what-you-need
  - https://help.evernote.com/hc/en-us/articles/360050105293-Filter-your-notes-list
- Obsidian: file-explorer hierarchy, bookmark groups, quick switcher, and
  collapsible sidebars.
  Sources:
  - https://help.obsidian.md/Plugins/File%20explorer
  - https://help.obsidian.md/Plugins/Bookmarks
  - https://help.obsidian.md/plugins/quick-switcher
  - https://help.obsidian.md/sidebar
- UpNote: nested notebooks, saved search or filter patterns, per-view sorting,
  and spaces for cleaner high-level grouping.
  Sources:
  - https://help.getupnote.com/get-organized/organize-with-notebooks/create-a-notebook
  - https://help.getupnote.com/organize-and-manage-notes/organize-with-notebooks/nested-notebooks
  - https://help.getupnote.com/new-to-upnote/sort-notes
  - https://help.getupnote.com/new-to-upnote/search-for-notes
  - https://help.getupnote.com/organize-and-manage-notes/organize-with-spaces
- Craft: space-level grouping, visual gallery-card collections, quick-open
  search, and a customizable sidebar.
  Sources:
  - https://support.craft.do/hc/en-us/articles/12470232238236-Creating-and-Customizing-Spaces
  - https://support.craft.do/fr/organize-and-find/collections
  - https://support.craft.do/en/organize-and-find/search
  - https://support.craft.do/en/introduction/navigation/tabs

## Proposed Screen Composition

### Home shell on wide screens
- Left sidebar (Acrylic/Frosted Glass treatment):
  - product identity and optional workspace/account switcher area
  - global search (omnibox) for quick-open and metadata search
  - primary sections centered on the Phase 1 library flow
  - shortcut or pinned group for high-priority views
  - folders tree for deeper hierarchy navigation
- Main library pane (Subtle gradient or soft neutral background):
  - top header with breadcrumb navigation (e.g., Home > University > Math)
  - secondary controls cluster: View Mode toggle (Grid/List) and Sort Order dropdown (Date/Name)
  - dominant folder grid with clean cards
  - continuous scrollable area that distinctly separates Folders and Note items
- Floating action (or prominent Header action):
  - lower-right anchored prominent create button with an animated dropdown/modal
  - support for Quick Note (instant blank) and new Folder creation in Phase 1

### Folder and note card behavior
- Folder cards should emphasize:
  - title and item count badge
  - distinct folder iconography or grouped stacks (binder look)
  - last updated signal
- Note/Notebook preview cards should emphasize:
  - large, highly visual cover thumbnails showing either a custom cover design or the first page's ink preview
  - subtle drop shadows communicating elevation
  - title and simple quick actions where they materially improve scanning or reopening
  - last edited time
  - pinned or recent status when relevant

### Deferred Beyond Phase 1
- Quick Access carousel for recently edited notebooks.
- Settings Page / Modal:
  - Manage stylus/pencil behavior (e.g., palm rejection, double-tap shortcuts).
  - App theme configuration (Light/Dark/System).
  - Default note template and cover selection.
- Trash / Recently Deleted View:
  - Reuses the main folder grid layout but clearly marked as Trash (e.g., header banner).
  - Items display days remaining before permanent deletion.
  - Multi-select actions restricted to "Restore" and "Delete Permanently".
- Global Search Results Overlay/Page:
  - Expands from the omnibox to show comprehensive results.
  - Filters for Title, Date, and (future scope) OCR handwriting.
- Favorites / Starred View:
  - Aggregates all globally starred notebooks and folders into a single grid view for quick access.

### Editor entry and return flow
- Selecting a note should trigger a smooth built-in route transition from the
  library into the editor. Hero-style motion is an optional enhancement rather
  than a Phase 1 requirement.
- The editor surface should include:
  - back-to-library action
  - note title context and quick actions
  - enough shell chrome to keep the user oriented without crowding the canvas

### Runtime note identity and restore model
- Folder and note entities should carry stable library-layer identities across
  one app run.
- These identities should be independent from `editor_core` document, page, and
  stroke IDs so the library shell can reopen, favorite, pin, and sort notes
  without reshaping ink-core contracts.
- The first milestone should prefer UUID-like library IDs for:
  - `folderId`
  - `noteId`
- Quick-open flows should match those stable note IDs in addition to
  user-visible note metadata so identity-based reopen paths stay discoverable
  during the same app run
- The first milestone restore payload should be defined as an in-memory
  controller-owned note document snapshot plus the minimum low-frequency shell
  data needed to reopen the note in the same app run.
- The first milestone should not require a stable serialized persistence format
  for that restore payload; the persistence proposal can define that format
  later.
- When the user leaves the editor:
  - the active note's latest restore payload should be written back into
    runtime-local library state
  - the editor route should not pop back to the library until that write has
    been acknowledged through library-layer bloc state
  - the active `WorkspaceSessionHandle` may then be disposed if it is no longer
    the current editor session
- When the user reopens the same note later in the same app run:
  - the library shell should restore a new workspace session from that note's
    runtime-local snapshot instead of forcing the user to start from an empty
    document again

### Compact-width behavior
- Collapse the sidebar into a drawer, sheet, or rail pattern.
- Keep the create button visible.
- Prioritize search, current folder context, folder grid, and recent note
  reopening.
- Avoid permanently occupying the screen with both sidebar and editor chrome at
  the same time.

## Goals
- Boot into a library-first home shell before opening the editor.
- Provide a persistent wide-screen sidebar with recent-note and quick-access
  entry points.
- Make folders the main organizational object on the home screen.
- Allow users to create a folder or blank note from a floating action.
- Open selected notes into the existing editor without moving drawing hot-path
  state into a shell bloc.
- Keep the visual style modern, clean, and responsive.
- Add search, sorting, and concise metadata so the library is easier to scan at
  a glance.

## Non-Goals
- Implementing sync, collaboration, or multi-device persistence.
- Replacing `WorkspaceBloc` or the controller-owned editor architecture.
- Introducing advanced note types such as PDF-backed notes in the same change.
- Building a permanent split-view editor/library surface in the first version.
- Reproducing Goodnotes, Apple Notes, Notion, or OneNote one-to-one.

## Decisions

### Decision: Add a dedicated library shell in `workbench/`
The new home experience should live under `workbench/` rather than `app/`
because it is a user-facing shell surface, not just a bootstrap concern.

Proposed shape:

```text
lib/
  app/
    app.dart

  workbench/
    library/
      library_bloc.dart
      library_event.dart
      library_state.dart
      widgets/
        note_library_shell_screen.dart
        note_library_sidebar.dart
        note_library_grid.dart
        note_creation_fab.dart
    workspace/
      ...
```

This keeps the current top-level direction intact:
- `app/` boots providers and routing
- `workbench/` owns low-frequency shell state and UI
- `editor_core/` remains free of shell concerns

### Decision: Keep library orchestration separate from workspace orchestration
The existing `WorkspaceBloc` already owns editor session lifecycle. The new
library-first shell should add a separate low-frequency state owner for:
- current folder path
- folder and note metadata
- pinned or shortcut note projections
- recent-note ordering
- view mode and sort preferences
- current shell mode such as library or editor

Ephemeral widget state should stay local to the view layer rather than living
in `LibraryBloc`. That includes:
- search overlay visibility and transient query draft state
- floating create menu expansion or modal visibility
- one-off hero or route transition timing
- hover, focus, and press animation state

`WorkspaceBloc` should continue to own only the active editor session and
editor-facing shell commands. The library shell can trigger workspace startup
or replacement, but it should not absorb editor state.

### Decision: Use local-first runtime data for the first shell milestone
The first version should not block on full persistence. To keep scope aligned
with the semester constraint, the library shell may begin with runtime-local
folder and note metadata plus editor restore state that survives navigation
within the current app run.

That means:
- creating a note adds a real library entry immediately
- opening a note creates or restores a note-scoped editor session for the
  current runtime
- leaving the editor writes the current note snapshot back to runtime-local
  library state before the inactive editor session is disposed or replaced
- durable on-disk persistence can be added later through a separate change

This is consistent with the existing storage-agnostic `ink-core` direction.

### Decision: Use a dedicated editor surface rather than a permanent split view
The user explicitly asked for a flow where tapping a note opens the editor
screen. The first implementation should therefore use a dedicated editor
surface with a return action to the library instead of adding a more complex
two-pane live editing layout.

That keeps the navigation model simple across:
- desktop
- landscape tablet
- compact widths

### Decision: Use Flutter's built-in Navigator for the first milestone
The current app bootstrap is still simple `MaterialApp`-based startup without a
router package. The first version of the library-first shell should keep that
shape and use Flutter's built-in `Navigator` plus `PageRoute` or
`PageRouteBuilder` transitions for library-to-editor navigation.

This keeps the change narrowly scoped:
- no new routing dependency
- straightforward widget-test migration
- clear back-stack behavior between library and editor

Provider scoping for that route stack should stay explicit:
- `LibraryBloc` belongs at the app root because the library shell is the
  default Phase 1 surface
- `WorkspaceBloc` should be provided lazily at the editor route boundary so the
  editor host is only created when a note is opened
- tests may still inject controlled workspace sessions at that route-scoped
  provider seam

If later requirements add deep linking, multi-pane navigation graphs, or more
advanced route restoration, a separate change can evaluate a higher-level
router then.

### Decision: Optimize for wide screens first, with compact fallback
The requested layout is naturally strongest on wide screens. The first version
should define:
- persistent left sidebar on wide widths
- responsive folder grid in the main pane
- lower-right floating create affordance
- compact-width fallback where the sidebar collapses into a drawer, sheet, or
  rail variant

This lets the proposal stay aligned with the requested structure without
pretending the first iteration is a separate mobile-first redesign.

### Decision: Keep library IDs distinct from ink-core object IDs
The project already defines `InkIdGenerator` inside `editor_core/` for
document, page, and stroke identities. This change should not overload that
contract with folder-shell concerns.

Instead:
- the library layer should own stable runtime `folderId` and `noteId` values
- those IDs should be UUID-like and remain stable for the lifetime of the app
  run
- note identity should map to editor restore payloads and recent/favorite
  projections
- `editor_core` may continue using its existing document/page/stroke ID
  generation inside restored or newly created note content

### Decision: Adopt a modern, premium visual styling
To match user expectations set by leading apps like GoodNotes and Notability, the library shell should embrace modern UI trends while remaining clean:
- Frosted glass (blur) effects on the sidebar and floating overlays to create a sense of depth and hierarchy.
- Soft neutral backgrounds with subtle elevation (drop shadows) on document cards.
- Smooth scale-up and elevation micro-animations when hovering or long-pressing on notebook cards.
- Generous spacing and rounded surfaces (squircle aesthetics).
- Modern, highly legible sans-serif typography (e.g. Inter or system native like San Francisco) with clear weight distinctions to separate section headers from item titles.
- Restrained, curated accent colors on the primary create button and active navigation states.
- Support for seamless light and dark mode switching, ensuring deep OLED blacks and comfortable off-whites respectively.

## Risks / Trade-offs
- Introducing a second workbench bloc increases shell complexity.
  Mitigation: keep the library state intentionally small and avoid putting any
  editor-hot-path data into it.
- A runtime-local library can feel incomplete if users expect persistence.
  Mitigation: scope this as the first shell milestone and follow with a
  persistence proposal later.
- Disposing editor sessions on return to the library can drop unsaved state if
  the runtime snapshot handoff is incomplete.
  Mitigation: require note snapshot flush on editor exit before session
  teardown, and cover reopen behavior with tests.
- Routing between the library shell and editor surface can make existing tests
  brittle.
  Mitigation: update app boot and widget tests together with the root-shell
  change, and keep injection seams for deterministic sessions.

## Migration Plan
1. Add the new library shell capability and root app-shell entry.
2. Update app boot so the default route is the library instead of the editor.
3. Integrate note creation and note selection with explicit workspace-session
   startup or replacement.
4. Update tests that currently assume blank-note startup.
5. Keep current editor drawing regressions intact after note-open navigation.

## Open Questions
- Whether folder cards should support color or icon customization in the first
  implementation or use a fixed visual style.
- Whether recent notes should be capped to a small sidebar list or expose a
  dedicated library view in the first milestone.
- Whether quick-open should be a full search modal or a lighter inline search
  field in the first implementation.
- Whether the restore payload should include additional low-frequency shell
  projections beyond the controller-owned note document snapshot in Phase 1.
