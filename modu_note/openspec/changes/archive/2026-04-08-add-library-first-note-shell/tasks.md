## Phase 1 Implementation

## 1. Library state and orchestration
- [x] 1.1 Add a workbench-level library module with typed folder and note
      metadata, current-container selection, and recent-note projections.
- [x] 1.2 Introduce explicit bloc-driven orchestration for library boot,
      folder navigation, recent-note updates, and create-action dispatch.
- [x] 1.3 Keep library metadata and note-entry orchestration separate from the
      editor hot path so pointer sampling and canvas rendering remain owned by
      `InkEditorController`.
- [x] 1.4 Define stable runtime IDs for folders and notes, preferring UUID-like
      library identifiers without replacing the existing `editor_core`
      document, page, and stroke ID contracts in the same change.
- [x] 1.5 Persist note restore state in runtime-local library data so a note
      can be reopened after leaving the editor while inactive editor sessions
      can still be disposed.
- [x] 1.6 Define root-scoped `LibraryBloc` provisioning and route-scoped
      `WorkspaceBloc` provisioning so the editor host is created only when a
      note route is opened.

## 2. App shell and presentation
- [x] 2.1 Update the app root to boot into a library-first shell instead of
      mounting the blank-note workspace directly, and switch the root provider
      tree to `MultiBlocProvider` where needed.
- [x] 2.2 Build a wide-layout sidebar with product identity, top-level menu
      actions, search access, shortcut or pinned entries, and a recent-note
      section.
- [x] 2.3 Build a main library pane with folder cards, current-container
      context, breadcrumb navigation, sort or view controls, summary metadata,
      and empty states that still guide the user toward creation.
- [x] 2.4 Add a lower-right floating create affordance that supports at least
      new-folder and blank-note flows.
- [x] 2.5 Add compact-width fallback behavior so the sidebar can collapse while
      keeping primary navigation and creation actions reachable.
- [x] 2.6 Implement the core premium shell styling for Phase 1, including
      glass or blur treatment where appropriate, elevated cards, and
      theme-aware light or dark presentation.
- [x] 2.7 Add a quick-open or search entry point so users can reach notes
      without always drilling through folders manually, including lookup by
      stable note identity.

## 3. Editor handoff
- [x] 3.1 Open a newly created blank note directly into the existing editor
      workspace.
- [x] 3.2 Open notes from the folder grid or recent list into a dedicated
      editor surface with a clear return path to the library shell.
- [x] 3.3 Update workspace-session boot and replacement flows so note selection
      drives editor session creation through explicit bloc events rather than
      widget-local initialization.
- [x] 3.4 Implement the first milestone library-to-editor transition using
      Flutter's built-in `Navigator` or `PageRoute` surfaces, with optional
      hero-style animation but no new third-party router dependency.
- [x] 3.5 Define how leaving the editor flushes the current note snapshot back
      into runtime-local library state, waits for the save acknowledgement, and
      only then returns to the library before the inactive workspace session is
      disposed or replaced.

## 4. Behavioral protection
- [x] 4.1 Add unit tests for library-state boot, folder navigation, create
      actions, and recent-note ordering.
- [x] 4.2 Add widget tests for the sidebar layout, folder grid, floating create
      menu, note-open flow, and compact-width fallback.
- [x] 4.3 Update app boot tests so they assert library-first startup rather
      than direct blank-note workspace startup.
- [x] 4.4 Keep regression coverage confirming that stylus drawing still flows
      through the controller-owned hot path after opening a note from the
      library shell.
- [x] 4.5 Add coverage that back navigation from the editor restores the
      library shell while preserving the note's runtime-local identity and
      reopenable state.

## 5. Validation
- [x] 5.1 Run `openspec validate add-library-first-note-shell --strict`.
- [x] 5.2 Run `flutter analyze`.
- [x] 5.3 Run targeted `flutter test` suites covering library shell behavior,
      app boot, workspace integration, and existing editor regressions.

## Deferred Beyond Phase 1
- Quick Access carousel for recently edited notebooks.
- Template or cover chooser during note creation.
- Dedicated Favorites or Starred view.
- Dedicated Trash or Recently Deleted view.
- Dedicated global search results layout.
- Dedicated Settings page or modal.
