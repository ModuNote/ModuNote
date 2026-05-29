## ADDED Requirements

### Requirement: Platform-Gated Process Runtime Availability
The system SHALL expose process-backed JSON-RPC script runtime execution only
on platforms where launching and supervising local subprocess runtime hosts is
supported.

#### Scenario: Disable process runtime on mobile
- **WHEN** the app runs on iPadOS, iOS, Android, or another platform that cannot
  launch local runtime host subprocesses
- **THEN** the workbench SHALL NOT attempt to start Python or JavaScript
  subprocess runtime hosts
- **AND** the runtime console contribution SHALL be hidden or rendered as a
  clearly unavailable surface
- **AND** no runtime UI action on that platform SHALL call the process-backed
  transport starter

#### Scenario: Keep desktop subprocess runtime available
- **WHEN** the app runs on a supported desktop platform with subprocess runtime
  execution enabled
- **THEN** the existing JSON-RPC runtime console MAY launch Python or JavaScript
  host processes through the workbench runtime adapter
- **AND** the adapter SHALL continue to enforce timeout, cancellation,
  diagnostics, and allowlisted environment behavior

#### Scenario: Report runtime unavailability honestly
- **WHEN** a user or contribution tries to access process-backed runtime
  execution on an unsupported platform
- **THEN** the system SHALL return or display a structured unavailable reason
- **AND** it SHALL NOT claim that code execution started
- **AND** editor state and extension widget sessions SHALL remain unchanged
