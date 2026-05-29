# application-bloc-orchestration Specification

## Purpose
Define how `flutter_bloc` coordinates app bootstrap and workspace session
lifecycle while preserving editor-core ownership, hot-path boundaries, and
route-level orchestration responsibilities.
## Requirements
### Requirement: Adopt `flutter_bloc` for application orchestration
The system SHALL use the `flutter_bloc` package for the app/application layer
to orchestrate the library-first shell and workspace session lifecycle, while
keeping the editor controller, input pipeline, and domain modules free of bloc
imports.

#### Scenario: Bootstrap the library-first note shell from the app root
- **WHEN** the app launches without a directly requested editor target
- **THEN** the root presentation layer SHALL provide an application-layer
  library host through `BlocProvider`, `MultiBlocProvider`, or an equivalent
  `flutter_bloc` bootstrap surface
- **AND** dependencies needed by the library and workspace hosts MAY be
  supplied through constructor injection or `RepositoryProvider`
- **AND** the default root presentation surface SHALL be the library-first note
  shell rather than a directly mounted blank-note editor
- **AND** the app bootstrap MAY still live in `app/` while the concrete
  library and workspace bloc files live under `workbench/`

#### Scenario: Bootstrap a directly requested editor target
- **WHEN** the app resolves startup or navigation directly to a selected note
  editor target
- **THEN** the presentation layer SHALL still provide the editor through a
  bloc-owned workspace host rather than constructing a default controller
  directly inside the screen widget
- **AND** that workspace host MAY be scoped to the editor route rather than
  eagerly created at the app root

### Requirement: Workspace bloc models lifecycle through explicit event and state
The system SHALL model workspace lifecycle orchestration through an explicit
`WorkspaceBloc`, typed `WorkspaceEvent`, and immutable `WorkspaceState`, even
when editor session creation is triggered from a library-first shell rather
than at app launch.

#### Scenario: Start the requested workspace session
- **WHEN** the user creates a blank note from the library shell, opens an
  existing note entry, or a higher-level host resolves directly to a selected
  note editor target
- **THEN** the presentation layer SHALL dispatch a startup or replacement event
  to `WorkspaceBloc`
- **AND** the bloc SHALL emit state transitions such as initializing and ready
  through `WorkspaceState`
- **AND** session creation SHALL occur as a consequence of those explicit bloc
  events instead of implicit widget-local initialization
- **AND** app boot MAY defer workspace session creation until a note-selection
  action occurs

#### Scenario: Return from the editor to the library shell
- **WHEN** the user navigates back from the editor surface to the library shell
- **THEN** the presentation layer SHALL preserve the selected note's latest
  runtime-local restore payload before the active workspace session is torn
  down or replaced
- **AND** the presentation layer SHALL base the route pop on an explicit
  bloc-observed snapshot-save acknowledgement rather than assuming that the
  handoff completed immediately after dispatching the save event
- **AND** `WorkspaceBloc` MAY dispose the inactive session after that handoff
  completes
- **AND** reopening the same note later in the same app run SHALL create a new
  workspace session from the preserved note snapshot rather than an empty
  default note

#### Scenario: Replace or shut down the active workspace session
- **WHEN** the app needs to replace the active session, switches to another
  selected note, or shuts the workspace host down
- **THEN** the presentation layer or higher-level host SHALL dispatch explicit
  replacement or shutdown events to `WorkspaceBloc`
- **AND** the bloc SHALL drive the corresponding state transition through
  `WorkspaceState`
- **AND** replacement or teardown SHALL NOT rely on ad-hoc public bloc helper
  methods as the primary lifecycle contract

### Requirement: Workspace bloc owns session lifecycle through a typed session handle
The system SHALL create, replace, and dispose the active workspace session
through an application-layer `WorkspaceBloc` and a typed
`WorkspaceSessionHandle`.

#### Scenario: Create or replace the active workspace session
- **WHEN** the app creates a new workspace session or replaces an existing one
- **THEN** the workspace bloc SHALL own the lifecycle of the corresponding
  `WorkspaceSessionHandle`
- **AND** that handle SHALL carry the controller and runtime references needed
  by the presentation layer
- **AND** the handle SHALL be consumed from a workbench-layer host rather than
  exposing raw controller or runtime objects at the app root
- **AND** the bloc SHALL expose the active session handle through immutable
  workspace state
- **AND** presentation widgets SHALL NOT keep routing work to stale session
  objects after the bloc publishes a replacement session

