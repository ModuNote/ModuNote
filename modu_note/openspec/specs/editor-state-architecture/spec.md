# editor-state-architecture Specification

## Purpose
TBD - created by archiving change add-editor-state-architecture. Update Purpose after archive.
## Requirements
### Requirement: Session-owned editor state root snapshot and projection adapters
The system SHALL treat each workspace editor session as owning one
authoritative `EditorState` root snapshot through the editor controller, while
shell widgets observe controller-provided projections or adapters instead of
mutating scattered controller fields directly. Ink editing SHALL use
`InkEditorState` as a concrete subtype of that root contract.

#### Scenario: Create an editor session
- **WHEN** the workspace creates a new editor session
- **THEN** the host SHALL create one controller-owned `EditorState` snapshot for
  that session
- **AND** the controller SHALL remain the authoritative owner of that state for
  the lifetime of the session
- **AND** runtime, widgets, and helpers SHALL observe or request mutations
  through controller-owned surfaces rather than becoming alternate state owners

#### Scenario: Preserve shell compatibility during migration
- **WHEN** the editor state architecture moves behind the controller
- **THEN** existing shell-facing controller methods and projection surfaces
  SHALL remain available as compatibility adapters for the migration window
- **AND** those adapter signatures SHALL remain stable until an explicit
  deprecation path is introduced
- **AND** widgets SHALL continue reading derived projections instead of owning
  document, selection, or interaction state directly

#### Scenario: Derive projection adapters from authoritative state
- **WHEN** the shell needs a toolbar model, HUD state, canvas invalidation
  signal, or similar projection
- **THEN** the controller SHALL derive that projection from the committed
  authoritative state or committed interaction context
- **AND** the projection adapter SHALL NOT become an independent state owner

#### Scenario: Narrow to ink-specific state only inside ink-specific behavior
- **WHEN** shared state-management logic stores, passes, or commits editor state
- **THEN** it SHALL use the `EditorState` root contract rather than requiring an
  ink-specific state type everywhere
- **AND** ink-specific mutation logic MAY narrow to `InkEditorState` only where
  stroke, page, or brush semantics are required

### Requirement: Partition editor state and commit ledger by durability and lifecycle
The system SHALL partition the authoritative editor state into durable
`EditorDocumentState`, session-scoped `EditorSessionState`, and transient
`EditorInteractionState`, and it SHALL commit revision and history metadata
atomically with that state through a controller-owned `EditorCommitLedger`.
Ink editing SHALL provide `InkDocumentState`, `InkSessionState`,
`InkInteractionState`, and `InkEditorCommitLedger` as concrete implementations
of those broader contracts.

#### Scenario: Keep pen preview transient until commit
- **WHEN** the user is actively drawing and new pen samples arrive
- **THEN** the in-progress stroke buffer and preview geometry SHALL live in the
  interaction partition
- **AND** the durable document partition SHALL remain unchanged until a commit
  command succeeds

#### Scenario: Advance revision and history together with committed state
- **WHEN** a command successfully commits a durable mutation
- **THEN** the next current editor state and the commit ledger SHALL advance as
  one atomic transition
- **AND** revision, undo or redo bookkeeping, and authoritative dedupe metadata
  SHALL NOT diverge from the committed editor state snapshot

#### Scenario: Replace or reshape document state without stale ledger entries
- **WHEN** a restore, load, page-identity change, or other document-replacing
  command installs a structurally incompatible document snapshot
- **THEN** the controller SHALL atomically drop, remap, or re-epoch history and
  authoritative dedupe entries that no longer refer to the committed document
- **AND** undo, redo, and authoritative replay state SHALL NOT retain pointers
  to pages, strokes, or revisions outside the new current document

#### Scenario: Start a new authoritative dedupe epoch on full document replacement by default
- **WHEN** a restore or load operation replaces the committed document with a
  new authoritative document snapshot
- **THEN** the controller SHALL start a new authoritative dedupe epoch by
  default unless the ingress explicitly supplies a safe remapping contract
