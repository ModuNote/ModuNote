## ADDED Requirements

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
