## MODIFIED Requirements

### Requirement: Session-owned editor state root snapshot and projection adapters
The system SHALL treat each workspace editor session as owning one
authoritative `EditorState` root snapshot through a session host surface such
as a controller, facade, or equivalent session-owned coordinator, while shell
widgets observe host-provided projections or adapters instead of mutating
scattered state directly. Ink editing SHALL use `InkEditorState` as a concrete
subtype of that root contract.

#### Scenario: Create an editor session
- **WHEN** the workspace creates a new editor session
- **THEN** the host SHALL create one session-owned authoritative `EditorState`
  snapshot for that session
- **AND** that host surface SHALL remain the authoritative owner of that state
  for the lifetime of the session
- **AND** runtime, widgets, input helpers, and application coordinators SHALL
  observe or request mutations through host-owned surfaces rather than becoming
  alternate state owners

#### Scenario: Preserve shell compatibility during migration
- **WHEN** the editor state architecture moves from a controller-heavy
  implementation toward a layered host, input, and editor-core structure
- **THEN** existing shell-facing controller methods and projection surfaces MAY
  remain available as compatibility adapters for the migration window
- **AND** those compatibility adapters SHALL continue deriving their values
  from the authoritative committed state instead of becoming independent state
  owners
- **AND** widgets SHALL continue reading derived projections instead of owning
  document, selection, or interaction state directly

#### Scenario: Derive projection adapters from authoritative state
- **WHEN** the shell needs a toolbar model, HUD state, canvas invalidation
  signal, or similar projection
- **THEN** the session host SHALL derive that projection from the committed
  authoritative state or committed interaction context
- **AND** the projection adapter SHALL NOT become an independent state owner

#### Scenario: Narrow to ink-specific state only inside ink-specific behavior
- **WHEN** shared state-management logic stores, passes, or commits editor state
- **THEN** it SHALL use the `EditorState` root contract rather than requiring an
  ink-specific state type everywhere
- **AND** ink-specific mutation logic MAY narrow to `InkEditorState` only where
  stroke, page, or brush semantics are required
