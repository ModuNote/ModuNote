## MODIFIED Requirements
### Requirement: Core editor and app shell separation
The system SHALL organize the first handwriting milestone so durable document
state, session-scoped tool and selection state, transient interaction preview
state, and commit-ledger metadata live behind a core editor boundary rather
than being encoded directly in app shell widgets.

#### Scenario: Add a new shell surface later
- **WHEN** the app adds a new toolbar, command palette, overlay, or extension-
  facing surface after the MVP
- **THEN** the new surface can drive the existing editor core through stable
  controller-facing interfaces
- **AND** the stroke engine and persisted document model do not require a
  redesign just because the shell surface changed
- **AND** the shell surface interacts with controller-owned state projections
  and command entry points rather than mutating editor internals directly

#### Scenario: Render an active preview without mutating the document
- **WHEN** the user draws or drags on the canvas before a durable mutation
  commits
- **THEN** the workspace SHALL render the active preview from editor-owned
  interaction state
- **AND** the durable document model SHALL remain unchanged until the
  responsible editor command commits

#### Scenario: Keep shell projections stable during the state refactor
- **WHEN** the editor internals move behind a new controller-owned state
  architecture
- **THEN** the shell SHALL continue consuming controller-provided projections or
  listenables rather than reintroducing widget-local state owners
- **AND** the refactor SHALL preserve a migration path for existing controller
  methods and projection surfaces

#### Scenario: Keep ink-specific state behind broader editor contracts
- **WHEN** the ink editor introduces concrete state, command, or ledger types
- **THEN** the controller core SHALL be able to manage those concerns through
  broader editor-root contracts
- **AND** ink-specific subclasses SHALL only be required in code paths that need
  handwriting-specific semantics
