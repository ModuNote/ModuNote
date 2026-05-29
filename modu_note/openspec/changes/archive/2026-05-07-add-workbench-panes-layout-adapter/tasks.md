## 1. Dependency and Boundary Setup

- [x] 1.1 Add the `panes` Flutter dependency.
- [x] 1.2 Create a `lib/workbench/layout/` adapter boundary for workbench pane
      layout.
- [x] 1.3 Confine direct `panes` imports to concrete adapter files matching
      `lib/workbench/layout/panes_*.dart`.

## 2. Layout Adapter

- [x] 2.1 Define workbench-owned layout host APIs with explicit types and
      documentation comments.
- [x] 2.2 Implement a first-stage `panes` adapter for a fixed wide workspace
      layout.
- [x] 2.3 Provide a compact fallback that preserves the current editor-focused
      workspace behavior.
- [x] 2.4 Ensure `WorkspaceBloc` does not store `panes` controllers, pane state,
      or layout engine objects.

## 3. Contribution Integration

- [x] 3.1 Add one first-party `inspector` placeholder panel contribution.
- [x] 3.2 Render eligible panel contributions through the workbench layout host.
- [x] 3.3 Keep contribution descriptors free of `panes` types and concrete
      layout state.
- [x] 3.4 Preserve existing undo/redo command contribution behavior.

## 4. Architecture Guidance

- [x] 4.1 Update architecture guidance to describe `workbench/layout/` and the
      `panes` adapter boundary.
- [x] 4.2 Extend analyzer or architecture tests so direct `panes` imports are
      rejected outside `lib/workbench/layout/panes_*.dart` and focused panes
      adapter tests.
- [x] 4.3 Verify `editor_core/` and `contributions/` remain unaware of the
      layout engine.

## 5. Validation

- [x] 5.1 Add unit tests for layout descriptor-to-panel selection behavior.
- [x] 5.2 Add widget tests for the wide pane layout and compact fallback.
- [x] 5.3 Run `dart format` on changed Dart files.
- [x] 5.4 Run `flutter analyze`.
- [x] 5.5 Run targeted Flutter tests covering layout adapter, contribution
      integration, and architecture boundaries.
- [x] 5.6 Run `openspec validate add-workbench-panes-layout-adapter --strict`.
