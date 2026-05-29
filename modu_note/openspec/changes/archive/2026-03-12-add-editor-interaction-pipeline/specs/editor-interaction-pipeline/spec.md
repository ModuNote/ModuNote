## ADDED Requirements

### Requirement: Three-tier editor interaction channels
The system SHALL classify editor interaction outputs into raw input traces,
internal editor signals, and public domain events so that high-frequency input
processing remains lightweight while downstream consumers can observe committed
editor mutations through a stable contract.

#### Scenario: Process a high-frequency stroke without default public sample churn
- **WHEN** the user draws a continuous stroke and raw pointer samples arrive at
  a high rate
- **THEN** the editor MAY record or expose those samples on a raw trace
  channel that is not the default public subscription surface
- **AND** the editor SHALL use internal signals for preview rendering and other
  hot-path coordination
- **AND** the default public event channel SHALL remain focused on committed
  domain mutations instead of per-sample updates

#### Scenario: Enable raw traces for diagnostics or replay
- **WHEN** a host enables raw trace capture for diagnostics, replay, or
  specialized sync analysis
- **THEN** the raw trace channel SHALL remain opt-in and bounded by documented
  retention or sampling limits
- **AND** enabling raw traces SHALL not require default public event listeners
  to consume sample-level traffic
- **AND** raw trace publication SHALL not block committed public mutation
  delivery

#### Scenario: Expose committed editor mutations to external consumers
- **WHEN** an editor action commits a user-visible state change
- **THEN** the editor SHALL emit a public domain event describing the committed
  mutation
- **AND** that event SHALL be serializable and safe for extension, persistence,
  and sync consumers to observe without access to framework-specific widget
  objects

### Requirement: Command-centered editor mutation pipeline
The system SHALL route editor state changes through core command or mutation
entry points rather than allowing widgets, extensions, or sync adapters to
mutate editor state and emit public events independently.

#### Scenario: Drive the same mutation from multiple shells
- **WHEN** a toolbar, command palette, or future extension host triggers the
  same editor action
- **THEN** each shell SHALL invoke the same core command or mutation entry
  point
- **AND** the resulting document state, internal signals, and public events
  SHALL be derived from the same core logic rather than separate shell-specific
  code paths

#### Scenario: Emit events only after a mutation commits
- **WHEN** an editor command changes the editor state
- **THEN** the editor SHALL commit the state mutation before delivering the
  corresponding public event
- **AND** listeners SHALL observe the new state as the authoritative result of
  the event rather than an event that races ahead of state mutation

#### Scenario: Reject a stale or invalid mutation request
- **WHEN** a command references a missing page, unknown preset, stale revision,
  duplicate authoritative event, or other unsupported target
- **THEN** the editor SHALL reject the request before any durable state
  mutation is committed
- **AND** the mutation entry point SHALL surface a typed rejection outcome to
  the caller
- **AND** the default public domain event channel SHALL NOT emit a committed
  mutation event for the rejected request

### Requirement: Stroke lifecycle boundaries beyond the MVP commit event
The system SHALL represent stroke interaction boundaries explicitly on internal
signals and optional session-scoped lifecycle events so future consumers can
distinguish between stroke start, cancellation, and committed stroke creation
without depending on raw pointer sample streams.

#### Scenario: Start a supported stroke interaction
- **WHEN** the active tool and input policy allow a new stroke to begin
- **THEN** the editor SHALL mark the start of that stroke on an internal
  interaction path
- **AND** hosts that enable session-scoped lifecycle observation SHALL receive
  a public `stroke.started` event
- **AND** the event contract SHALL identify the source tool and target page
- **AND** the event SHALL be marked as `session` scoped rather than a durable
  document mutation

#### Scenario: Cancel an in-progress stroke
- **WHEN** an in-progress stroke is discarded because of cancellation, policy
  rejection, or other invalidation
- **THEN** the editor SHALL clear the active stroke buffer without committing it
  to the page history
- **AND** the editor SHALL expose a distinguishable cancellation boundary so
  consumers can tell a canceled stroke apart from a successfully committed one
