## MODIFIED Requirements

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

## ADDED Requirements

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