- **AND** incompatible undo or redo entries SHALL be dropped rather than
  implicitly preserved across the document boundary

### Requirement: Serialize transactional mutations through current and pending state
The system SHALL process transactional editor mutations through a pending-state
draft of the `EditorState` root contract that becomes the next current editor
state only after the mutation and all required transforms complete
successfully.

#### Scenario: Commit one command as one state transition
- **WHEN** the controller executes a stroke, erase, selection, tool, page,
  restore, or authoritative-replay command
- **THEN** the controller SHALL derive a pending draft from the current state
  and current commit ledger
- **AND** the controller SHALL apply the core mutation and required transforms
  to that draft
- **AND** the controller SHALL publish the resulting state only after the new
  current state and ledger commit successfully

#### Scenario: Hide pending changes from observers
- **WHEN** a command is still applying mutations or transforms inside a pending
  draft
- **THEN** widgets, runtime listeners, and other observers SHALL NOT observe
  that incomplete draft as authoritative current state
- **AND** failed or rejected mutations SHALL discard the pending draft without
  partially updating the current state snapshot

### Requirement: Preserve structural sharing and identity-stable unchanged partitions
The system SHALL preserve structural sharing across committed state transitions
so unchanged partitions retain identity and projection invalidation can remain
bounded to changed partitions.

#### Scenario: Reuse unchanged partitions across commits
- **WHEN** a command commits a state transition that changes only one editor
  partition or sub-tree
- **THEN** unrelated committed partitions SHALL retain their previous identity
  whenever their semantic contents are unchanged
- **AND** the implementation SHALL NOT require whole-state deep copies as the
  default commit strategy

#### Scenario: Invalidate projections by identity of changed partitions
- **WHEN** the controller derives shell projections from committed editor state
- **THEN** projection adapters SHALL use identity-stable unchanged partitions as
  the primary invalidation signal
- **AND** unchanged committed partitions SHALL NOT force full projection
  recomputation by default

### Requirement: Separate realtime, transaction, post-commit, and deferred lanes
The system SHALL keep high-frequency realtime interaction work, transactional
commits, post-commit runtime delivery, and deferred recorder consumers in
distinct controller-owned lanes with deterministic ordering.

#### Scenario: Run pen sampling on the realtime lane
- **WHEN** the user produces `penDown`, `penMove`, or `penCancel` input
- **THEN** the controller SHALL process that sampling on a realtime interaction
  lane that updates preview state and recorder data without requiring a durable
  document commit per sample

#### Scenario: Run slow consumers off the hot path
- **WHEN** replay, diagnostics, recognition, or other slow consumers need raw
  pen data
- **THEN** the controller SHALL expose that work through a deferred consumer
  lane that reads recorder ranges after capture
- **AND** those consumers SHALL NOT need to subscribe to every sample as a
  public committed event
- **AND** recorder-backed deferred consumption SHALL be the default contract for
  slow consumers rather than sample-by-sample runtime fan-out

#### Scenario: Run runtime delivery on the post-commit lane
- **WHEN** a transactional command commits a new authoritative state
- **THEN** runtime dispatch, public delivery, and listener notifications SHALL
  run only after the commit has completed on the post-commit lane
- **AND** post-commit work SHALL observe the committed state snapshot rather
  than an in-progress draft

### Requirement: Normalize authoritative and restore inputs before mutation
The system SHALL validate and normalize authoritative replay, restore, or future
sync inputs before they become `EditorCommand` mutations so malformed or
duplicate external payloads cannot partially mutate authoritative editor state.

#### Scenario: Accept a valid authoritative envelope
- **WHEN** an external replay or restore envelope passes validation
- **THEN** the controller SHALL normalize it into the same command-oriented
  mutation path used by local editor actions
- **AND** the resulting state transition SHALL preserve update provenance such
  as authoritative replay or restore tags

