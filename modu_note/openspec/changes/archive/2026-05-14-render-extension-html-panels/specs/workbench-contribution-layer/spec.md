## MODIFIED Requirements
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

## ADDED Requirements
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
