## Context
The current app root launches `BlankNoteWorkspaceScreen` directly, and that
screen still owns the default editor session for ordinary app startup. The
editor controller already enforces the important hot-path boundary: canvas
input, preview invalidation, and document mutation remain controller-driven and
outside a general-purpose app-state library.

The current directory plan is still weaker than the intended boundary. The
editor engine currently lives under `features/editor/...`, while the proposed
bloc host lives in a separate application folder. That leaves the same
ambiguous `application` naming on both the editor side and the app side, which
works against the requested separation between high-frequency editor code and
low-frequency shell orchestration.

The requested change is not a full editor-core migration to bloc. It is an
application-layer adoption of `flutter_bloc` so the app has an explicit owner
for workspace lifecycle and app boot, paired with a top-level source-tree split
that makes the editor engine and the app shell physically distinct.

## Goals
- Adopt `flutter_bloc` in the app/application layer.
- Make the editor-engine boundary obvious in the top-level folder structure.
- Move workspace session ownership out of widget-local default construction.
- Define explicit ownership rules for bloc-created versus externally supplied
  workspace session handles.
- Keep canvas input sampling, preview updates, and controller mutation lanes
  outside bloc event or rebuild hot paths.
- Preserve testability by allowing injected session factories or session-owned
  objects where needed.

## Non-Goals
- Replacing `InkEditorController` with bloc state.
- Routing raw pointer samples, active preview buffers, or per-sample canvas
  invalidation through bloc state.
- Preserving raw `InkEditorController`-only or `InkEditorEventRuntime`-only
  override seams at the application boundary after bloc adoption.
- Introducing multiple app blocs for persistence, sync, or navigation in the
  same change.
- Redesigning the editor command architecture or public runtime contracts.

## Decision
Adopt the `flutter_bloc` package and introduce a single application-layer
workspace host as the first concrete bloc surface. The initial host uses an
explicit `WorkspaceBloc`, `WorkspaceEvent`, and immutable `WorkspaceState`
contract rather than a `Cubit`.

At the same time, replace the current `features/editor/...`-centric structure
with a VS Code-style separation between a standalone editor engine and the app
shell:

```text
lib/
  editor_core/
    input/
    domain/
    session/
    rendering/
    infrastructure/

  workbench/
    workspace/
      workspace_bloc.dart
      workspace_event.dart
      workspace_state.dart
      workspace_session_handle.dart
      workspace_session_factory.dart
      widgets/
        blank_note_workspace_screen.dart

  app/
    app.dart
    routing/
```

The user explicitly asked to prefer `Bloc` over `Cubit`. This change therefore
models workspace lifecycle transitions through named events such as app boot,
session replacement, and shutdown, even though the initial scope remains small.
That keeps the first app/application host aligned with the requested event/state
shape without moving the editor hot path into bloc.

## Proposed Architecture

### App Root
- `app/app.dart`
- optional `app/routing/...`

Responsibilities:
- bootstrap the application shell
- provide `WorkspaceBloc` from the app root
- avoid owning editor-session defaults directly

### Workbench Layer
- `workbench/workspace/workspace_bloc.dart`
- `workbench/workspace/workspace_event.dart`
- `workbench/workspace/workspace_state.dart`
- `workbench/workspace/workspace_session_handle.dart`
- optional `workbench/workspace/workspace_session_factory.dart`
- `workbench/workspace/widgets/blank_note_workspace_screen.dart`

Responsibilities:
- create the default `WorkspaceSessionHandle`
- expose session lifecycle state such as initializing, ready, and failed
- expose low-frequency shell snapshot state such as selected tool, eraser mode,
  undo availability, redo availability, and failure status
- act as the single source of truth for those low-frequency shell snapshots
- own replacement and disposal of bloc-created session handles
- preserve caller ownership for externally supplied session handles
- model workspace lifecycle transitions through explicit events and states
- keep workbench UI and lifecycle orchestration out of `editor_core/`

