## ADDED Requirements
### Requirement: Inspector extension panel selector
The extension host SHALL expose enabled extension HTML panel contributions to
the inspector so users can open a widget panel from the fixed auxiliary slot.

#### Scenario: Select an enabled extension panel
- **WHEN** the inspector extension list shows an enabled extension with a
  validated HTML panel contribution
- **THEN** the user SHALL be able to click the panel row to select it
- **AND** the workbench SHALL render that panel through `ExtensionPanelRenderer`
  and the existing extension widget layer
- **AND** the selection SHALL NOT create a second HTML rendering path outside
  the extension widget layer

#### Scenario: Do not open disabled extensions
- **WHEN** an extension is discovered but disabled
- **THEN** the inspector list MAY show its disabled status
- **AND** clicking it SHALL NOT select or render an extension widget panel
- **AND** no widget session SHALL be created for the disabled extension

#### Scenario: Return to extension list
- **WHEN** an extension widget panel is selected from the inspector
- **THEN** the selected panel view SHALL provide a user action that returns the
  auxiliary slot to the inspector extension list
- **AND** the selected widget session SHALL be disposed according to the
  extension widget layer lifecycle when the panel is replaced