#### Scenario: Require provenance and target binding for authoritative envelopes
- **WHEN** an external authoritative envelope targets the editor session
- **THEN** validation SHALL confirm that the envelope is bound to the expected
  document or session identity before mutation begins
- **AND** envelopes with missing or mismatched provenance or target binding
  SHALL be rejected before they can mutate current state

#### Scenario: Validate and migrate versioned restore payloads
- **WHEN** a restore or import payload arrives from serialized storage
- **THEN** the payload SHALL carry a supported schema or format version
- **AND** the authoritative ingress SHALL either apply an explicit migration to
  the pending draft shape or reject the payload with a typed outcome
- **AND** unknown or unsupported versions SHALL NOT be adopted as current state

#### Scenario: Decode serialized restore payloads before the typed load path
- **WHEN** serialized restore or import data crosses into the editor from
  storage or import adapters
- **THEN** a controller-owned restore/import ingress SHALL decode and validate
  that raw payload before it produces an adoptable in-memory document for the
  typed load path
- **AND** callers that already provide a validated in-memory document MAY keep
  using the typed load path without re-decoding raw serialized payloads

#### Scenario: Reject malformed nested restore payload members
- **WHEN** the controller-owned serialized restore or import ingress receives a
  payload that passes top-level version checks but contains malformed nested
  members such as invalid enum values, malformed nested maps or lists, or wrong
  primitive field types
- **THEN** that ingress SHALL convert the decode failure into a typed rejection
  outcome before the controller adopts the restored state
- **AND** the rejection SHALL preserve a stable rejection reason consistent
  with rejected authoritative work
- **AND** the controller or runtime SHALL emit a structured rejection
  diagnostic consistent with existing rejected-envelope diagnostics
- **AND** the restore entry point SHALL NOT surface that malformed payload as
  an uncaught exception

#### Scenario: Apply bulk restore or replay without per-event projection churn
- **WHEN** a validated restore snapshot or replay batch contains many durable
  changes
- **THEN** the controller MAY ingest that batch through one authoritative
  transaction boundary with one projection flush and one post-commit delivery
  boundary
- **AND** the batch path SHALL preserve rejection, provenance, and ledger
  semantics equivalent to the single-command path

#### Scenario: Reject an invalid or duplicate authoritative envelope
- **WHEN** an external envelope is malformed, duplicate, stale, or unsupported
- **THEN** the controller SHALL reject it before opening or committing a durable
  state transition
- **AND** the caller SHALL receive a typed rejection outcome
- **AND** the default public event channel SHALL NOT emit a fake committed
  mutation for that rejected envelope

### Requirement: Support bounded recorder-backed deferred consumption
The system SHALL keep high-frequency pen sampling on a recorder-backed
interaction path and SHALL allow slow consumers to process recorded ranges by a
monotonic cursor contract instead of depending on sample-level public fan-out.

#### Scenario: Record pen samples without default public churn
- **WHEN** the user moves the pen while a stroke is in progress
- **THEN** the controller SHALL append those samples to a session-local
  recorder boundary associated with the active interaction
- **AND** the interaction partition SHALL update preview state as needed
- **AND** the default public event channel SHALL NOT be required to emit a
  public committed-mutation event for every sample

#### Scenario: Limit sample-level runtime delivery to explicit diagnostics use
- **WHEN** sample-level raw traces remain available on runtime-facing surfaces
- **THEN** those traces SHALL be treated as an explicit diagnostics or debug
  boundary rather than the default slow-consumer integration contract
- **AND** replay, recognition, and other slow consumers SHALL use recorder
  range reads unless a later capability explicitly broadens that contract

#### Scenario: Consume recorded samples by cursor with overflow awareness
- **WHEN** a replay, diagnostics, recognition, or background-analysis consumer
  requests recent pen input after a prior cursor checkpoint
- **THEN** the controller SHALL return recorded samples together with the next
  cursor or equivalent checkpoint