### Requirement: Distinguish owned and borrowed workspace sessions
The system SHALL define whether the active workspace session handle is
bloc-owned or caller-owned so disposal behavior remains deterministic after
bloc adoption.

#### Scenario: Use a bloc-created workspace session
- **WHEN** the workspace bloc creates a `WorkspaceSessionHandle` through its own
  session factory
- **THEN** the resulting handle SHALL be treated as bloc-owned
- **AND** the bloc SHALL dispose the controller and runtime behind that handle
  when the session is replaced or the bloc is disposed

#### Scenario: Dispose the bloc with an owned session
- **WHEN** `WorkspaceBloc` is disposed while the active session handle is
  bloc-owned
- **THEN** the bloc SHALL dispose the controller and runtime behind that handle
- **AND** it SHALL NOT leave an owned workspace session alive after host
  teardown

#### Scenario: Publish an externally supplied workspace session
- **WHEN** a test or higher-level host injects a prebuilt
  `WorkspaceSessionHandle` into the workspace bloc
- **THEN** that handle SHALL remain caller-owned
- **AND** the bloc SHALL NOT dispose the externally supplied handle's owned
  objects
- **AND** presentation widgets SHALL still switch to the newly published
  session without keeping stale references alive

#### Scenario: Reject ambiguous partial session overrides
- **WHEN** the application-layer workspace host is configured after bloc
  adoption
- **THEN** it SHALL accept a session factory or a prebuilt
  `WorkspaceSessionHandle`
- **AND** it SHALL NOT require separate raw `InkEditorController`-only or
  `InkEditorEventRuntime`-only override seams as part of the primary
  app/application contract

### Requirement: Route coarse-grained shell commands through WorkspaceEvent
The system SHALL route coarse-grained shell commands through explicit
`WorkspaceEvent` values while keeping raw canvas pointer input outside ordinary
bloc update flows.

#### Scenario: Trigger a toolbar or history action
- **WHEN** the user selects a tool, changes an eraser mode, or triggers undo or
  redo from a shell surface
- **THEN** the presentation layer SHALL dispatch an explicit `WorkspaceEvent`
  to `WorkspaceBloc`
- **AND** the bloc SHALL invoke the active controller or other
  session-owned dependency as needed to fulfill that request
- **AND** the resulting low-frequency shell snapshot SHALL be reflected through
  `WorkspaceState`

### Requirement: Keep WorkspaceState synchronized with controller truth
The system SHALL treat `WorkspaceState` as the single source of truth for
low-frequency shell UI while ensuring that shell snapshots only advance after
the active controller or session-owned dependency accepts the corresponding
mutation.

#### Scenario: Start a workspace from a non-default controller state
- **WHEN** `WorkspaceBloc` activates a newly created or injected
  `WorkspaceSessionHandle`
- **THEN** it SHALL hydrate the initial shell snapshot from the active
  controller truth before emitting the ready state
- **AND** selected tool, eraser mode, undo availability, and redo availability
  SHALL reflect the controller-backed session rather than assumed defaults

#### Scenario: Replace the active session with a preconfigured handle
- **WHEN** `WorkspaceBloc` replaces the active session with another
  `WorkspaceSessionHandle`
- **THEN** it SHALL read the replacement handle's controller-backed shell truth
  before publishing the next ready snapshot
- **AND** the replacement-ready state SHALL NOT reuse stale shell values from
  the prior session

#### Scenario: Apply a shell command successfully
- **WHEN** `WorkspaceBloc` handles a tool-selection, eraser-mode, undo, or redo
  event and the active controller accepts the requested mutation
- **THEN** the bloc SHALL emit the matching shell snapshot through
  `WorkspaceState`
- **AND** the emitted state SHALL reflect the controller-owned truth for that
  low-frequency shell concern

#### Scenario: Reject or fail a shell command
- **WHEN** `WorkspaceBloc` handles a coarse-grained shell event and the active
  controller rejects or fails that request
- **THEN** the bloc SHALL preserve the previous shell snapshot rather than
  emitting a divergent selected-tool, eraser-mode, or history state
- **AND** the bloc SHALL expose a typed failure or rejection outcome through
  `WorkspaceState` or an equivalent listener-safe state boundary

### Requirement: Keep drawing hot-path input outside bloc update flows
The system SHALL keep raw pointer sampling, active preview updates, and canvas
hot-path rendering outside ordinary bloc state emission loops.

