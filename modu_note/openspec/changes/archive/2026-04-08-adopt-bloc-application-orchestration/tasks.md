## 1. Root structure and dependency setup
- [x] 1.1 Add `bloc` and `flutter_bloc` dependencies.
- [x] 1.2 Move existing editor-engine files from `lib/features/editor/...` to
      `lib/editor_core/...`, renaming the controller-bound canvas folder from
      `presentation/` to `rendering/`.
- [x] 1.3 Scaffold `lib/workbench/workspace/` with direct
      `workspace_bloc.dart`, `workspace_event.dart`, `workspace_state.dart`,
      `workspace_session_handle.dart`, `workspace_session_factory.dart`, and
      `widgets/`.
- [x] 1.4 Move the root app bootstrap to `lib/app/app.dart` and update the app
      entry-point imports accordingly.
- [x] 1.5 Define the minimum `WorkspaceSessionHandle` surface and implement the
      synchronous `WorkspaceSessionFactory` contract.
- [x] 1.6 Implement `WorkspaceBloc` so it processes explicit workspace events
      and creates, exposes, replaces, and disposes the active
      `WorkspaceSessionHandle` through immutable workspace state.
- [x] 1.7 Define and implement owned-versus-borrowed workspace
      session-handle semantics so bloc-created handles are disposed by the
      bloc and externally supplied handles remain caller-owned.
- [x] 1.8 Route startup, replacement, and shutdown through explicit
      `WorkspaceEvent` variants instead of widget-local lifecycle helpers or
      ad-hoc public bloc methods.
- [x] 1.9 Add explicit `WorkspaceEvent` variants for coarse-grained shell
      actions such as tool selection, eraser mode changes, undo, and redo.
- [x] 1.10 Define the minimum `WorkspaceState` field set and keep it as the
      single source of truth for
      low-frequency shell UI by updating controller-owned values first and
      emitting the matching shell snapshot only after success.
- [x] 1.11 Hydrate the initial and replacement `WorkspaceState` shell snapshot
      from controller truth before emitting `ready`.
- [x] 1.12 Document the top-level import-direction rules and avoid creating
      empty `workbench/toolbar/`, `workbench/document/`, or
      `workbench/settings/` folders in this change.

## 2. Presentation integration
- [x] 2.1 Migrate direct `controller:` and `eventRuntime:` workspace-screen
      overrides to `WorkspaceSessionHandle` or `WorkspaceSessionFactory`
      injection.
- [x] 2.2 Update `lib/app/app.dart` to bootstrap the blank-note
      workspace through `BlocProvider`, explicit workspace startup events, and
      constructor or `RepositoryProvider` injection for session-factory
      dependencies where needed.
- [x] 2.3 Move `BlankNoteWorkspaceScreen` to
      `lib/workbench/workspace/widgets/blank_note_workspace_screen.dart`
      without yet extracting toolbar-specific folders.
- [x] 2.4 Refactor workspace lifecycle consumption in
      `lib/workbench/workspace/widgets/blank_note_workspace_screen.dart`
      to read the active `WorkspaceSessionHandle` from bloc state.
- [x] 2.5 Refactor toolbar and workbench dispatch in
      `lib/workbench/workspace/widgets/blank_note_workspace_screen.dart`
      to consume shell snapshot state via `BlocBuilder`/`BlocListener`,
      dispatch coarse-grained shell actions as `WorkspaceEvent` values, and
      keep canvas pointer interactions bound to the active controller through
      the `WorkspaceSessionHandle`.
- [x] 2.6 Update architecture-facing project docs that currently describe the
      application layer as library-neutral so they reflect the adopted
      `flutter_bloc` boundary, the new `editor_core/` versus `workbench/`
      split, and the retained controller hot path.
- [x] 2.7 Add explicit module-level guidance in the new workspace bloc files
      and architecture docs warning that canvas pointer events, preview
      geometry, and render-path data must not be added to `WorkspaceBloc`.
- [x] 2.8 Add analyzer-time boundary lint configuration in
      `analysis_options.yaml` using a project-supported import restriction tool
      so `lib/editor_core/` cannot import `workbench/`, `app/`, or
      `flutter_bloc`.

## 3. Behavioral protection
- [x] 3.1 Add unit tests for `WorkspaceBloc` covering startup-event driven
      session-handle creation, explicit replacement and shutdown events,
      owned-object disposal, non-disposal of borrowed handles, and
      coarse-grained shell events.
- [x] 3.2 Add tests for owned-session cleanup when `WorkspaceBloc` itself is
      disposed.
- [x] 3.3 Update widget tests so app boot, session replacement, and toolbar or
      history behavior are verified through bloc-provided lifecycle and shell
      state.
- [x] 3.4 Keep or add regression tests that confirm stylus input still commits
      through the controller or input pipeline without per-sample bloc state
      emission requirements.
- [x] 3.5 Add regression tests that rejected controller mutations do not leave
      `WorkspaceState` showing a divergent selected tool, eraser mode, or
      history snapshot.
- [x] 3.6 Add bloc tests that startup and session replacement hydrate shell
      snapshot fields from the active controller instead of defaulting to stale
      workspace values.
- [x] 3.7 Add a dedicated architecture test such as
      `test/architecture/editor_core_dependency_boundary_test.dart` that scans
      `lib/editor_core/` and fails on forbidden package imports into
      `workbench/`, `app/`, or `flutter_bloc`, plus relative imports that cross
      out of `editor_core/`.

## 4. Validation
- [x] 4.1 Run `openspec validate adopt-bloc-application-orchestration --strict`.
- [x] 4.2 Run `flutter analyze`.
- [x] 4.3 Run targeted `flutter test` suites covering workspace presentation,
      workspace bloc ownership, controller integration, and the architecture
      boundary test.
