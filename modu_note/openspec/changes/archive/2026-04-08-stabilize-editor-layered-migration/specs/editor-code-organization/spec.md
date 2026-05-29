## ADDED Requirements

### Requirement: Honest staged boundary contracts
The system SHALL describe first-stage migration shims and remaining extraction
work truthfully so completed checklists and architecture documents do not claim
that a boundary is finished while compatibility seams still remain in place.

#### Scenario: Record first-stage migration status
- **WHEN** the project keeps a compatibility shim such as a controller-backed
  input adapter, a widget-owned session host, or self-serializing domain types
- **THEN** the migration docs and task lists SHALL identify that seam as a
  first-stage or temporary boundary
- **AND** completed change checklists SHALL NOT claim final architectural
  alignment for that boundary until the shim is removed or formally accepted as
  long-term architecture

### Requirement: Library-neutral application planning
The system SHALL keep app/application planning library-neutral until the
project explicitly adopts a state-management library for that layer.

#### Scenario: Plan application-layer folders before library adoption
- **WHEN** the project documents future `app/application` folders or examples
- **THEN** it SHALL use neutral names such as hosts, coordinators, facades, or
  view models unless a concrete library has already been adopted
- **AND** the plan MAY mention `Bloc`, `Cubit`, `Riverpod`, or `Provider` as
  examples without hard-coding file names that require one of them
