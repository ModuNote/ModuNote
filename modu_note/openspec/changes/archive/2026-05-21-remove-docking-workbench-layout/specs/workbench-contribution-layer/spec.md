## MODIFIED Requirements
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
