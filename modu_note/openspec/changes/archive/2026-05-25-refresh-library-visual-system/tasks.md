## 1. Design Tokens
- [x] 1.1 Define a typed, documented library visual token surface for colors,
      radii, spacing, borders, and shadows.
- [x] 1.2 Update `ModuNoteApp` and the library-scoped theme to use restrained
      dark workbench chrome, white content surfaces, and one warm accent.

## 2. Shell Layout
- [x] 2.1 Replace the current gradient/frosted background with a focused
      workbench layout.
- [x] 2.2 Redesign the wide sidebar into a quiet navigation panel with compact
      active states, scan-friendly recent items, and preserved navigation keys.
- [x] 2.3 Keep the compact-width drawer behavior and ensure content reflows
      without overlap.

## 3. Library Surfaces
- [x] 3.1 Redesign the home header, breadcrumbs, sort/view controls, and search
      affordances using the shared visual system.
- [x] 3.2 Redesign folder, note, list, quick-access, and empty-state components
      for lower visual noise and consistent metadata hierarchy.
- [x] 3.3 Redesign search, trash, favorites, quick access, settings, and create
      bottom-sheet surfaces without changing their BLoC events.

## 4. Tests and Validation
- [x] 4.1 Add or update widget tests for the new visual contract and responsive
      behavior, tooltips or semantic labels on icon-forward controls, and
      keyboard-reachable primary actions.
- [x] 4.2 Verify existing create, search, favorite, trash, settings, and editor
      handoff tests still pass.
- [x] 4.3 Run `dart format` on changed Dart files.
- [x] 4.4 Run `flutter test test/workbench/library/note_library_shell_screen_test.dart`.
- [x] 4.5 Capture wide and compact library-shell screenshots and inspect them
      for reference alignment, clipping, overlap, and action visibility.
