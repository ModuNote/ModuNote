# editor-code-organization Specification

## Purpose
Define the required layered source boundaries, dependency direction, and
staged-migration honesty for the editor codebase while app/application planning
remains library-neutral.
## Requirements
### Requirement: Layered editor source organization
The system SHALL organize editor code so presentation or rendering concerns,
high-frequency input processing, authoritative editor-core mutation logic,
app/application orchestration, and external data or infrastructure concerns
remain in distinct source boundaries.

#### Scenario: Plan the editor feature layout
- **WHEN** the project defines or refactors the editor feature source tree
- **THEN** it SHALL provide distinct homes for presentation or rendering code,
  input pipeline code, editor-core domain or state code, app/application
  orchestration code, and data or infrastructure code
- **AND** the editor source layout SHALL NOT require one monolithic controller
  module to own all of those concerns permanently

### Requirement: Directional dependency boundaries across editor layers
The system SHALL preserve one-way dependency flow so rendering and
app/application layers can depend on editor-core surfaces, but editor-core and
input code do not depend on widget implementations or app-state library types.

#### Scenario: Add a new input interpreter
- **WHEN** the project adds or refactors pointer tracking, gesture
  disambiguation, or preview buffering code
- **THEN** that code SHALL depend on editor-core commands, state contracts, or
  policy surfaces rather than directly depending on Flutter widget trees,
  repositories, or app-state library types
- **AND** editor-core types SHALL remain usable without importing presentation
  widgets

### Requirement: Keep app-state libraries outside the drawing hot path
The system SHALL use app-state libraries only for app/application orchestration
and SHALL keep raw input sampling, preview updates, and realtime editor-core
coordination outside ordinary app-state event or rebuild flows.

#### Scenario: Introduce a workspace state manager
- **WHEN** the app adds a `Bloc`, `Cubit`, `Provider`, or `Riverpod` surface for
  workspace, document-session, save, or shell UI state
- **THEN** that surface SHALL consume coarse-grained editor snapshots, command
  results, or repository outputs rather than raw pointer samples
- **AND** realtime preview rendering SHALL remain driven by the input pipeline
  and editor-core boundaries instead of ordinary app-state rebuild loops

### Requirement: Honest staged boundary contracts
The system SHALL describe first-stage migration shims and remaining extraction
work truthfully so completed checklists and architecture documents do not claim
that a boundary is finished while compatibility seams still remain in place.

#### Scenario: Record first-stage migration status
- **WHEN** the project keeps a compatibility shim such as a controller-backed
  input adapter, a widget-owned session host, or self-serializing domain types
- **THEN** the migration docs and task lists SHALL identify that seam as a
  first-stage or temporary boundary
- **AND** completed change checklists SHALL NOT claim final architectural
  alignment for that boundary until the shim is removed or formally accepted as
  long-term architecture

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

### Requirement: Contribution-aware top-level layer directions
The system SHALL document and enforce `contributions/` as a workbench-facing
contract layer once workbench contribution registration is introduced, while
preserving the existing editor-core, workbench, and app dependency direction.

#### Scenario: Document top-level layer directions after contribution adoption
- **WHEN** the project documents the post-contribution source tree
- **THEN** it SHALL describe `app/`, `workbench/`, `contributions/`, and
  `editor_core/` as separate top-level boundaries
- **AND** `app/` MAY import `workbench/`
- **AND** `workbench/` MAY import `contributions/` and `editor_core/`
- **AND** `contributions/` SHALL NOT import `workbench/`, `app/`, script
  runtimes, or extension host implementations
- **AND** `editor_core/` SHALL NOT import `workbench/`, `app/`,
  `contributions/`, extensions, or runtime adapters

#### Scenario: Keep contribution command descriptors editor-agnostic
- **WHEN** a contribution defines a command descriptor for a workbench-visible
  action
- **THEN** the descriptor SHALL express a stable command identifier and
  metadata rather than importing editor controller, editor command, or bloc
  implementation types
- **AND** the workbench SHALL own translation from that contribution command
  identifier into `WorkspaceEvent` values or session-owned editor calls
