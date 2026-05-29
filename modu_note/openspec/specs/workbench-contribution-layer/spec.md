# workbench-contribution-layer Specification

## Purpose
TBD - created by archiving change add-workbench-contribution-layer. Update Purpose after archive.
## Requirements
### Requirement: Workbench contribution contract ownership
The system SHALL define a workbench contribution layer for workbench-visible
panels, commands, and toolbar entries that is separate from `editor_core/`,
script runtimes, and concrete split-view layout implementation.

#### Scenario: Register a first-party workbench contribution
- **WHEN** the app registers a built-in Dart panel, command, or toolbar entry
  for the workbench shell
- **THEN** the registration SHALL use the contribution-layer contract rather
  than ad hoc widget discovery
- **AND** the registration SHALL NOT require a JS runtime, Python runtime, or
  external extension package
- **AND** `editor_core/` SHALL remain unaware of the contribution identity,
  descriptor, and registration mechanism

#### Scenario: Keep split layout out of the contribution contract
- **WHEN** a contribution declares itself as eligible for the workbench
- **THEN** it MAY provide coarse placement hints for future layout consumers
- **AND** it SHALL NOT encode the concrete split tree, drag-resize state, tab
  grouping, or persisted dock layout inside the contribution descriptor

### Requirement: Stable contribution identity and descriptors
The system SHALL assign each contribution a stable identifier, contribution
kind, user-visible metadata, ordering metadata, and optional placement hints so
the workbench can build a deterministic catalog before rendering surfaces.

#### Scenario: Build a contribution catalog
- **WHEN** the workbench starts with a set of first-party contribution
  providers
- **THEN** the registry SHALL validate each descriptor before it appears in the
  catalog
- **AND** the resulting catalog SHALL expose deterministic ordering for
  contributions with explicit order values
- **AND** contributions with the same order value SHALL remain ordered by
  registration order

#### Scenario: Reject duplicate contribution identifiers
- **WHEN** two contributions attempt to register the same stable identifier in
  the same catalog scope
- **THEN** the registry SHALL reject or quarantine the duplicate registration
- **AND** the accepted catalog SHALL NOT expose two live contributions with the
  same identifier
- **AND** the rejection SHALL be observable through a typed diagnostic or
  result suitable for tests

### Requirement: Contribution lifecycle and fault isolation
The system SHALL manage contribution activation, deactivation, and teardown
through a workbench-owned lifecycle so faulty contributions cannot corrupt the
remaining catalog or editor session.

#### Scenario: Activate a valid contribution
- **WHEN** a valid contribution is registered for the current workbench scope
- **THEN** the registry or workbench host SHALL activate it exactly once before
  the contribution is used
- **AND** deactivation or disposal SHALL release that contribution exactly once
- **AND** duplicate disposal attempts SHALL be safe no-ops

#### Scenario: Isolate a failed contribution
- **WHEN** one contribution fails validation, activation, or descriptor
  creation
- **THEN** the registry SHALL prevent that contribution from becoming an active
  catalog entry
- **AND** other valid contributions SHALL remain available
- **AND** the failure SHALL NOT leave a half-registered panel, command, or
  toolbar entry behind

### Requirement: Workbench consumption without split-view dependency
The system SHALL allow the current workbench shell to consume the contribution
catalog without requiring the IDE-style split-view layout to exist first.

#### Scenario: Render current shell behavior through registered contributions
- **WHEN** a current first-party workbench surface is migrated to contribution
  registration
- **THEN** the user-visible shell behavior SHALL remain equivalent to the
  pre-migration behavior
- **AND** the workbench MAY render that contribution in the existing toolbar,
  route, or panel slot
- **AND** the migration SHALL NOT require docked panes, split resizing, tab
  persistence, or layout restoration

#### Scenario: Preserve a future split-view path
- **WHEN** a later split-view layout capability is implemented
- **THEN** it SHALL be able to consume the same contribution catalog for panel
  eligibility
- **AND** it SHALL own concrete placement, persistence, and resize behavior
  separately from contribution registration

### Requirement: Controlled command routing from contributions
The system SHALL route contribution-triggered editor or shell actions through
workbench-owned command surfaces instead of allowing contributions to mutate
editor state directly.

#### Scenario: Invoke an editor command from a contribution
- **WHEN** a toolbar or command contribution requests an editor action such as
  tool selection, undo, redo, or a future panel-driven mutation
