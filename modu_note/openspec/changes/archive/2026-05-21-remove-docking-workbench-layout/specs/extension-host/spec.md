## ADDED Requirements
### Requirement: Extension panels in fixed layout
The extension host SHALL render extension HTML panels through the fixed
workbench panel slot without relying on docking item lifecycle, docking tabs, or
docking-specific wrapper widgets.

#### Scenario: Render an extension panel in the fixed auxiliary slot
- **WHEN** the fixed workbench layout selects an enabled extension HTML panel
- **THEN** the workbench SHALL render it through `ExtensionPanelRenderer` and
  the extension widget layer
- **AND** the panel SHALL NOT be wrapped in a docking item, docking tab, or
  docking package widget
- **AND** the extension widget session SHALL remain scoped to the selected
  fixed panel slot and SHALL be disposed when that selected panel is replaced,
  disabled, or the workspace is disposed

#### Scenario: Avoid session churn from layout rebuilds
- **WHEN** the extension host publishes widget session state or the workspace
  rebuilds for unrelated editor UI updates
- **THEN** the fixed layout SHALL NOT create repeated extension widget sessions
  for the same still-selected panel
- **AND** session id suffixes SHALL NOT appear to increment continuously while
  the user is not intentionally opening or replacing an extension panel

#### Scenario: Keep note controls interactive with extension panels installed
- **WHEN** extension packages are installed and enabled
- **THEN** the left-side note controls and editor canvas SHALL remain clickable
  before and after an extension panel is selected
- **AND** extension HTML widgets SHALL continue to open through the
  native-window renderer rather than an embedded workbench WebView surface