The first change keeps all workspace-specific bloc files directly under
`workbench/workspace/` instead of introducing a nested `bloc/` folder. At the
expected file count for this change, a dedicated pattern folder adds naming
noise without improving discoverability.

### WorkspaceSessionHandle Minimum Surface
- `InkEditorController controller`
- `InkEditorEventRuntime eventRuntime`
- ownership metadata or equivalent disposal contract so the bloc can determine
  whether the handle is bloc-owned or caller-owned without inferring from raw
  widget parameters

The first implementation should keep this surface intentionally small. If later
work introduces sync, persistence, or collaboration services, those should be
added behind the handle only when they are part of the active workspace-session
boundary.

### WorkspaceSessionFactory Contract
- `WorkspaceSessionFactory` is synchronous in this change
- the factory returns a fully initialized `WorkspaceSessionHandle`
- synchronous construction failures are caught by `WorkspaceBloc` and converted
  into failure state transitions

The current blank-note workspace only creates local controller and runtime
objects, so synchronous construction is the simplest contract. A later change
may introduce asynchronous session creation if the workspace boot path begins
depending on storage, sync, or remote resources.

### WorkspaceState Minimum Field Set
- lifecycle status such as initializing, ready, and failure
- active `WorkspaceSessionHandle?`
- selected tool
- selected eraser mode
- undo availability
- redo availability
- typed failure or rejection snapshot suitable for `BlocListener` or error UI

These fields define the low-frequency shell snapshot owned by `WorkspaceBloc`.
Realtime preview state, active pointer traces, and render-path data remain
outside `WorkspaceState`.

### Shell Snapshot Hydration on Session Activation
- whenever `WorkspaceBloc` activates a newly created or newly injected
  `WorkspaceSessionHandle`, it first reads the controller-owned shell truth from
  that handle before emitting the ready snapshot
- the initial ready snapshot must be hydrated from controller state for:
  - selected tool
  - selected eraser mode
  - undo availability
  - redo availability
- startup and replacement follow the same rule so borrowed handles and
  non-default controller configurations do not render stale default shell UI on
  first paint
- later coarse-grained shell events continue to follow the same
  controller-first update rule before emitting the next `WorkspaceState`

### Presentation Layer
- `app/app.dart`
- `workbench/workspace/widgets/blank_note_workspace_screen.dart`

Responsibilities:
- provide the bloc at the app root with `BlocProvider`
- optionally provide session factories or related dependencies through
  constructor injection or `RepositoryProvider`
- render workspace lifecycle and shell snapshot state through `BlocBuilder`,
  `BlocListener`, or equivalent standard `flutter_bloc` consumers
- dispatch coarse-grained shell actions to `WorkspaceBloc` as explicit
  `WorkspaceEvent` values
- keep `InkCanvas` bound directly to the active controller for realtime input

### Editor Core and Input
- `editor_core/session/ink_editor_controller.dart`
- `editor_core/input/...`
- `editor_core/domain/...`
- `editor_core/rendering/ink_canvas.dart`
- `editor_core/infrastructure/...`

Responsibilities:
- remain the owner of realtime input handling and preview updates
- continue to expose listenables and command entry points
- stay free of `flutter_bloc` imports

`editor_core/rendering/` is intentionally named `rendering/` rather than
`presentation/`. The canvas surface is a Flutter widget, but its role is
controller-bound rendering and repaint management, not workbench-level
application presentation.

This change does not create empty `workbench/toolbar/`, `workbench/document/`,
or `workbench/settings/` folders. Those should appear only when code is
actually extracted from the workspace screen or when new shell surfaces are
introduced.

## Dependency Direction Rules

### Top-Level Rules
```text
app/        -> may import workbench/, editor_core/
workbench/  -> may import editor_core/
editor_core/-> must not import workbench/ or app/
```

These rules are the primary reason to split the top-level tree. They make it
easy to review or lint for boundary violations, and they prevent high-frequency
editor code from acquiring accidental app-shell dependencies.

