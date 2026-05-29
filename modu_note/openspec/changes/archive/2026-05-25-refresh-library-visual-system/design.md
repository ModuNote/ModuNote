## Context
The provided visual references point in two complementary directions:

- `DESIGN.md` describes a precise Vercel-like system: near-white and near-black
  surfaces, hairline borders, restrained elevation, clear type hierarchy, and
  decoration only when it serves the brand.
- `main.PNG` and `note.PNG` show a GoodNotes-like product posture: a dark
  workbench, quiet navigation, document-first content, compact icon controls,
  and a single warm accent for primary actions.

The current Flutter implementation uses pale gradients, large frosted panels,
high-radius cards, and mixed Material defaults. The redesign should be a
coherent app-shell refresh, not a behavior rewrite.

## Goals
- Make the library shell feel like a polished note-taking workspace instead of
  a feature-demo dashboard.
- Introduce a small visual token layer for library UI colors, radii, spacing,
  text emphasis, borders, and shadows.
- Keep primary workflows unchanged: browse folders, search, quick access,
  favorites, trash, settings, create folder, create note, and open editor.
- Preserve responsive behavior, including the compact drawer.
- Test the redesign through stable widget-level assertions rather than fragile
  pixel snapshots.

## Non-Goals
- Do not change Collection storage, sync, identity, recovery, or note document
  models.
- Do not introduce external design-system or font dependencies for this pass.
- Do not redesign the editor canvas toolbar beyond theme compatibility needed
  for the library route.
- Do not replace `Navigator` or the existing BLoC architecture.

## Decisions
- Use an in-app token definition near the library widgets first, then extract it
  only if other app areas adopt the same tokens later.
- Prefer dark workbench chrome for the shell and sidebar, with white or
  near-white content surfaces for documents and cards.
- Use hairline borders and low-radius cards instead of frosted glass, large
  rounded panels, and heavy shadows.
- Use one warm accent for active navigation and create actions, while keeping
  folder/note metadata accents muted.
- Keep controls icon-forward where labels are redundant, but retain text labels
  where discoverability or tests rely on them.
- Add tests for theme colors, panel geometry, responsive behavior, and key flows
  instead of golden images because the project does not currently maintain
  golden baselines.

## Risks / Trade-offs
- Dark shell styling can reduce contrast if inherited Material defaults are not
  overridden consistently. Mitigation: explicitly set text, icon, chip, input,
  and button themes for the library scope.
- Reducing visible copy may hide context in search, trash, or settings states.
  Mitigation: keep concise headers and empty-state messages, but remove
  promotional or implementation-flavored phrasing.
- Existing widget tests may depend on text labels and keys. Mitigation:
  preserve current keys and critical labels unless the test is intentionally
  updated for the redesign.
- A token layer inside widget files can become duplicated later. Mitigation:
  keep it small and documented, with a clear path to extraction if reused.

## Verification
- Run `dart format` on changed Dart files.
- Run `flutter test test/workbench/library/note_library_shell_screen_test.dart`.
- Capture and inspect wide and compact library-shell screenshots after the
  redesign to verify reference alignment, text clipping, overlap, and visual
  hierarchy before final handoff.
- Add focused widget assertions for:
  - wide shell sidebar and dark workbench styling,
  - compact drawer behavior,
  - card/panel low-radius visual contract,
  - tooltips or semantic labels on icon-forward controls,
  - create/search/favorites flows remaining functional.