- **THEN** the workbench SHALL route the request through the existing
  workspace/session command path
- **AND** accepted actions SHALL observe controller-owned editor truth
- **AND** rejected actions SHALL preserve the previous shell snapshot rather
  than letting the contribution create divergent state

#### Scenario: Register first-party history commands
- **WHEN** the workbench registers the built-in undo and redo actions as
  command contributions
- **THEN** those contributions SHALL expose stable command identifiers
- **AND** invoking them SHALL route through the existing workspace/session
  command path
- **AND** visible toolbar behavior SHALL remain equivalent to the pre-migration
  behavior

#### Scenario: Keep realtime input outside contributions
- **WHEN** the user draws or previews handwriting on the canvas
- **THEN** raw pointer samples, active stroke buffers, and preview geometry
  SHALL remain on the editor input and controller hot path
- **AND** contribution registration SHALL NOT require sample-level events to
  flow through the workbench registry

### Requirement: Future extension providers remain subordinate to the host
The system SHALL reserve a path for future extension hosts to provide validated
contributions while keeping the workbench host responsible for permissions,
placement, lifecycle, and command routing.

#### Scenario: Load a future extension-provided contribution
- **WHEN** a future extension host proposes a panel, command, or toolbar
  contribution
- **THEN** the workbench contribution layer SHALL validate it through the same
  descriptor and registry rules used for first-party contributions
- **AND** extension-provided contributions SHALL NOT directly own split-view
  layout state or editor mutation authority
- **AND** runtime-specific execution details SHALL remain outside the
  contribution descriptor

#### Scenario: Run without any extension runtime
- **WHEN** the app runs with no JS runtime, Python runtime, or external
  extension host enabled
- **THEN** first-party contribution registration SHALL continue to work
- **AND** the workbench SHALL remain able to render built-in panels, commands,
  and toolbar entries from the catalog

### Requirement: Panel contribution placement through layout adapters
The system SHALL allow fixed workbench layout adapters to consume eligible panel
contributions from the contribution catalog without embedding concrete layout
engine state in contribution descriptors.

#### Scenario: Select a panel contribution for the layout host
- **WHEN** the fixed workbench layout host needs an auxiliary panel
- **THEN** it SHALL select from contribution descriptors whose kind is `panel`
  and whose placement hints are compatible with the fixed layout host
- **AND** selection SHALL remain deterministic when multiple panel
  contributions are eligible
- **AND** the fixed layout SHALL select at most one auxiliary panel for rendering
  at a time
- **AND** the selected descriptor SHALL NOT contain `panes`, `docking`, WebView,
  bridge session, tab controller, or serialized layout state

#### Scenario: Defer multi-panel switching
- **WHEN** multiple first-party or extension panel contributions are eligible
  for the fixed auxiliary slot
- **THEN** the workbench SHALL use deterministic selection instead of rendering
  docking tabs or a tabbed panel switcher
- **AND** unselected extension panels SHALL remain discoverable through existing
  extension management or contribution listing surfaces
- **AND** any new fixed multi-panel switcher SHALL require a later non-docking
  proposal before becoming product behavior

#### Scenario: Register a first-party inspector placeholder panel
- **WHEN** the fixed panes layout adapter is active
- **THEN** the workbench SHALL register a first-party inspector placeholder
  panel contribution
- **AND** that placeholder SHALL validate the panel contribution path without
  adding editor mutation behavior, page-list semantics, or document-structure
  controls
- **AND** existing command contributions such as undo and redo SHALL continue to
  route through the established workspace command path

### Requirement: Runtime console bottom-panel contribution
The system SHALL allow the first-party runtime console to be registered as a
workbench panel contribution with bottom-panel placement while keeping runtime
execution authority in workbench-owned services.

#### Scenario: Register the runtime console contribution
- **WHEN** the workbench registers first-party workspace contributions
- **THEN** it SHALL be able to register a runtime console panel contribution
  with a stable contribution identifier
- **AND** that descriptor SHALL use `bottomPanel` placement
- **AND** that descriptor SHALL NOT contain runtime process handles, embedded
  interpreter handles, JSON-RPC clients, or transport objects

#### Scenario: Invoke runtime actions from the panel
- **WHEN** the runtime console contribution renders run, cancel, or language
  selection controls
- **THEN** those controls SHALL route through a workbench-owned runtime
  controller or service
