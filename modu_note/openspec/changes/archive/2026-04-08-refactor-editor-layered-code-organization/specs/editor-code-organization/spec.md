## ADDED Requirements

### Requirement: Layered editor source organization
The system SHALL organize editor code so presentation or rendering concerns,
high-frequency input processing, authoritative editor-core mutation logic,
app/application orchestration, and external data or infrastructure concerns
remain in distinct source boundaries.

#### Scenario: Plan the editor feature layout
- **WHEN** the project defines or refactors the editor feature source tree
- **THEN** it SHALL provide distinct homes for presentation or rendering code,
  input pipeline code, editor-core domain or state code, app/application
  orchestration code, and data or infrastructure code
- **AND** the editor source layout SHALL NOT require one monolithic controller
  module to own all of those concerns permanently

### Requirement: Directional dependency boundaries across editor layers
The system SHALL preserve one-way dependency flow so rendering and
app/application layers can depend on editor-core surfaces, but editor-core and
input code do not depend on widget implementations or app-state library types.

#### Scenario: Add a new input interpreter
- **WHEN** the project adds or refactors pointer tracking, gesture
  disambiguation, or preview buffering code
- **THEN** that code SHALL depend on editor-core commands, state contracts, or
  policy surfaces rather than directly depending on Flutter widget trees,
  repositories, or app-state library types
- **AND** editor-core types SHALL remain usable without importing presentation
  widgets

### Requirement: Keep app-state libraries outside the drawing hot path
The system SHALL use app-state libraries only for app/application orchestration
and SHALL keep raw input sampling, preview updates, and realtime editor-core
coordination outside ordinary app-state event or rebuild flows.

#### Scenario: Introduce a workspace state manager
- **WHEN** the app adds a `Bloc`, `Cubit`, `Provider`, or `Riverpod` surface for
  workspace, document-session, save, or shell UI state
- **THEN** that surface SHALL consume coarse-grained editor snapshots, command
  results, or repository outputs rather than raw pointer samples
- **AND** realtime preview rendering SHALL remain driven by the input pipeline
  and editor-core boundaries instead of ordinary app-state rebuild loops
