## ADDED Requirements

### Requirement: Contribution-aware top-level layer directions
The system SHALL document and enforce `contributions/` as a workbench-facing
contract layer once workbench contribution registration is introduced, while
preserving the existing editor-core, workbench, and app dependency direction.

#### Scenario: Document top-level layer directions after contribution adoption
- **WHEN** the project documents the post-contribution source tree
- **THEN** it SHALL describe `app/`, `workbench/`, `contributions/`, and
  `editor_core/` as separate top-level boundaries
- **AND** `app/` MAY import `workbench/`
- **AND** `workbench/` MAY import `contributions/` and `editor_core/`
- **AND** `contributions/` SHALL NOT import `workbench/`, `app/`, script
  runtimes, or extension host implementations
- **AND** `editor_core/` SHALL NOT import `workbench/`, `app/`,
  `contributions/`, extensions, or runtime adapters

#### Scenario: Keep contribution command descriptors editor-agnostic
- **WHEN** a contribution defines a command descriptor for a workbench-visible
  action
- **THEN** the descriptor SHALL express a stable command identifier and
  metadata rather than importing editor controller, editor command, or bloc
  implementation types
- **AND** the workbench SHALL own translation from that contribution command
  identifier into `WorkspaceEvent` values or session-owned editor calls
- **AND** extension-provided contributions SHALL use the same editor-agnostic
  descriptor boundary if they are introduced later
