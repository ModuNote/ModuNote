## ADDED Requirements
### Requirement: Script runtime boundary containment
The system SHALL place script runtime UI, lifecycle orchestration, JSON-RPC
transport, and interpreter host adapters under workbench-owned runtime
boundaries without introducing dependencies from `editor_core/` or
`contributions/` into runtime implementations.

#### Scenario: Add workbench runtime modules
- **WHEN** the project adds Python or JavaScript script runtime support
- **THEN** runtime controller, state, service, host adapter, and JSON-RPC client
  code SHALL live under a workbench runtime boundary such as
  `lib/workbench/runtime/`
- **AND** runtime console widgets MAY live under workbench workspace widgets or
  a workbench runtime widget folder
- **AND** `editor_core/` SHALL NOT import runtime host, JSON-RPC, process,
  Python, or JavaScript implementation packages

#### Scenario: Keep contribution descriptors runtime-agnostic
- **WHEN** a contribution descriptor describes the runtime console panel
- **THEN** it SHALL expose only stable identity, metadata, ordering, and
  placement hints
- **AND** it SHALL NOT import Python, JavaScript, process, socket, JSON-RPC, or
  embedded runtime implementation packages

#### Scenario: Guard runtime dependency direction
- **WHEN** architecture or analyzer tests run after runtime support is added
- **THEN** they SHALL reject runtime implementation imports from
  `editor_core/`, contribution descriptors, and public layout contracts
- **AND** they SHALL allow workbench runtime code to depend on typed
  contribution descriptors only through workbench-owned orchestration
