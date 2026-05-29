## 1. Contribution Contracts

- [x] 1.1 Define typed contribution identities, kinds, and descriptors for
      panel, command, and toolbar contributions.
- [x] 1.2 Document public APIs with explicit return types and documentation
      comments.
- [x] 1.3 Keep contribution contracts free of JS, Python, runtime-adapter, and
      extension-package dependencies.

## 2. Registry and Lifecycle

- [x] 2.1 Implement a contribution registry that validates stable IDs and
      exposes an immutable ordered catalog.
- [x] 2.2 Add lifecycle handling for activation, deactivation, and duplicate
      disposal as safe no-ops.
- [x] 2.3 Add fault isolation so one failed contribution registration does not
      corrupt the rest of the catalog.

## 3. Workbench Integration

- [x] 3.1 Add a workbench-owned provider or bootstrap path for first-party
      Dart contributions.
- [x] 3.2 Register the existing undo and redo shell actions as first-party
      command contributions without changing visible toolbar behavior.
- [x] 3.3 Preserve `WorkspaceBloc` as the owner of low-frequency shell state and
      editor command routing.

## 4. Architecture Boundaries

- [x] 4.1 Update architecture guidance to describe `contributions/` as a
      workbench-facing contract layer.
- [x] 4.2 Extend architecture tests so `editor_core/` cannot import
      contribution, extension, workbench, app, or script-runtime modules.
- [x] 4.3 Verify contribution contracts do not introduce `flutter_bloc` into
      editor-core or hot-path input modules.

## 5. Validation

- [x] 5.1 Add unit tests for registry validation, ordering, lifecycle, and
      failure isolation.
- [x] 5.2 Add a focused widget or bloc test proving workbench consumption of a
      registered first-party contribution.
- [x] 5.3 Run `dart format` on changed Dart files.
- [x] 5.4 Run `flutter analyze`.
- [x] 5.5 Run targeted Flutter tests covering contribution behavior and
      architecture boundaries.