- **AND** extension-provided contributions SHALL use the same editor-agnostic
  descriptor boundary if they are introduced later

### Requirement: Layout adapter dependency containment
The system SHALL keep concrete split-view or docking package dependencies
inside workbench layout adapter implementation files so layout engine choices
do not leak into editor, contribution, app, or runtime contracts.

#### Scenario: Add the panes layout adapter
- **WHEN** the project introduces a `panes`-backed layout implementation
- **THEN** direct `panes` imports SHALL be allowed only in concrete adapter
  implementation files matching `lib/workbench/layout/panes_*.dart`
- **AND** public layout contract files under `lib/workbench/layout/` SHALL NOT
  expose `panes` types
- **AND** focused tests MAY import `panes` only when testing the panes adapter
  or boundary enforcement
- **AND** `contributions/` SHALL continue to describe panels, commands, and
  toolbar entries without importing `panes`
- **AND** `editor_core/` SHALL remain unaware of `panes`, workbench layout
  adapters, and panel descriptors
- **AND** `app/` SHALL continue to bootstrap the workbench without constructing
  or storing `panes` layout objects directly

#### Scenario: Guard the layout adapter boundary
- **WHEN** analyzer or architecture tests run after the panes adapter lands
- **THEN** they SHALL reject direct `panes` imports outside the approved
  adapter boundary
- **AND** they SHALL reject attempts to store `panes` controller or layout
  objects in `WorkspaceState`, contribution descriptors, or editor-core types

### Requirement: Script runtime boundary containment
The system SHALL place script runtime UI, lifecycle orchestration, JSON-RPC
transport, and interpreter host adapters under workbench-owned runtime
boundaries without introducing dependencies from `editor_core/` or
`contributions/` into runtime implementations.

#### Scenario: Add workbench runtime modules
- **WHEN** the project adds Python or JavaScript script runtime support
- **THEN** runtime controller, state, service, host adapter, and JSON-RPC client
  code SHALL live under a workbench runtime boundary such as
  `lib/workbench/runtime/`
- **AND** runtime console widgets MAY live under workbench workspace widgets or
  a workbench runtime widget folder
- **AND** `editor_core/` SHALL NOT import runtime host, JSON-RPC, process,
  Python, or JavaScript implementation packages

#### Scenario: Keep contribution descriptors runtime-agnostic
- **WHEN** a contribution descriptor describes the runtime console panel
- **THEN** it SHALL expose only stable identity, metadata, ordering, and
  placement hints
- **AND** it SHALL NOT import Python, JavaScript, process, socket, JSON-RPC, or
  embedded runtime implementation packages

#### Scenario: Guard runtime dependency direction
- **WHEN** architecture or analyzer tests run after runtime support is added
- **THEN** they SHALL reject runtime implementation imports from
  `editor_core/`, contribution descriptors, and public layout contracts
- **AND** they SHALL allow workbench runtime code to depend on typed
  contribution descriptors only through workbench-owned orchestration

### Requirement: Concrete rendering dependency containment
The system SHALL keep concrete rendering and platform-view dependencies out of
editor core, contribution contracts, workspace bloc state, and ordinary
workbench workspace widgets.

#### Scenario: Confine WebView dependencies to extension widget adapters
- **WHEN** extension HTML rendering uses `flutter_inappwebview`
- **THEN** direct `flutter_inappwebview` imports SHALL remain confined to
  extension widget adapter implementation files and their focused tests
- **AND** direct `webview_all` and `webview_flutter` imports SHALL be removed
  unless a later approved proposal reintroduces those adapters
- **AND** editor core, contribution descriptors, workspace bloc state, and
  ordinary workbench workspace widgets SHALL NOT import or expose WebView
  controller types

#### Scenario: Remove custom native extension window dependency
- **WHEN** the `flutter_inappwebview` renderer is active
- **THEN** the macOS runner SHALL NOT expose the custom
  `modu_note/extension_window` platform channel
- **AND** native image clipboard handoff and unrelated platform channels SHALL
  remain intact

