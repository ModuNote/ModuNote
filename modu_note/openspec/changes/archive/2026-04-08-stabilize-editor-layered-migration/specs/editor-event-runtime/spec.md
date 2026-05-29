## ADDED Requirements

### Requirement: Transactional managed component registration
The runtime SHALL treat managed component registration as an atomic lifecycle
operation so failed or late registration attempts cannot leave stale or
half-initialized registrations behind.

#### Scenario: Reject registration after runtime disposal
- **WHEN** a caller attempts to register a managed component after the session
  runtime has already been disposed
- **THEN** the runtime SHALL reject that registration without mutating the live
  registration set
- **AND** the runtime SHALL NOT return a live subscription that appears
  attached

#### Scenario: Roll back failed activation
- **WHEN** a managed component throws during `attach` or `activate`
- **THEN** the runtime SHALL treat the registration as failed
- **AND** it SHALL remove or avoid adding the corresponding registration before
  later dispatch frames run
- **AND** later dispatch SHALL NOT traverse that failed component as if it were
  active

### Requirement: Actionable and redacted runtime diagnostics
The runtime SHALL preserve actionable delivery diagnostics without exposing
stable event identifiers, payload-shape hints, or other correlatable metadata
by default in ordinary debug logs.

#### Scenario: Emit a default runtime failure log
- **WHEN** stream delivery or a managed component callback fails
- **THEN** the runtime SHALL emit a diagnostic that identifies the failing
  action and preserves actionable failure context such as the exception and
  usable stack-trace information
- **AND** the default diagnostic log SHALL omit stable event identifiers,
  document revisions, and payload-key lists unless an explicit verbose or
  structured diagnostic policy enables them

#### Scenario: Enable verbose diagnostics intentionally
- **WHEN** a host explicitly opts into deeper runtime diagnostics for local
  debugging or controlled support workflows
- **THEN** the runtime MAY include richer correlation or payload-shape details
  through that dedicated policy path
- **AND** the opt-in path SHALL remain explicit rather than the default log
  behavior for all sessions
