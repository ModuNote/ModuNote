## MODIFIED Requirements

### Requirement: Extension manifest contributions adapt into the workbench catalog
The system SHALL adapt enabled, validated extension manifest contributions into
the existing workbench contribution catalog instead of introducing a parallel
extension-only panel or command registry.

#### Scenario: Register enabled extension-provided panels and commands
- **WHEN** an enabled active extension declares panel or command contributions
  in its validated manifest
- **THEN** the extension host SHALL convert those declarations into workbench
  contribution descriptors accepted by the existing registry
- **AND** descriptor validation, duplicate identifier handling, ordering, and
  placement hints SHALL follow the same rules used by first-party
  contributions
- **AND** extension command descriptors SHALL preserve enough host-owned
  metadata to distinguish `host`, `widget`, and reserved `background` command
  handlers before invocation
- **AND** extension-specific package paths, bridge sessions, and widget runtime
  state SHALL remain outside the contribution descriptor

#### Scenario: Exclude disabled extension contributions
- **WHEN** a discovered extension is disabled in host-owned extension state
- **THEN** the workbench contribution layer SHALL NOT expose that extension's
  panels, commands, or toolbar entries in the active catalog
- **AND** disabling the extension SHALL remove or invalidate active contribution
  surfaces before the user can invoke them again
- **AND** first-party contributions and enabled extension contributions SHALL
  remain available

#### Scenario: Isolate a rejected extension contribution
- **WHEN** one extension contribution has a duplicate identifier, unsupported
  placement, invalid command id, unsupported command handler, invalid panel
  asset reference, or disabled owner
- **THEN** the host SHALL reject that contribution before it appears in the
  workbench catalog
- **AND** other valid first-party and enabled extension contributions SHALL
  remain available
- **AND** the rejection SHALL be observable through typed extension diagnostics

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
- **AND** ordinary workbench workspace widgets SHALL not directly load extension
  HTML assets or inject the extension bridge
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
