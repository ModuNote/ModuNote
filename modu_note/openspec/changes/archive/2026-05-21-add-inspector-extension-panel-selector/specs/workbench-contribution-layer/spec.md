## MODIFIED Requirements
### Requirement: Panel contribution placement through layout adapters
The system SHALL allow workbench layout adapters to consume eligible panel
contributions from the contribution catalog without embedding concrete layout
engine state in contribution descriptors.

#### Scenario: Select a panel contribution for the layout host
- **WHEN** the fixed workbench layout host needs an auxiliary panel
- **THEN** it SHALL select from contribution descriptors whose kind is `panel`
  and whose placement hints are compatible with the layout host
- **AND** selection SHALL remain deterministic when multiple panel
  contributions are eligible
- **AND** the selected descriptor SHALL NOT contain `panes` controller objects,
  pane instances, widget session objects, WebView objects, or serialized layout
  state

#### Scenario: Register a first-party inspector selector panel
- **WHEN** the fixed panes layout adapter is active
- **THEN** the workbench SHALL register a first-party inspector panel
  contribution that can list eligible extension panel contributions
- **AND** selecting an extension from that list SHALL update workbench-owned
  auxiliary panel selection state rather than mutating contribution descriptors
- **AND** existing command contributions such as undo and redo SHALL continue to
  route through the established workspace command path