- **AND** hosts that enable session-scoped lifecycle observation SHALL receive
  a `stroke.cancelled` event instead of a committed stroke mutation

### Requirement: Shared mutation events for tools and presets
The system SHALL model pen, highlighter, eraser, brush, and preset interactions
through shared mutation event names with tool-discriminating payloads instead of
creating separate public namespaces for each tool family.

#### Scenario: Apply a preset to the active tool
- **WHEN** the user applies a saved preset that changes brush characteristics
- **THEN** the editor SHALL emit a public event that identifies the preset and
  resulting brush snapshot
- **AND** the payload SHALL indicate which tool or brush mode the preset applies
  to
- **AND** the public contract SHALL not require a dedicated preset namespace per
  tool type
- **AND** the event SHALL be marked as `session` scoped unless the preset
  change also mutates durable document content

#### Scenario: Commit a highlighter stroke
- **WHEN** the user commits a stroke while the active tool is highlighter
- **THEN** the editor SHALL emit the same committed stroke mutation family used
  for pen workflows
- **AND** the payload SHALL identify the active tool and brush snapshot so
  consumers can interpret the stroke correctly

### Requirement: Workbench mutation events for destructive and transform actions
The system SHALL expose erasing, selection, movement, transformation, and page
or document mutations as public domain events that describe the affected durable
objects rather than only the transient UI gestures that led to them.

#### Scenario: Erase a committed stroke
- **WHEN** the user erases a committed stroke or stroke segment
- **THEN** the editor SHALL emit a public mutation event that identifies the
  affected stroke or object and the erase outcome
- **AND** the public event SHALL describe the resulting document change rather
  than only the eraser gesture

#### Scenario: Commit a selection transform
- **WHEN** the user finishes moving, deleting, or transforming a selected set
  of objects
- **THEN** the editor SHALL emit a public mutation event describing the
  affected object identifiers and resulting transform or deletion
- **AND** preview-only selection movement SHALL remain outside the default
  public mutation channel

### Requirement: Page, document, and PDF lifecycle events
The system SHALL expose committed page, document, and PDF editor boundaries and
distinguish durable structural mutations from session-scoped navigation state
so persistence, PDF overlay, and future classroom workflows can react to stable
editor lifecycle events.

#### Scenario: Commit a durable page structure mutation
- **WHEN** the user creates, deletes, or reorders a page
- **THEN** the editor SHALL emit a public page lifecycle or mutation event
- **AND** the event SHALL identify the affected page and its relevant ordering
  context
- **AND** the event SHALL be marked as `document` scoped

#### Scenario: Publish session-scoped page focus changes
- **WHEN** the user changes the active page without mutating durable page
  structure
- **THEN** hosts that enable session-scoped navigation observation SHALL
  receive a public page focus event
- **AND** the event SHALL identify the active page and selection context
- **AND** the payload SHALL include an explicit `selectionContext` object even
  when the current selection is empty
- **AND** the event SHALL be marked as `session` scoped rather than a durable
  document mutation

#### Scenario: Save a document successfully
- **WHEN** the editor successfully persists the current document state through a
  future save workflow
- **THEN** the editor SHALL emit a public `document.saved` lifecycle event
- **AND** the event SHALL reflect successful persistence rather than only a save
  button gesture
- **AND** the event SHALL be marked as `document` scoped

#### Scenario: Attach or export a PDF-backed page
- **WHEN** the user attaches a PDF page as editor background content or
  completes a PDF export action
- **THEN** the editor SHALL emit a public PDF lifecycle event identifying
  the relevant asset and page context
- **AND** viewer-only viewport changes such as zoom or pan SHALL not be forced
  onto the default public event channel
- **AND** viewer-only viewport changes that are published for local observers
  SHALL be marked as `session` scoped

### Requirement: Scoped and revisioned public event envelopes
The system SHALL evolve the public event contract to include stable identity,
scope, and ordering metadata suitable for persistence logs, extension adapters,
and future sync consumers.

