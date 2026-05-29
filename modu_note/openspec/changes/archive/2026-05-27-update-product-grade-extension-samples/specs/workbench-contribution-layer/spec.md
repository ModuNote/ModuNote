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
  asset reference, disabled owner, or an unsupported command handler type such
  as `background`
- **THEN** the host SHALL reject that contribution before it appears executable
  in the workbench catalog
- **AND** other valid first-party and enabled extension contributions SHALL
  remain available
- **AND** the rejection SHALL be observable through typed extension diagnostics
- **AND** widget-owned commands SHALL remain valid catalog contributions when
  their handler type is supported, even if a specific invocation later fails
  because no widget session is active

#### Scenario: Invoke extension commands through handler metadata
- **WHEN** a workbench surface invokes an extension-provided command descriptor
- **THEN** the workbench SHALL inspect the descriptor's extension id and command
  handler metadata
- **AND** `host` commands SHALL route only through approved public host command
  routes
- **AND** `widget` commands SHALL route through the active extension widget
  session dispatcher
- **AND** unsupported or missing metadata SHALL fail with a structured result
  before any editor mutation occurs
