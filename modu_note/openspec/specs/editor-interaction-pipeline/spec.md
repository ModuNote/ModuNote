# editor-interaction-pipeline Specification

## Purpose
TBD - created by archiving change add-editor-interaction-pipeline. Update Purpose after archive.
## Requirements
### Requirement: Three-tier editor interaction channels
The system SHALL classify editor interaction outputs into raw input traces,
internal editor signals, and public domain events, and SHALL route those
outputs through a central editor event runtime so that high-frequency input
processing remains lightweight while downstream consumers can observe committed
editor mutations through a stable managed contract.

#### Scenario: Process a high-frequency stroke without default public sample churn
- **WHEN** the user draws a continuous stroke and raw pointer samples arrive at
  a high rate
- **THEN** the editor MAY record or expose those samples on a raw trace
  channel that is not the default public subscription surface
- **AND** the editor SHALL use internal signals for preview rendering and other
  hot-path coordination
- **AND** the default public event channel SHALL remain focused on committed
  domain mutations instead of per-sample updates

#### Scenario: Deliver channel output through the runtime
- **WHEN** a controller action produces raw traces, internal signals, or public
  events
- **THEN** the controller SHALL hand those outputs to the shared editor event
  runtime
- **AND** the runtime SHALL apply channel routing, logging policy, and
  subscriber filtering before delivery
- **AND** shells and future extensions SHALL observe those channels through the
  runtime rather than through widget-local broadcaster ownership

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
The system SHALL route editor state changes through controller-owned mutation
lanes so realtime interaction, transactional commands, post-commit runtime
delivery, and deferred consumers remain distinct while durable mutations still
share one `EditorCommand`-oriented commit path. Ink editing SHALL use
`InkEditorCommand` as a concrete command subtype where ink-specific semantics
are required.

#### Scenario: Drive the same durable mutation from multiple shells
- **WHEN** a toolbar, command palette, gesture boundary, or future extension
  host triggers the same durable editor action
- **THEN** each shell SHALL invoke the same core command or mutation entry
  point
- **AND** the resulting document state, internal signals, public events, and
  commit-ledger effects SHALL be derived from the same core logic rather than
  separate shell-specific code paths

#### Scenario: Keep realtime interaction off the transactional hot path
- **WHEN** high-frequency pen sampling occurs during an active stroke
- **THEN** the editor SHALL process preview and recorder updates on the realtime
  lane
- **AND** it SHALL NOT require a durable document commit or public committed
  event for every sample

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
  remain controller-private or hidden behind an observer-only runtime surface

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
The system SHALL model pen, highlighter, eraser, brush, preset, and tool-mode
interactions through shared mutation event names with tool-discriminating
payloads instead of creating separate public namespaces for each tool family.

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

#### Scenario: Restore retained brush state after switching tools
- **WHEN** the user changes brush settings for pen or highlighter, switches to
  a different tool, and later returns to the original stroke-capable tool
- **THEN** the editor SHALL restore the last retained brush snapshot for that
  tool family
- **AND** the session-scoped tool state contract SHALL expose the effective
  brush snapshot used after the tool switch
- **AND** restoring retained brush state SHALL not create a durable document
  mutation by itself

#### Scenario: Change the eraser mode
- **WHEN** the user switches the eraser mode between `segment` and `stroke`
- **THEN** the editor SHALL treat the mode change as session-scoped tool state
- **AND** the effective tool-state contract SHALL identify the active eraser
  mode without creating a separate public event family per eraser mode
- **AND** subsequent durable erase mutations SHALL report which eraser mode
  produced the mutation

### Requirement: Workbench mutation events for destructive and transform actions
The system SHALL expose erasing, selection, movement, transformation, and page
or document mutations as public domain events that describe the affected durable
objects and any replacement geometry generated by the edit rather than only the
transient UI gestures that led to them.

#### Scenario: Erase a committed stroke
- **WHEN** the user erases a committed stroke or stroke segment
- **THEN** the editor SHALL emit a public mutation event that identifies the
  affected stroke or object and the erase outcome
- **AND** the public event SHALL describe the resulting document change rather
  than only the eraser gesture

#### Scenario: Partially erase a committed stroke
- **WHEN** the user erases only a segment of a committed stroke
- **THEN** the durable erase mutation SHALL identify the original stroke, the
  applied `segment` erase mode, and the replacement stroke identifiers or
  equivalent durable geometry result
