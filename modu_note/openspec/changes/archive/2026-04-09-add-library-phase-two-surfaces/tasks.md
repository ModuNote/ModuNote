## 1. Sequencing and shared foundations
- [x] 1.1 Confirm `add-library-first-note-shell` is approved before
      implementation starts for this change.
- [x] 1.2 Reuse existing library note and folder identities, recent-note
      projections, and runtime restore payloads instead of creating parallel
      tracking structures.
- [x] 1.3 Keep new Phase 2 surfaces inside `workbench/library/` and app-shell
      presentation code, without moving their state into `editor_core/`.
- [x] 1.4 Define which Phase 2 state belongs in `LibraryBloc` and which remains
      widget-local for sheets, search focus, carousel paging, and modal state.
- [x] 1.5 Preserve the last requested library-note restore payload across
      workspace startup failure so retry reopens the same note instead of a
      blank workspace.
- [x] 1.6 Define a repository-friendly library projection seam so runtime-local
      discovery, favorites, and trash state can later move behind persistent
      storage without changing shell-facing contracts.
- [x] 1.7 Define shared presentation seams for mixed note-folder collections
      and reusable library empty states before Favorites, Search, and Trash
      diverge into separate ad hoc widget trees.

## 2. Discovery surfaces
- [x] 2.1 Add a Quick Access carousel for recently edited or pinned notes in
      the library shell.
- [x] 2.2 Add a dedicated Favorites or Starred view that aggregates notes and
      folders marked for quick access.
- [x] 2.3 Add a dedicated global search results surface that expands beyond the
      Phase 1 inline quick-open entry.
- [x] 2.4 Define ranking, grouping, and empty-state behavior for quick access,
      favorites, and search results so each surface has predictable ordering.
- [x] 2.5 Cap the first-release Quick Access carousel to 8 cards and route
      overflow toward deeper discovery surfaces instead of extending the
      carousel indefinitely.
- [x] 2.6 Add tests covering carousel ordering, favorites aggregation,
      search-result navigation into the editor, and empty-state behavior.

## 3. Recovery and preferences
- [x] 3.1 Add a Trash or Recently Deleted view with scoped restore and
      permanent-delete actions appropriate to runtime-local data.
- [x] 3.2 Add a Settings page or modal for theme selection, stylus preferences,
      and library-level defaults.
- [x] 3.3 Define runtime-local deletion states, restore behavior, and empty
      Trash behavior so recovery semantics stay honest without persistence.
- [x] 3.4 Add tests covering trash restore semantics, deletion edge cases,
      preference updates that affect library presentation, and unsupported
      actions when Trash is empty.
- [x] 3.5 Add clear user-facing trash disclosure copy so users understand that
      runtime-local recovery ends when the current app run ends.

## 4. Note creation options
- [x] 4.1 Extend note creation with a template chooser for the first note page.
- [x] 4.2 Add optional cover selection during note creation without blocking
      quick blank-note creation.
- [x] 4.3 Define the initial built-in template set, default selection rules,
      and cover metadata boundary for Phase 2 note creation.
- [x] 4.4 Add tests covering template selection, default creation fallback,
      cover metadata assignment, and reopening a customized note from the
      library shell.

## 5. Validation
- [x] 5.1 Run `openspec validate add-library-phase-two-surfaces --strict`.
- [x] 5.2 Run `flutter analyze`.
- [x] 5.3 Run targeted `flutter test` suites covering the new library Phase 2
      surfaces and editor navigation regressions.
- [x] 5.4 Add or run regression coverage proving that retry from a failed
      library-note startup reuses the original restore request.