- **AND** the recorder SHALL surface overflow or gap metadata when bounded
  retention has dropped earlier samples
- **AND** the consumer SHALL not need to block live preview rendering to obtain
  those samples

### Requirement: Reject reentrant or late transactional work
The system SHALL allow only one transactional mutation in flight at a time and
SHALL reject late or reentrant commands when the controller is mutating,
dispatching, or disposed.

#### Scenario: Reject a nested transactional mutation
- **WHEN** a command attempts to run while another transaction is already
  mutating or dispatching
- **THEN** the controller SHALL reject the new request with a typed busy outcome
- **AND** the in-flight transaction SHALL remain the only authoritative
  mutation in progress

#### Scenario: Reject work after the session closes
- **WHEN** an explicit session-close or dispose request moves the controller
  into a closing lifecycle boundary and the controller then enters a closed or
  disposed lifecycle state
- **THEN** active interaction state SHALL be cancelled or released according to
  controller teardown rules
- **AND** future commands SHALL be rejected with typed closed or disposed
  outcomes instead of mutating disposed state

#### Scenario: Terminate deferred consumers on session close
- **WHEN** the controller disposes while deferred consumers still hold recorder
  cursors or checkpoints
- **THEN** the recorder SHALL surface a terminal indicator, closed boundary, or
  gap on the next deferred read
- **AND** those consumers SHALL NOT continue reading disposed recorder state

### Requirement: Emit structured diagnostics without leaking content-rich payloads
The system SHALL emit structured diagnostics for rejected or failed editor work
while keeping default runtime logging and public diagnostics free of full
handwritten payloads and raw point traces.

#### Scenario: Emit a structured rejection diagnostic
- **WHEN** a command or authoritative envelope is rejected before commit
- **THEN** the controller or runtime SHALL emit an internal diagnostic or
  structured log record containing stable correlation metadata such as session,
  revision, command or event identity, and rejection reason
- **AND** operators SHALL NOT need to infer a rejection solely from the absence
  of a committed public event

#### Scenario: Redact content-rich payloads from default logs
- **WHEN** runtime logging or diagnostics format public events, internal
  signals, or realtime traces by default
- **THEN** those logs SHALL summarize metadata rather than dumping full stroke
  payloads, raw coordinates, or stylus telemetry
- **AND** any content-level diagnostic mode SHALL require an explicit opt-in
  boundary rather than being the default logging behavior

### Requirement: Explicit session host lifetime contract during migration
The system SHALL make the editor session lifetime contract explicit while the
screen and application-layer session host boundaries are
still migrating.

#### Scenario: Replace a session host in a mounted screen
- **WHEN** a presentation widget consumes an injected
  `WorkspaceSessionHandle` from an application-layer host
- **THEN** it SHALL either support replacing those objects safely during widget
  updates or document that the widget is session-immutable and must be remounted
  with a new identity to change the session
- **AND** the widget SHALL NOT silently keep routing work to stale session
  objects after the host published a replacement handle
- **AND** the widget MAY live under a workbench-layer folder while the session
  implementation itself remains under `editor_core/session/`

#### Scenario: Route the active workspace session through a bloc host
- **WHEN** the app adopts a bloc-based application host for the blank-note
  workspace
- **THEN** that host SHALL create, expose, replace, and dispose the active
  `WorkspaceSessionHandle` for the session
- **AND** presentation widgets SHALL consume the current session from the host
  state instead of creating default session objects during ordinary builds
- **AND** the active session implementation SHALL remain part of the editor
  core rather than moving into the workbench bloc module
- **AND** incidental widget rebuilds SHALL NOT recreate the active editor
  session

#### Scenario: Preserve caller ownership for borrowed session handles
- **WHEN** the bloc host publishes a `WorkspaceSessionHandle` that was supplied
  by an external caller instead of created by its own factory
- **THEN** the host SHALL treat that handle as caller-owned
- **AND** disposal responsibility SHALL remain with the external caller unless a
  later capability explicitly transfers ownership

