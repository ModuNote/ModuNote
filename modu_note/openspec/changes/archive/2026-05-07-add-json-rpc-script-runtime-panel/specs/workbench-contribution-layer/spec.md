## ADDED Requirements
### Requirement: Runtime console bottom-panel contribution
The system SHALL allow the first-party runtime console to be registered as a
workbench panel contribution with bottom-panel placement while keeping runtime
execution authority in workbench-owned services.

#### Scenario: Register the runtime console contribution
- **WHEN** the workbench registers first-party workspace contributions
- **THEN** it SHALL be able to register a runtime console panel contribution
  with a stable contribution identifier
- **AND** that descriptor SHALL use `bottomPanel` placement
- **AND** that descriptor SHALL NOT contain runtime process handles, embedded
  interpreter handles, JSON-RPC clients, or transport objects

#### Scenario: Invoke runtime actions from the panel
- **WHEN** the runtime console contribution renders run, cancel, or language
  selection controls
- **THEN** those controls SHALL route through a workbench-owned runtime
  controller or service
- **AND** they SHALL NOT mutate editor controller state directly
- **AND** rejected runtime actions SHALL preserve the active editor shell
  snapshot
