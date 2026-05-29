## ADDED Requirements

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
