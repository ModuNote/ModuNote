# Change: Refresh the library visual system

## Why
The current library shell reads like a development-oriented prototype: warm
gradients, frosted rounded panels, mixed button treatments, and verbose card
copy make the interface feel busy. The app needs a quieter production note
workspace that follows the provided design reference while preserving the
existing library, discovery, settings, creation, and editor handoff behavior.

## What Changes
- Replace the current beige/green frosted library styling with a restrained
  tokenized visual system based on near-black workbench surfaces, white document
  surfaces, hairline borders, subtle shadows, and a single gold accent.
- Rework the library shell layout so wide screens feel like a focused note app:
  persistent dark sidebar, centered main content header, scan-friendly folder
  and note entries, and compact icon-forward actions.
- Simplify repeated cards, chips, quick-access cards, empty states, search,
  settings, and create sheets so they share one coherent component vocabulary.
- Preserve existing BLoC events, runtime identities, navigation flows, and
  editor route handoff behavior.
- Add or update widget tests that verify the visual contract, responsive drawer
  behavior, and key creation/search/favorites flows after the redesign.

## Impact
- Affected specs: `note-library-shell`
- Affected code:
  - `lib/app/app.dart`
  - `lib/workbench/library/widgets/note_library_shell_screen.dart`
  - `lib/workbench/library/widgets/note_library_sidebar.dart`
  - `lib/workbench/library/widgets/note_library_main_pane.dart`
  - `lib/workbench/library/widgets/library_surface_components.dart`
  - `lib/workbench/library/widgets/library_shell_panel.dart`
  - `lib/workbench/library/widgets/note_creation_fab.dart`
  - `test/workbench/library/note_library_shell_screen_test.dart`
- Compatibility: no data model, repository, BLoC event, or editor-core contract
  changes are intended.
