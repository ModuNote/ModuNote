## MODIFIED Requirements

### Requirement: Command-centered editor mutation pipeline
The system SHALL route editor state changes through session-owned mutation
lanes so presentation input entrypoints, realtime input processing,
transactional commands, post-commit runtime delivery, and deferred consumers
remain distinct while durable mutations still share one `EditorCommand`
oriented commit path. Ink editing SHALL use `InkEditorCommand` as a concrete
command subtype where ink-specific semantics are required.

#### Scenario: Drive the same durable mutation from multiple shells
- **WHEN** a toolbar, command palette, gesture boundary, application
  coordinator, or future extension host triggers the same durable editor action
- **THEN** each surface SHALL invoke the same core command or mutation entry
  point
- **AND** the resulting document state, internal signals, public events, and
  commit-ledger effects SHALL be derived from the same core logic rather than
  separate shell-specific code paths

#### Scenario: Keep realtime interaction off the transactional hot path
- **WHEN** high-frequency pen sampling, touch gestures, or viewport gestures
  occur during an active interaction
- **THEN** the editor SHALL process preview, gesture interpretation, and
  recorder updates on a dedicated realtime input path
- **AND** it SHALL NOT require a durable document commit or public committed
  event for every sample
- **AND** app/application state surfaces SHALL observe only coarse-grained
  command results, snapshots, or lifecycle boundaries rather than raw samples

#### Scenario: Emit events only after a transaction commits
- **WHEN** an editor command changes the authoritative editor state
- **THEN** the editor SHALL commit the new current state and commit ledger
  before submitting the corresponding event outputs to the runtime
- **AND** listeners SHALL observe the new state as the authoritative result of
  the event rather than an event that races ahead of state mutation
- **AND** observers SHALL not see an incomplete pending draft as if it were the
  committed editor state

#### Scenario: Reject a stale, invalid, or reentrant mutation request
- **WHEN** a command references a missing page, unknown preset, stale revision,
  duplicate authoritative event, malformed restore payload, or attempts to run
  while another transaction is already mutating or dispatching
- **THEN** the editor SHALL reject the request before any durable state
  mutation is committed
- **AND** the mutation entry point SHALL surface a typed rejection outcome to
  the caller
- **AND** the default public domain event channel SHALL NOT emit a committed
  mutation event for the rejected request

#### Scenario: Prevent extensions from publishing fake committed mutations
- **WHEN** an extension, shell helper, or external adapter observes editor
  events through the runtime
- **THEN** that consumer SHALL remain an observer of the shared mutation
  pipeline rather than a side channel that publishes committed editor mutations
  independently
- **AND** any new durable editor mutation requested by that consumer SHALL
  still go back through a core command entry point
- **AND** frame publication or equivalent runtime dispatch entry points SHALL
  remain hidden behind a session-owned editor-core or application bridge

#### Scenario: Finalize transforms before runtime delivery
- **WHEN** a command requires derived updates such as stroke coalescing,
  smoothing, dirty-region recalculation, history merge, selection transfer, or
  projection invalidation
- **THEN** the editor SHALL complete those derived updates inside the same
  pending-state transaction before dispatching runtime outputs
- **AND** post-commit listeners SHALL react to the committed state instead of
  repairing the mutation after delivery

#### Scenario: Route deferred readers through recorder checkpoints
- **WHEN** diagnostics, replay, recognition, or future worker readers need raw
  pen data after capture
- **THEN** the editor SHALL expose those reads through recorder checkpoints or
  cursor ranges
- **AND** those consumers SHALL remain off the realtime sample-by-sample hot
  path

#### Scenario: Batch validated restore or replay work when the ingress provides it
- **WHEN** a restore, replay catch-up, or future sync adapter submits a large
  validated batch of durable mutations
- **THEN** the editor MAY process that batch through one bounded command
  transaction or equivalent batch boundary
- **AND** projection flushing and post-commit runtime delivery SHALL remain
  bounded to that batch boundary instead of requiring one shell flush per item