#### Scenario: Draw a stylus stroke while the workspace host is active
- **WHEN** the user presses, moves, and releases the stylus on the canvas
- **THEN** the canvas input pipeline SHALL continue talking directly to the
  active `InkEditorController`
- **AND** the app SHALL NOT require one bloc state emission per pointer sample
- **AND** realtime preview rendering SHALL remain controller or input-pipeline
  driven

### Requirement: Enforce the editor-core boundary in lint and test tooling
The system SHALL enforce the `editor_core/` dependency boundary through both
analyzer-time lint feedback and a repository-owned architecture test.

#### Scenario: Run analyzer on a forbidden editor-core import
- **WHEN** `flutter analyze` or equivalent analyzer-driven lint runs after bloc
  adoption
- **THEN** the project SHALL reject imports from `lib/editor_core/` into
  `workbench/`, `app/`, or `flutter_bloc`
- **AND** the lint configuration SHALL be defined through
  `analysis_options.yaml` plus a project-supported import restriction tool

#### Scenario: Run the editor-core boundary architecture test
- **WHEN** the project runs its targeted or CI test suite
- **THEN** a dedicated architecture test SHALL scan Dart files under
  `lib/editor_core/`
- **AND** that test SHALL fail on forbidden package imports into `workbench/`,
  `app/`, or `flutter_bloc`
- **AND** it SHALL also fail on relative imports that escape `editor_core/` and
  enter `workbench/` or `app/`

### Requirement: Document the hybrid hot-path boundary for maintainers
The system SHALL leave explicit maintainer guidance that `WorkspaceBloc` does
not own realtime canvas input or rendering data.

#### Scenario: Read the workspace bloc module
- **WHEN** a maintainer opens the workspace bloc module or adjacent
  architecture-facing documentation after bloc adoption
- **THEN** that module or document SHALL warn that canvas pointer samples,
  active stroke buffers, preview geometry, and render-path data must not be
  placed in `WorkspaceBloc`
- **AND** it SHALL direct maintainers to `InkEditorController` and the input
  pipeline for realtime drawing behavior

### Requirement: Use standard bloc presentation consumers for lifecycle and shell state
The system SHALL consume workspace lifecycle and shell snapshot state through
standard `flutter_bloc` presentation widgets.

#### Scenario: Render workspace readiness or react to workspace failure
- **WHEN** the presentation layer needs to render workspace readiness, consume
  shell-level state, or react to one-off lifecycle outcomes
- **THEN** it SHALL use `BlocBuilder`, `BlocListener`, `BlocConsumer`, or an
  equivalent standard `flutter_bloc` consumer
- **AND** it SHALL NOT depend on ad-hoc manual bloc state polling as the
  primary presentation contract

### Requirement: Preserve testable session override seams
The system SHALL preserve explicit seams for tests to control the active
workspace session even after application-layer bloc adoption.

#### Scenario: Build a widget test with a controlled workspace session
- **WHEN** a test needs a deterministic workspace session
- **THEN** the workspace bloc or app bootstrap SHALL accept an injected
  `WorkspaceSessionHandle` or session factory
- **AND** tests SHALL NOT depend on widget-owned default session creation to
  reach the blank-note workspace

### Requirement: Keep library-editor navigation simple and testable in the first milestone
The system SHALL keep the first milestone library-editor navigation on
Flutter's built-in route stack so the new shell can be introduced without
adding a higher-level router dependency immediately.

#### Scenario: Navigate from the library shell to the editor
- **WHEN** the user opens a note from the library shell
- **THEN** the presentation layer SHALL transition to the editor through
  Flutter's built-in `Navigator`, `PageRoute`, or an equivalent built-in route
  surface
- **AND** the back action SHALL return to the library shell through that same
  route stack
- **AND** the first milestone SHALL NOT require adoption of a third-party
  router solely to support the library-first note flow

### Requirement: Preserve requested note restore context across workspace retry
The system SHALL preserve the directly requested note restore context when the
user retries a failed workspace startup from a library-driven editor route.

#### Scenario: Retry reopening a note after seeded startup failure
- **WHEN** the app opens a note editor route from a library-owned restore
  payload and workspace startup fails before the editor becomes ready
- **THEN** the retry action SHALL restart the workspace with the same restore
  payload or an equivalent session request for that same note identity
- **AND** the retry flow SHALL NOT silently fall back to a fresh blank note
  unless the user explicitly chooses a new-note path instead
- **AND** shared failure UI MAY still be reused across blank-note and
  library-note routes as long as seeded retry semantics remain correct