### Enforcement Plan
- lint-time feedback should run as part of `flutter analyze`
- the preferred lint shape is an import-boundary rule in
  `analysis_options.yaml` backed by a project-supported import restriction tool
  such as `custom_lint`, `import_lint`, or an equivalent analyzer plugin
- that lint must reject imports from within `lib/editor_core/` to:
  - `package:modu_note/workbench/...`
  - `package:modu_note/app/...`
  - `package:flutter_bloc/...`
- because analyzer plugins may not reliably catch every relative import shape,
  the project should also add a dedicated architecture test such as
  `test/architecture/editor_core_dependency_boundary_test.dart`
- that architecture test should walk every Dart file under `lib/editor_core/`
  and fail if it finds:
  - forbidden package imports into `workbench/`, `app/`, or `flutter_bloc`
  - relative imports that escape `editor_core/` and land in `workbench/` or
    `app/`
- both the lint rule and the architecture test belong to the long-term
  boundary contract; the lint gives fast editor and CI feedback, and the test
  gives a repository-controlled enforcement path that stays valid even if lint
  tooling changes

### `editor_core/` Internal Rules
```text
domain/                  -> pure business rules
session/                 -> may import domain/, infrastructure/
input/                   -> may import session/
rendering/               -> may import session/
infrastructure/          -> supports domain/session implementation
```

`domain/` should stay as pure as practical. `session/` acts as the editor host
that composes domain rules and infrastructure helpers. `input/` and
`rendering/` stay controller-bound.

## Data Flow
1. App boot creates `WorkspaceBloc` from the root presentation layer.
2. The presentation layer dispatches a startup event to `WorkspaceBloc`.
3. The bloc creates the default `WorkspaceSessionHandle` through a session
   factory, hydrates the shell snapshot from controller truth, and emits a
   ready `WorkspaceState`.
4. `BlankNoteWorkspaceScreen` reads the active session handle from bloc state.
5. Toolbar and workbench controls dispatch explicit `WorkspaceEvent` values
   such as tool selection, eraser mode changes, undo requests, and redo
   requests.
6. Session replacement and shutdown also enter the host through explicit
   `WorkspaceEvent` variants.
7. The bloc invokes the active controller or session-owned services as needed
   to fulfill those coarse-grained events.
8. The bloc emits the next low-frequency shell snapshot only after the
   controller-side mutation succeeds or returns a typed outcome.
9. Failed or rejected controller mutations preserve the previous shell snapshot
   and surface an explicit failure or rejection state instead of drifting away
   from controller truth.
10. The bloc performs ownership-aware disposal for the old handle if that
    handle is bloc-owned.
11. Session replacement follows the same hydration rule before publishing the
    next ready snapshot.
12. Canvas pointer events continue to call the controller directly through the
    existing input pipeline.
13. Lifecycle and shell-level UI rebuilds consume `WorkspaceState` through
    standard bloc widgets, while canvas preview rendering remains
    controller-driven.

## Session Ownership Contract

### Owned sessions
- session handles created by the bloc's session factory are bloc-owned
- the bloc disposes the controller and runtime behind that handle when the
  handle is replaced or when the bloc itself is disposed

### Borrowed sessions
- session handles injected from tests or higher-level hosts remain caller-owned
- the bloc exposes and can replace those handles, but it does not dispose them
  automatically
- replacement semantics still require the presentation layer to stop routing
  work to the old borrowed handle once a new session is published

## Injection Boundary

- the app/application layer accepts either a `WorkspaceSessionFactory` or a
  prebuilt `WorkspaceSessionHandle`
- the app/application layer does not accept raw `InkEditorController`-only or
  `InkEditorEventRuntime`-only overrides after bloc adoption
- ownership is determined once at the handle boundary instead of being inferred
  separately for each low-level object

## Onboarding Guardrail

