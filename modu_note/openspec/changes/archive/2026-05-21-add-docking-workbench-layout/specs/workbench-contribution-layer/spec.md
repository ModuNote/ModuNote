## ADDED Requirements
### Requirement: Dockable panel contribution consumption
The workbench contribution layer SHALL allow eligible panel descriptors to be
consumed as dockable panel items without storing concrete dock layout state in
the descriptors.

#### Scenario: Open an eligible panel as a dock item
- **WHEN** a first-party or enabled extension panel contribution is opened in a
  docking layout
- **THEN** the contribution descriptor SHALL provide only stable identity,
  title, ordering, placement hints, and host-owned metadata
- **AND** the workbench open-panel model SHALL own selected, open, closed, and
  tab ordering state
- **AND** concrete docking objects SHALL NOT be stored in the contribution
  catalog

#### Scenario: Remove disabled extension dock items
- **WHEN** an extension is disabled or removed while one of its panel
  contributions is open as a dock item
- **THEN** the workbench SHALL remove that dock item from the open-panel model
- **AND** first-party dock items and dock items from other enabled extensions
  SHALL remain available
- **AND** the extension host SHALL dispose the associated widget session through
  the extension widget lifecycle
