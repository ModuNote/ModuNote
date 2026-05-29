## MODIFIED Requirements
### Requirement: Library-neutral application planning
The system SHALL keep app/application planning library-neutral until a concrete
state-management library is explicitly adopted, and after adoption it SHALL
confine that library's concrete file naming and imports to the
app-shell boundary while keeping the standalone editor engine physically
separate.

#### Scenario: Plan application-layer folders before library adoption
- **WHEN** the project documents future `app/application` folders or examples
  before choosing a concrete library
- **THEN** it SHALL use neutral names such as hosts, coordinators, facades, or
  view models
- **AND** the plan MAY mention `Bloc`, `Cubit`, `Riverpod`, or `Provider` as
  examples without hard-coding file names that require one of them

#### Scenario: Adopt `flutter_bloc` for workspace orchestration
- **WHEN** the project explicitly adopts `flutter_bloc` for workspace or shell
  orchestration
- **THEN** concrete files such as `workspace_bloc.dart`,
  `workspace_event.dart`, `workspace_state.dart`,
  `workspace_session_handle.dart`, and `BlocProvider` bootstrapping MAY live
  under `workbench/` and `app/`
- **AND** editor input, controller, domain, rendering, and infrastructure
  modules SHALL live under `editor_core/` and remain free of
  `flutter_bloc` imports
- **AND** architecture-facing docs SHALL describe the concrete bloc boundary
  instead of continuing to present that layer as library-neutral planning

#### Scenario: Document top-level layer directions after adoption
- **WHEN** the project documents the post-adoption source tree
- **THEN** it SHALL describe `app/`, `workbench/`, and `editor_core/` as
  separate top-level layers
- **AND** it SHALL document that `app/` may import `workbench/` and
  `editor_core/`, `workbench/` may import `editor_core/`, and `editor_core/`
  must not import `workbench/` or `app/`
- **AND** editor-side canvas modules bound directly to the controller SHALL use
  a role-specific folder such as `rendering/` rather than a generic
  `presentation/` folder name

#### Scenario: Preserve the top-level layer split in maintainer guidance
- **WHEN** maintainers add or move source files after the layered split lands
- **THEN** project guidance such as `AGENTS.md`, architecture docs, or adjacent
  module notes SHALL direct them to place high-frequency input, session, and
  rendering code under `editor_core/`
- **AND** it SHALL direct them to place bloc-driven shell orchestration and
  workspace widgets under `workbench/`
- **AND** it SHALL direct them to keep app bootstrap concerns under `app/`
