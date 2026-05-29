## ADDED Requirements

### Requirement: Extension TypeScript execution remains separate from the runtime console
The system SHALL treat npm/TypeScript extension authoring and HTML widget
execution as a separate extension-host concern rather than overloading the
existing runtime console execution state.

#### Scenario: Load prebuilt TypeScript widget output
- **WHEN** the extension host activates a TypeScript-authored extension package
  whose widget code has already been built to JavaScript and HTML assets
- **THEN** the host SHALL load the prebuilt widget assets through the extension
  HTML widget host
- **AND** it SHALL NOT create a runtime console execution record, output
  history entry, or active script execution for that widget load
- **AND** runtime console run, cancel, timeout, and output state SHALL remain
  scoped to user-initiated console execution

#### Scenario: Reserve future background extension execution
- **WHEN** a future proposal enables background extension JavaScript execution
  through JSON-RPC or another adapter
- **THEN** that execution SHALL use an extension-specific lifecycle and
  permission model
- **AND** it SHALL NOT reuse runtime console UI state as the source of truth for
  extension activation, command permissions, or widget bridge subscriptions