- **AND** the mutation SHALL remain undoable as one history entry
- **AND** integrations SHALL not need raw pointer samples to understand the
  resulting committed document state
- **AND** if the target stroke was unselected before the mutation, the core
  erase path SHALL leave the active selection set unchanged
- **AND** only when the erased stroke was already part of the active
  selection, the selection state SHALL transfer to the replacement committed
  strokes rather than being dropped silently

#### Scenario: Evaluate segment erase through a defaultable hit profile
- **WHEN** the editor executes a `segment` erase mutation
- **THEN** the core erase path SHALL resolve hit testing through an explicit or
  defaultable hit-profile contract rather than a caller-specific hard-coded
  radius
- **AND** the first milestone MAY use one default hit profile for all segment
  erase operations
- **AND** future eraser thickness or targeting adjustments SHALL not require a
  breaking redesign of the core destructive-edit command surface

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

### Requirement: Interaction-scoped input routing
The system SHALL route follow-up pointer events according to the interaction
session established at pointer-down time rather than the live toolbar state so
the active interaction can complete or cancel deterministically.

#### Scenario: Change tools during an active stroke
- **WHEN** a pointer sequence begins as a stroke-capable interaction and the
  user changes tools before the matching `up` or `cancel`
- **THEN** the editor SHALL apply one explicit policy for that active
  interaction, either canceling it immediately or preserving the original
  interaction mode until completion
- **AND** the editor SHALL NOT silently drop the matching follow-up events only
  because the toolbar selection changed

#### Scenario: Cancel an extracted pointer interaction
- **WHEN** the presentation layer forwards a `PointerCancelEvent` through the
  extracted input seam
- **THEN** the active interaction SHALL be cleaned up through the same
  interaction-scoped routing contract
- **AND** the editor SHALL NOT leave an orphaned active stroke or partial
  preview buffer behind

### Requirement: Policy-gated destructive and selection input
The system SHALL enforce explicit input policy checks for destructive and
selection interactions as well as for stroke creation so unsupported device
kinds cannot mutate the document through special-case adapter paths.

#### Scenario: Receive touch input while eraser or selection is active
- **WHEN** the current input policy classifies `touch` or `unknown` input as
  unsupported for the current MVP editor surface
- **AND** the active tool is `eraser` or `selection`
- **THEN** the input seam SHALL reject that interaction before it calls
  destructive or selection mutations
- **AND** the default public event channel SHALL NOT emit a committed mutation
  event for that rejected interaction

#### Scenario: Keep desktop and stylus inputs allowed where the policy permits
- **WHEN** the input policy allows a stylus, mouse, or trackpad interaction for
  the active editor tool
- **THEN** the input seam SHALL continue routing that interaction through the
  normal editor command or mutation path
- **AND** adding per-tool device gating SHALL NOT silently narrow allowed input
  kinds beyond the declared policy

### Requirement: Explicit staged canvas input scope
The system SHALL record the current non-pointer interaction scope explicitly
while the canvas remains in a staged migration state so known accessibility and
desktop-input gaps do not remain unowned.

#### Scenario: Keep the MVP canvas pointer or stylus only
- **WHEN** the current hardening pass does not make the canvas keyboard
  operable
- **THEN** the project docs and change tasks SHALL explicitly record that the
  canvas remains a pointer or stylus-first MVP surface for this stage
- **AND** the change SHALL NOT imply that keyboard or semantic canvas operation
  is already supported

#### Scenario: Defer desktop trackpad pan and zoom safely
- **WHEN** the current hardening pass keeps the extracted input seam limited to
  pointer-sample callbacks
- **THEN** the project docs and change tasks SHALL explicitly record whether
  desktop trackpad pan and zoom are deferred to a later gesture-pipeline change
- **AND** the current change SHALL NOT claim that the input seam is already the
  final contract for near-term viewport interactions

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
- **WHEN** a controller-owned authoritative replay ingress receives a replayed
  event that carries a non-permutation `pageOrder`, references a missing
  durable stroke target, contains invalid enum values, malformed nested maps or
  lists, or otherwise fails nested structural validation
- **THEN** the editor SHALL reject the replay before any durable or
  session-scoped mutation is committed
- **AND** the replay entry point SHALL surface a typed rejection outcome with a
  stable rejection reason to the caller