- **AND** they SHALL NOT mutate editor controller state directly
- **AND** rejected runtime actions SHALL preserve the active editor shell
  snapshot

### Requirement: Extension manifest contributions adapt into the workbench catalog
The system SHALL adapt enabled, validated extension manifest contributions into
the existing workbench contribution catalog instead of introducing a parallel
extension-only panel or command registry.

#### Scenario: Register enabled extension-provided panels and commands
- **WHEN** an enabled active extension declares panel or command contributions
  in its validated manifest
- **THEN** the extension host SHALL convert those declarations into workbench
  contribution descriptors accepted by the existing registry
- **AND** descriptor validation, duplicate identifier handling, ordering, and
  placement hints SHALL follow the same rules used by first-party
  contributions
- **AND** extension command descriptors SHALL preserve enough host-owned
  metadata to distinguish `host`, `widget`, and reserved `background` command
  handlers before invocation
- **AND** extension-specific package paths, bridge sessions, and widget runtime
  state SHALL remain outside the contribution descriptor

#### Scenario: Exclude disabled extension contributions
- **WHEN** a discovered extension is disabled in host-owned extension state
- **THEN** the workbench contribution layer SHALL NOT expose that extension's
  panels, commands, or toolbar entries in the active catalog
- **AND** disabling the extension SHALL remove or invalidate active contribution
  surfaces before the user can invoke them again
- **AND** first-party contributions and enabled extension contributions SHALL
  remain available

#### Scenario: Isolate a rejected extension contribution
- **WHEN** one extension contribution has a duplicate identifier, unsupported
  placement, invalid command id, unsupported command handler, invalid panel
  asset reference, disabled owner, or an unsupported command handler type such
  as `background`
- **THEN** the host SHALL reject that contribution before it appears executable
  in the workbench catalog
- **AND** other valid first-party and enabled extension contributions SHALL
  remain available
- **AND** the rejection SHALL be observable through typed extension diagnostics
- **AND** widget-owned commands SHALL remain valid catalog contributions when
  their handler type is supported, even if a specific invocation later fails
  because no widget session is active

#### Scenario: Invoke extension commands through handler metadata
- **WHEN** a workbench surface invokes an extension-provided command descriptor
- **THEN** the workbench SHALL inspect the descriptor's extension id and command
  handler metadata
- **AND** `host` commands SHALL route only through approved public host command
  routes
- **AND** `widget` commands SHALL route through the active extension widget
  session dispatcher
- **AND** unsupported or missing metadata SHALL fail with a structured result
  before any editor mutation occurs

### Requirement: HTML panel descriptors remain host-rendered
The system SHALL represent enabled extension HTML panels as workbench panel
contributions while requiring the workbench host to render the actual HTML
surface through an extension widget adapter and host-owned extension state.

#### Scenario: Select an enabled extension HTML panel for a panel slot
- **WHEN** a layout host selects an enabled extension-provided panel
  contribution for a right-panel or bottom-panel placement
- **THEN** the selected descriptor SHALL provide stable metadata and placement
  eligibility only
- **AND** the workbench SHALL resolve the descriptor back to host-owned
  extension widget rendering metadata through the dedicated extension widget
  layer before building the Flutter widget
- **AND** ordinary workbench workspace widgets SHALL NOT directly load
  extension HTML assets or inject the extension bridge
- **AND** concrete HTML/WebView controller objects SHALL NOT be stored in the
  contribution catalog

#### Scenario: Prevent disabled panel rendering
- **WHEN** an extension panel contribution belongs to a disabled extension
- **THEN** the layout host SHALL NOT render that panel through the extension
  widget adapter
- **AND** any existing widget session for that panel SHALL be disposed through
  the extension host lifecycle
- **AND** the panel slot SHALL either select another eligible contribution or
  render no extension panel

### Requirement: Extension panel selection fallback
The workbench contribution layer SHALL preserve usable first-party panel
surfaces when extension panels are unavailable, disabled, or fail to resolve.

#### Scenario: Fall back when an extension panel cannot render
- **WHEN** a selected extension panel descriptor cannot be resolved to an
  enabled package and panel contribution
- **THEN** the workbench SHALL avoid creating an HTML widget session for that
  descriptor
- **AND** the user SHALL still be able to use the editor canvas and first-party
  panels
- **AND** the failure SHALL be visible through a redacted extension diagnostic