- `WorkspaceBloc` and adjacent application-layer docs should include an
  explicit warning that canvas pointer samples, active stroke buffers, preview
  geometry, and render-path data must not be routed through bloc state
- maintainers should treat `InkEditorController` as the direct owner of
  realtime drawing behavior and `WorkspaceBloc` as the owner of lifecycle and
  low-frequency shell state

## Trade-Offs

### Why not move the controller state into bloc?
That would push stroke sampling, preview churn, and fast canvas invalidation
onto ordinary bloc update flows, which conflicts with the current architecture
and existing specs.

### Why not keep widget-owned session creation?
That keeps application orchestration implicit inside one screen and makes it
harder to grow the app shell around a stable application-layer host.

### Why start with one bloc?
The current app surface is still small. One workspace host is enough to adopt
bloc cleanly without prematurely splitting the application layer into multiple
state managers.

### Why use `Bloc` instead of `Cubit` immediately?
The requested direction is explicit event and state modeling. Using
`WorkspaceBloc` from the first adoption step makes lifecycle transitions such
as startup, replacement, and teardown explicit and testable without requiring a
second architectural flip from one bloc host shape to another later.

### Why require a session handle instead of raw controller or runtime overrides?
Raw partial overrides create ambiguous mixed-ownership rules. A single
`WorkspaceSessionHandle` gives the bloc one concrete unit of lifecycle and
disposal, which keeps both implementation and tests predictable.

### Why route toolbar actions through the bloc?
This matches the standard bloc presentation pattern more closely: the UI emits
events, the bloc performs business-logic work through injected dependencies or
the active session handle, and the UI rebuilds from bloc state for
non-realtime shell concerns.

### Why move to `editor_core/` and `workbench/` instead of keeping `features/editor/`?
The folder split makes the editor engine versus app shell distinction visible
at the top of the tree. That is clearer than keeping both sides under
similarly named `application` folders, and it makes future import-direction
enforcement much easier.

### Why keep `BlankNoteWorkspaceScreen` under `workbench/workspace/widgets/` for now?
The current workspace screen still mixes lifecycle, toolbar, and shell surface
code. Moving it under the workbench boundary makes its role explicit without
forcing a large toolbar extraction in the same step. Toolbar-specific folders
should be introduced only when the screen is actually split.

### Why require controller-first success before emitting shell state?
This prevents state drift between the low-frequency shell UI and the active
editor session. If the controller rejects or fails a request, the bloc keeps
the prior shell snapshot instead of showing a tool or history state the editor
did not actually adopt.

## Future Decomposition

- one `WorkspaceBloc` is appropriate for the current blank-note scope
- if persistence, sync, multi-tab, or other independent workflows expand
  significantly, the app/application layer should split responsibilities into
  dedicated blocs such as document sync or tab navigation hosts
- that future split should preserve the same hot-path rule: realtime canvas
  behavior remains outside ordinary bloc event loops

## Testing Strategy
- Add bloc tests for owned-session-handle creation and disposal,
  borrowed-session-handle replacement, explicit shutdown, failure, and
  non-disposal of caller-owned handles.
- Add bloc tests for coarse-grained shell events such as tool selection,
  eraser-mode changes, undo, and redo.
- Update widget tests to verify the app boots through bloc-provided session
  state and consumes shell state through standard bloc widgets.
- Verify toolbar and history commands dispatch `WorkspaceEvent` values and
  produce the expected shell state.
- Add tests that confirm rejected controller mutations do not emit a divergent
  shell snapshot.
- Keep existing controller and input tests as the primary protection for
  drawing hot-path behavior.
- Add bloc tests that startup and replacement hydrate the initial shell
  snapshot from controller truth rather than assuming default shell values.
- Add two boundary-enforcement layers for `editor_core/`:
  - analyzer-time import lint wired into `flutter analyze`
  - a dedicated architecture test that scans `lib/editor_core/` for forbidden
    package or relative imports into `workbench/`, `app/`, or `flutter_bloc`