- **AND** the controller or runtime SHALL emit a structured rejection
  diagnostic consistent with existing rejected authoritative-envelope
  diagnostics
- **AND** malformed nested decode failures SHALL NOT escape as uncaught
  exceptions from the replay path
- **AND** the default public event channel SHALL NOT emit a committed core
  mutation event for that rejected replay

### Requirement: Editor viewport pan and zoom gestures
The system SHALL provide session-local viewport pan and zoom for the note
canvas so users can reposition and resize the visible page without changing
durable note content, page-local stroke coordinates, or page-level history.

#### Scenario: Pan the note viewport without mutating the document
- **WHEN** the user pans the visible note page with a touch gesture, trackpad
  scroll gesture, or mouse wheel gesture
- **THEN** the workspace SHALL update the visible viewport position
- **AND** the current note document SHALL keep the same pages, strokes,
  document revision, and undo/redo history
- **AND** the default public document mutation stream SHALL NOT emit a
  document-scoped committed mutation for the viewport movement

#### Scenario: Zoom the note viewport without changing stored ink geometry
- **WHEN** the user zooms the visible note page with a pinch gesture, trackpad
  scale gesture, or Ctrl/Cmd plus wheel or scroll gesture
- **THEN** the workspace SHALL update the visible viewport scale around the
  gesture focal point where the platform provides one
- **AND** previously committed strokes SHALL remain stored in page-local
  logical coordinates
- **AND** future committed strokes SHALL also be stored in page-local logical
  coordinates rather than transformed screen coordinates

#### Scenario: Keep stylus handwriting separate from viewport navigation
- **WHEN** the user draws with a stylus or inverted stylus while the viewport is
  panned or zoomed
- **THEN** the input seam SHALL convert the visible pointer position into
  page-local coordinates before routing it to the active editor tool
- **AND** the stroke, eraser, or selection interaction SHALL follow the same
  controller-owned mutation path used by the fixed-canvas workspace
- **AND** touch and trackpad viewport gestures SHALL NOT create committed ink
  strokes

#### Scenario: Ignore viewport gestures during an active editing interaction
- **WHEN** a stylus, inverted stylus, or allowed desktop pointer begins a stroke,
  eraser, or selection interaction
- **AND** touch, trackpad, wheel, or scale input arrives before that interaction
  completes or cancels
- **THEN** the workspace SHALL preserve the viewport transform for the active
  editing interaction
- **AND** the additional viewport input SHALL NOT pan or zoom the page
- **AND** the active editing interaction SHALL complete or cancel through the
  existing interaction-scoped input routing policy

#### Scenario: Support laptop touchpad navigation
- **WHEN** the app receives trackpad pan or scale input from a laptop touchpad
- **THEN** two-finger scroll-style input SHALL pan the visible page
- **AND** pinch-style scale input SHALL zoom the visible page
- **AND** this viewport handling SHALL NOT require the user to switch away from
  the active pen, highlighter, eraser, or selection tool

#### Scenario: Support mouse viewport fallbacks
- **WHEN** the app receives mouse wheel input over the editor viewport
- **THEN** plain wheel input SHALL pan the viewport vertically
- **AND** Shift plus wheel input SHALL pan the viewport horizontally where the
  platform exposes the modifier state
- **AND** Ctrl/Cmd plus wheel or scroll input SHALL zoom the viewport
- **AND** mouse pointer drawing SHALL remain governed by the existing MVP input
  policy for desktop pointer fallback

#### Scenario: Keep the transformed page recoverable
- **WHEN** viewport pan or zoom changes the visible page transform
- **THEN** the workspace SHALL clamp the scale within defined minimum and maximum
  bounds
- **AND** the workspace SHALL prevent the page from being panned completely out
  of the reachable viewport
- **AND** the workspace SHALL provide a user-reachable reset or fit-to-page
  action that restores a usable page view
- **AND** the reset or fit action SHALL NOT mutate the note document or page
  history

#### Scenario: Keep editor overlays aligned with the transformed viewport
- **WHEN** the viewport is panned or zoomed
- **AND** collaboration preview strokes, screenshot-region selection, or editor
  overlays are visible
- **THEN** those overlays SHALL remain visually aligned with the transformed note
  page
- **AND** overlay hit testing SHALL use the same viewport-to-page coordinate
  mapping as canvas input
- **AND** screenshot-region capture SHALL describe the selected visible editor
  region without exposing raw stroke objects or mutating the note document