#### Scenario: Emit a document-scoped revisioned event envelope
- **WHEN** the editor publishes a public durable mutation event
- **THEN** the envelope SHALL include a stable event identity, event version,
  and `document` event scope
- **AND** the envelope SHALL carry a monotonic `documentRevision`
- **AND** if one committed mutation emits multiple public events, the envelope
  SHALL include stable intra-mutation ordering metadata
- **AND** the envelope SHALL remain serializable for transport or storage

#### Scenario: Emit a session-scoped public event envelope
- **WHEN** the editor publishes a public event for tool state, page focus, or
  other non-durable session behavior
- **THEN** the envelope SHALL mark the event as `session` scoped
- **AND** the event SHALL remain serializable and observable for local shells
  or extensions
- **AND** the event SHALL NOT advance or masquerade as the durable
  `documentRevision`

#### Scenario: Attribute an event to an actor or session
- **WHEN** a future extension, command palette, or sync consumer emits or
  replays an editor event through the editor
- **THEN** the public envelope SHALL support actor and session metadata without
  changing the event family name
- **AND** the envelope SHALL preserve the distinction between event identity and
  the integration layer that delivered it
- **AND** the envelope SHALL support causation or correlation metadata so
  integrations can tie transport bookkeeping back to the underlying editor
  mutation without renaming the core event

### Requirement: Separate integration namespaces from core editor truth
The system SHALL keep core editor mutations in a stable editor namespace and
reserve separate public namespaces for integration-layer concerns such as sync
transport and extension execution.

#### Scenario: Apply a remote sync event to the editor
- **WHEN** a future sync adapter receives a remote stroke or document mutation
- **THEN** the adapter SHALL consume the core public editor event contract or
  corresponding commands to update editor state
- **AND** any adapter-side bookkeeping SHALL use a `sync.*` integration
  namespace rather than redefining the core mutation namespace

#### Scenario: Report extension command execution
- **WHEN** an extension invokes an editor command or observes an editor
  mutation
- **THEN** the editor SHALL preserve the original core mutation event name for
  the underlying document change
- **AND** any extension execution bookkeeping SHALL use an `extension.*`
  integration namespace distinct from the core editor event taxonomy

### Requirement: Replay-safe authoritative event import
The system SHALL allow integration adapters to replay authoritative core editor
events without double-applying durable mutations or minting conflicting core
event identities.

#### Scenario: Ignore a duplicate authoritative replay
- **WHEN** a sync or import adapter replays a core editor event whose `eventId`
  has already been applied to the relevant document
- **THEN** the editor SHALL reject or ignore the replay before any durable state
  mutation occurs
- **AND** the editor SHALL NOT emit a second committed core mutation event for
  that duplicate delivery

#### Scenario: Preserve authoritative metadata for a new replayed event
- **WHEN** a sync or import adapter applies a previously unseen authoritative
  core editor event from another actor or session
- **THEN** local consumers SHALL observe the original core `eventId`,
  actor/session metadata, and document revision for that mutation
- **AND** any local delivery bookkeeping, acknowledgement, or retry reporting
  SHALL remain in `sync.*` or other integration namespaces rather than a new
  core mutation family

#### Scenario: Replay locally emitted durable core mutations through the same contract
- **WHEN** a sync or import adapter replays a previously unseen authoritative
  `stroke.erased` or `selection.transformed` event
- **THEN** the editor SHALL apply that mutation through the shared core replay
  path rather than forcing the adapter to invent a different mutation contract
- **AND** local consumers SHALL observe the original core `eventId`,
  `documentRevision`, and actor or session metadata for the replayed mutation

#### Scenario: Reject malformed authoritative structural payloads
- **WHEN** a replayed authoritative event carries a non-permutation `pageOrder`,
  references a missing durable stroke target, or otherwise fails structural
  validation
- **THEN** the editor SHALL reject the replay before any durable state mutation
  is committed
- **AND** the replay entry point SHALL surface a typed rejection outcome to the
  caller
- **AND** the default public event channel SHALL NOT emit a committed core
  mutation event for that rejected replay
