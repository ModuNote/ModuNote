# Change: Adopt `flutter_bloc` for application orchestration

## Why
The current ModuNote app still boots the blank-note workspace by letting
`BlankNoteWorkspaceScreen` create and own the default
`InkEditorController`/`InkEditorEventRuntime` pair inside the widget tree.
That keeps app/application orchestration outside the layered boundary described
in `architecture.md`, and it prevents the app from having a single, explicit
application-state host for workspace lifecycle and app boot.

The current folder plan also still leaves an ambiguous boundary between the
editor engine and the future app shell. Keeping `features/editor/application`
while adding a bloc host under another `application` folder would preserve the
same naming conflict that already makes the high-frequency input lane and the
future workspace bloc harder to distinguish.

The user requested that the app operate on a bloc-based foundation. The change
should satisfy that request without moving realtime stylus sampling or preview
rendering onto ordinary app-state rebuild flows.

## What Changes
- Adopt the `flutter_bloc` package for the app/application layer.
- Introduce a top-level split between `editor_core/`, `workbench/`, and `app/`
  so the standalone editor engine and the application shell are physically
  separated in the source tree.
- Move editor-engine files into `editor_core/`:
  - `editor_core/input/`
  - `editor_core/domain/`
  - `editor_core/session/`
  - `editor_core/rendering/`
  - `editor_core/infrastructure/`
- Introduce a workspace application host in `workbench/workspace/` using a
  `WorkspaceBloc` with explicit `WorkspaceEvent`, immutable `WorkspaceState`,
  and a typed `WorkspaceSessionHandle`.
- Place `WorkspaceBloc`, `WorkspaceEvent`, `WorkspaceState`, and
  `WorkspaceSessionHandle` directly under `workbench/workspace/` instead of a
  nested `bloc/` folder, and place workspace UI under
  `workbench/workspace/widgets/`.
- Rename the editor-side canvas surface folder to `rendering/` rather than
  `presentation/` so it is not confused with workbench UI presentation.
- Keep the root app bootstrap in `app/`, with `app/app.dart` remaining the top
  application entry point.
- Move default workspace session creation, replacement, and disposal ownership
  out of `BlankNoteWorkspaceScreen` and into the bloc.
- **BREAKING** Replace direct `BlankNoteWorkspaceScreen(controller: ...)` and
  `BlankNoteWorkspaceScreen(eventRuntime: ...)` override seams with
  `WorkspaceSessionHandle` or `WorkspaceSessionFactory` injection at the
  app/application boundary.
- Define explicit owned-versus-borrowed session semantics around
  `WorkspaceSessionHandle` so factory-created handles are disposed by the bloc
  while externally supplied handles remain caller-owned.
- Require startup, replacement, and shutdown to flow through explicit
  `WorkspaceEvent` variants instead of widget-local lifecycle methods or ad-hoc
  bloc helper methods.
- Route coarse-grained shell commands such as tool selection, eraser mode
  changes, undo, and redo through explicit `WorkspaceEvent` variants.
- Render workspace lifecycle and shell-level app state through standard bloc
  presentation consumers such as `BlocBuilder` and `BlocListener`.
- Keep bloc-emitted shell state as the single source of truth for low-frequency
  workspace UI so controller mutations succeed before corresponding bloc state
  is emitted, and so startup or replacement hydrates the initial shell snapshot
  from controller truth.
- Document the hybrid boundary explicitly so future maintainers do not route
  canvas pointer samples or render-path data through `WorkspaceBloc`.
- Document and preserve directional import rules:
  - `app/` may import `workbench/` and `editor_core/`
  - `workbench/` may import `editor_core/`
  - `editor_core/` must not import `workbench/` or `app/`
- Enforce the `editor_core/` boundary with both lint-time feedback and a
  dedicated architecture test so forbidden `workbench/`, `app/`, or
  `flutter_bloc` imports fail before merge.
- Keep `InkEditorController`, the input adapter, and realtime preview
  rendering free of `flutter_bloc` imports.
- Do not pre-create empty `workbench/toolbar/`, `workbench/document/`, or
  `workbench/settings/` folders in this change. Those folders should appear
  only when code is extracted into them.
- Update architecture-facing specs so the project no longer describes
  app/application planning as library-neutral after explicit bloc adoption.

## Impact
- Affected specs:
  - `editor-code-organization`
  - `editor-state-architecture`
  - `application-bloc-orchestration` (new)
- Affected code:
  - `lib/app/app.dart`
  - `lib/workbench/workspace/` bloc host files
  - `lib/workbench/workspace/widgets/blank_note_workspace_screen.dart`
  - `lib/editor_core/session/ink_editor_controller.dart`
  - `lib/editor_core/input/...`
  - `lib/editor_core/domain/...`
  - `lib/editor_core/rendering/...`
  - `lib/editor_core/infrastructure/...`
  - `pubspec.yaml`
  - workspace and integration tests around the editor session host
- Migration notes:
  - existing tests or embedding code that pass `controller:` or
    `eventRuntime:` directly to `BlankNoteWorkspaceScreen` will need to migrate
    to `WorkspaceSessionHandle` or `WorkspaceSessionFactory`
  - existing imports under `features/editor/...` and `app/presentation/...`
    will need to move to the new `editor_core/...`, `workbench/...`, and
    `app/...` paths
