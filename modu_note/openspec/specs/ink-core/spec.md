# ink-core Specification

## Purpose
TBD - created by archiving change add-ink-core-mvp. Update Purpose after archive.
## Requirements
### Requirement: Blank note drawing workspace
The system SHALL provide a blank note workspace where the user can enter a new
page and draw on an empty canvas without requiring PDF content or network
connectivity.

#### Scenario: Open a blank note canvas
- **WHEN** the user chooses the blank note entry point from the app shell
- **THEN** the app opens a workspace containing an empty page canvas
- **AND** the workspace exposes MVP drawing controls for at least pen, undo,
  and redo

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

### Requirement: Storage-agnostic document contract
The system SHALL keep the ink-core MVP storage-agnostic by holding document
state in memory while defining a serializable document contract suitable for a
later local persistence adapter.

#### Scenario: Add local persistence after the MVP
- **WHEN** the app later introduces a local persistence backend
- **THEN** the backend can store and load the existing document payload without
  changing the editor core's domain concepts
- **AND** concrete disk I/O strategy remains outside the MVP scope

#### Scenario: Round-trip serialized document payloads in memory
- **WHEN** the team validates the MVP document contract without selecting a
  concrete storage backend
- **THEN** the document payload can be serialized and deserialized in memory
  without losing schema version, object identity, page ordering, logical
  coordinates, or brush snapshot data
- **AND** the validation does not require a production persistence adapter

### Requirement: Raw pointer input capture
The system SHALL collect raw pointer input for the active drawing tool and
convert it into a transient in-progress stroke buffer that preserves available
stylus metadata such as pressure, tilt, and orientation.

#### Scenario: Draw a continuous stroke
- **WHEN** the user presses on the blank canvas and moves the pointer
- **THEN** the app appends ordered points to the active stroke buffer
- **AND** each point stores the canvas position and any available pointer
  metadata
- **AND** the app remains functional on devices that do not provide advanced
  stylus fields

### Requirement: Deterministic input boundary behavior
The system SHALL define deterministic behavior for stylus, touch, multi-pointer,
and canceled input so that accidental or incomplete input does not become a
committed stroke.

#### Scenario: Handle canceled or secondary input while drawing
- **WHEN** a stroke is in progress and the app receives a canceled pointer or an
  unintended secondary contact
- **THEN** the active stroke buffer is either ignored or discarded according to
  the configured input policy
- **AND** canceled input is not committed into page history
- **AND** the app applies a documented stylus-versus-touch priority rule for the
  workspace

#### Scenario: Apply the MVP inking policy
- **WHEN** the workspace receives stylus, touch, and non-touch desktop input
- **THEN** stylus input may create ink strokes
- **AND** mouse-like non-touch desktop input may follow the configured fallback
  policy
- **AND** touch input does not create ink strokes in the MVP workspace
- **AND** touch-only devices are outside the supported device scope for this
  MVP milestone

### Requirement: Commit strokes into the document model
The system SHALL commit completed strokes into a durable document model that
separates document, page, and stroke objects, assigns stable identifiers and
object types to persisted objects, and versions the document schema.

#### Scenario: Finish a stroke
- **WHEN** the user completes a stroke input sequence
- **THEN** the active stroke is committed to the current page as a stroke object
- **AND** the current page belongs to a note document object
- **AND** the committed stroke receives a stable identifier distinct from
  transient pointer buffering state
- **AND** the note document exposes a schema version for persisted content

### Requirement: Persist logical page-space stroke data
The system SHALL store committed stroke data in page-local logical coordinates
with a brush style snapshot so that persisted notes are not tied to transient
viewport or input-buffer state.

#### Scenario: Persist a stroke for later reuse
- **WHEN** the app stores a committed stroke in the note document
- **THEN** the stored points use page-local logical coordinates rather than raw
  viewport coordinates
- **AND** the persisted stroke includes the brush style snapshot needed to
  redraw it later
- **AND** viewport state remains outside the persisted stroke payload

### Requirement: Separated internal signals and public core event emission
The system SHALL keep high-frequency editor internals separate from public
serializable domain events so that future external listeners can observe core
actions without coupling to Flutter widget callbacks, internal object
references, or hot-path sampling mechanics.

#### Scenario: Publish a committed editor action as a public domain event
- **WHEN** the user completes a stroke, changes the active tool, or triggers
  undo or redo
- **THEN** the editor core emits a public domain event describing the action
  and its affected document context
- **AND** the public event payload is serializable and suitable for later
  transport to an extension host or sync layer
- **AND** the public event envelope includes at least `eventName`,
  `eventVersion`, `entityIds`, `occurredAt`, and `source`
- **AND** the event contract does not expose framework-specific widget objects
  or callback closures

#### Scenario: Process high-frequency input without forcing public event churn
- **WHEN** the user is actively drawing and raw pointer samples arrive at a high
  rate
- **THEN** the editor core may use lower-overhead internal signals or buffers
  for active input processing
- **AND** the editor core is not required to emit a public transport-ready
  serializable event for every point sample
- **AND** public serializable events remain focused on stroke lifecycle,
  history, tool, and document mutation boundaries

#### Scenario: Round-trip public event payloads in memory
- **WHEN** the team validates the public event contract before building an
  extension host or sync adapter
- **THEN** representative public domain event payloads can be serialized and
  deserialized in memory without losing event identity, version, source, or
  affected entity references
- **AND** internal hot-path signals are not treated as part of that public
  serialization contract

### Requirement: Layered canvas rendering
The system SHALL render the drawing workspace using separated visual layers for
page background, committed strokes, active stroke, and lightweight overlays so
that high-frequency input updates do not require unrelated UI state changes.

#### Scenario: Update the active stroke during drawing
- **WHEN** the user is actively drawing on the canvas
- **THEN** the active stroke is rendered independently of already committed
  strokes
- **AND** surrounding tool UI state is not required to rebuild for each input
  sample

### Requirement: Page-level undo and redo
The system SHALL support page-level undo and redo for committed strokes in the
blank note workspace.

#### Scenario: Undo the latest stroke
- **WHEN** the user commits multiple strokes and triggers undo
- **THEN** the most recently committed stroke is removed from the current page
- **AND** redo can restore that stroke in its original order until a new stroke
  invalidates the redo branch

### Requirement: MVP scope boundary
The system SHALL keep the first ink-core milestone limited to local blank-note
drawing behavior and SHALL NOT require PDF import, collaboration sync,
extension execution, or additional brush modes beyond the base pen workflow to
satisfy the capability.

#### Scenario: Validate the first milestone
- **WHEN** the team reviews the ink-core MVP against its acceptance criteria
- **THEN** success is determined by blank-canvas drawing quality, committed
  stroke persistence, and basic history behavior
- **AND** unresolved PDF, collaboration, or extension work is treated as future
  scope rather than a blocker for this milestone
- **AND** highlighter, eraser, and preset workflows are treated as later
  changes unless they receive their own explicit requirements
- **AND** touch-only devices are treated as unsupported for this MVP milestone
- **AND** visual stroke quality is validated through logical tests plus manual
  verification rather than requiring pixel-perfect widget snapshot coverage

