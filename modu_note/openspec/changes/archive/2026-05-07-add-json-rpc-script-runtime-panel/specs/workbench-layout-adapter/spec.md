## ADDED Requirements
### Requirement: Bottom-panel layout slot
The system SHALL allow the workbench layout adapter to render an optional
bottom-panel region below the editor workspace without encoding runtime state in
layout descriptors.

#### Scenario: Render a bottom panel in the wide workspace
- **WHEN** the ready workspace has an eligible panel contribution with
  bottom-panel placement
- **THEN** the layout adapter SHALL render that panel in a bottom region below
  the primary editor area
- **AND** the editor area SHALL remain the primary expanded region
- **AND** the bottom region SHALL use stable sizing constraints so output
  updates do not resize the canvas unpredictably

#### Scenario: Render without a bottom panel
- **WHEN** no eligible bottom-panel contribution is available
- **THEN** the workbench SHALL preserve the existing editor, controls, and
  auxiliary panel layout behavior
- **AND** it SHALL NOT allocate an empty bottom-panel surface

#### Scenario: Keep concrete layout dependencies contained
- **WHEN** the bottom-panel slot is added to a concrete panes-backed adapter
- **THEN** direct `panes` imports SHALL remain limited to approved
  `lib/workbench/layout/panes_*.dart` adapter files
- **AND** contribution descriptors and runtime models SHALL NOT expose panes
  controller objects or serialized split-view state
