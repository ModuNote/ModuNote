## ADDED Requirements

### Requirement: Extension manifest contributions adapt into the workbench catalog
The system SHALL adapt validated extension manifest contributions into the
existing workbench contribution catalog instead of introducing a parallel
extension-only panel or command registry.

#### Scenario: Register extension-provided panels and commands
- **WHEN** an active extension declares panel or command contributions in its
  validated manifest
- **THEN** the extension host SHALL convert those declarations into
  workbench contribution descriptors accepted by the existing registry
- **AND** descriptor validation, duplicate identifier handling, ordering, and
  placement hints SHALL follow the same rules used by first-party
  contributions
- **AND** extension command descriptors SHALL preserve enough host-owned
  metadata to distinguish `host`, `widget`, and reserved `background` command
  handlers before invocation
- **AND** extension-specific package paths, bridge sessions, and widget runtime
  state SHALL remain outside the contribution descriptor

#### Scenario: Isolate a rejected extension contribution
- **WHEN** one extension contribution has a duplicate identifier, unsupported
  placement, invalid command id, unsupported command handler, or invalid panel
  asset reference
- **THEN** the host SHALL reject that contribution before it appears in the
  workbench catalog
- **AND** other valid first-party and extension contributions SHALL remain
  available
- **AND** the rejection SHALL be observable through typed extension diagnostics

### Requirement: HTML panel descriptors remain host-rendered
The system SHALL represent extension HTML panels as workbench panel
contributions while requiring the workbench host to render the actual HTML
surface through an extension widget adapter.

#### Scenario: Select an extension HTML panel for a panel slot
- **WHEN** a layout host selects an extension-provided panel contribution for a
  right-panel or bottom-panel placement
- **THEN** the selected descriptor SHALL provide stable metadata and placement
  eligibility only
- **AND** the workbench SHALL resolve the descriptor back to host-owned
  extension widget rendering metadata through the dedicated extension widget
  layer before building the Flutter widget
- **AND** ordinary workbench workspace widgets SHALL not directly load extension
  HTML assets or inject the extension bridge
- **AND** concrete HTML/WebView controller objects SHALL NOT be stored in the
  contribution catalog
