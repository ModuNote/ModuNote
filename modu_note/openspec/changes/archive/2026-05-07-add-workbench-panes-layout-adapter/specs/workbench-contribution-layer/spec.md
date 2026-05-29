## ADDED Requirements

### Requirement: Panel contribution placement through layout adapters
The system SHALL allow workbench layout adapters to consume eligible panel
contributions from the contribution catalog without embedding concrete layout
engine state in contribution descriptors.

#### Scenario: Select a panel contribution for the layout host
- **WHEN** the workbench layout host needs an auxiliary panel
- **THEN** it SHALL select from contribution descriptors whose kind is `panel`
  and whose placement hints are compatible with the layout host
- **AND** selection SHALL remain deterministic when multiple panel
  contributions are eligible
- **AND** the selected descriptor SHALL NOT contain `panes` controller objects,
  pane instances, or serialized layout state

#### Scenario: Register a first-party inspector placeholder panel
- **WHEN** the panes layout adapter is introduced
- **THEN** the workbench SHALL register a first-party inspector placeholder
  panel contribution
- **AND** that placeholder SHALL validate the panel contribution path without
  adding editor mutation behavior, page-list semantics, or document-structure
  controls
- **AND** existing command contributions such as undo and redo SHALL continue
  to route through the established workspace command path
