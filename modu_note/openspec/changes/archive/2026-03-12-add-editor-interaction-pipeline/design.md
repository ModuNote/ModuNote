## Context

The current `ink-core` MVP already separates raw pointer capture, document
mutation, and public event publishing. That boundary is intentionally narrow:
only committed strokes, tool changes, and history operations produce public
events, while active stroke updates stay on an internal path.

The next milestone needs to expand from a blank-note drawing core into a
general editor interaction pipeline. The change spans multiple future
systems:

- richer editing tools such as highlighter, eraser, presets, and selection
- page and document lifecycle operations
- PDF background attachment and export boundaries
- extension and sync adapters that will consume a stable public event contract

The design must keep the hot drawing path lightweight while giving downstream
consumers enough semantic detail to react to meaningful editor mutations.

## Goals / Non-Goals

- Goals:
  - Preserve low-latency drawing by keeping raw samples off the default public
    channel
  - Route user-visible state changes through a shared mutation pipeline
  - Expose stable, versioned, serializable public events for editor
    mutations
  - Make future extension and sync adapters consumers of the same public
    contract instead of special cases
  - Allow tool growth without creating a separate event taxonomy per tool
- Non-Goals:
  - Implement the full feature set in this proposal
  - Introduce a production collaboration transport
  - Select a specific PDF viewer or persistence backend
  - Require that every high-frequency input sample becomes a public event

## Decisions

### Decision: Use three interaction channels

The editor interaction pipeline will classify outputs into:

- `raw input trace`: optional, off-by-default, useful for debugging, replay, or
  specialized sync strategies
- `internal signal`: high-frequency editor coordination for preview rendering,
  viewport state, hit testing, and other hot-path behavior
- `public domain event`: stable serialized mutations for extensions,
  persistence, and sync consumers

This extends the existing MVP split instead of replacing it.

When raw traces are enabled, they must remain bounded and opt-in so a replay or
diagnostics consumer cannot accidentally turn the default drawing path into an
unbounded sample stream for every public listener.

### Decision: Center the design on commands and mutation results

All user-visible changes should flow through core commands or mutation entry
points rather than being emitted directly from widgets. Each mutation path
should conceptually produce:

- next editor state
- internal signals
- public domain events

This keeps widget code thin and lets future shells, command palettes,
extensions, and sync adapters reuse the same mutation model.

Commands must also define rejected outcomes. Missing entities, stale revisions,
duplicate authoritative events, unsupported tool transitions, or invalid PDF
targets must fail before any durable mutation is committed. Rejections should
surface as typed command results or diagnostics for the caller rather than
masquerading as successful public document events.

### Decision: Keep public event names domain-oriented

Public events will describe committed domain changes rather than UI gestures or
per-tool custom verbs. For example:

- `stroke.committed` instead of `pen.strokeFinished`
- `stroke.erased` instead of `eraser.applied`
- `page.focused` instead of `tab.clicked`

Tool-specific differences belong in payload metadata such as `tool`,
`brushSnapshot`, `eraseMode`, or affected entity identifiers.

### Decision: Distinguish document-scoped and session-scoped public events

Not every public event represents durable document history. The pipeline will
differentiate:

- `document` scoped events for durable mutations such as stroke commit, erase,
  reorder, save, or PDF attachment
- `session` scoped events for editor-state changes such as tool selection,
  preset application, page focus, or opt-in stroke lifecycle observation

Document-scoped events are suitable for persistence logs and sync replay.
Session-scoped events remain serializable and observable for shells and
extensions, but they must not advance durable document revision or pretend to
be sync-ready history.

Session-scoped navigation events must still carry enough context to be
consumable as a stable contract. In particular, `page.focused` should expose
an explicit `selectionContext` payload even when the current selection is
empty, so future shells do not have to infer "nothing selected" from missing
fields.

### Decision: Enrich the public envelope with scope, revision, and identity metadata

The current MVP envelope already includes `eventName`, `eventVersion`,
`entityIds`, `occurredAt`, and `source`. The editor interaction pipeline
will plan for additional metadata:

- `eventId`
- `eventScope`
- `documentRevision` for durable document mutations
- `sequenceInMutation` when one committed mutation emits multiple public events
- `actorId`
- `sessionId`
- `causationId`
- `correlationId`

This is necessary for replay, deduplication, persistence logs, and future
collaboration integration. Document-scoped events must advance a monotonic
document revision only after the corresponding mutation commits. Session-scoped
events remain orderable for local observers but must not claim a document
revision they did not create.

### Decision: Make authoritative replay idempotent by event identity

Integration adapters that import already-authored editor mutations must not
mint a second authoritative core event identity. When a sync transport or other
adapter replays a core event:

- the editor must recognize duplicate `eventId` values for the same document as
  already applied and no-op them before mutation
- newly observed authoritative events keep their original `eventId`,
  actor/session metadata, and document revision when surfaced locally
- authoritative replay handlers must reject malformed structural payloads such
  as non-permutation page orders or missing durable targets before document
  state changes
- every durable core mutation family that the controller emits locally must
  have a matching authoritative replay path in the shared editor core for this
  milestone, including erase and selection transform workflows
- any delivery bookkeeping such as retries, acknowledgements, or remote cursor
  state belongs under `sync.*` or `extension.*`, not inside the core namespace

This keeps replay idempotent, gives integrations a stable deduplication key,
and prevents echo loops from becoming duplicate document mutations.

### Decision: Separate core namespaces from integration namespaces

Core editor mutations and integration-side bookkeeping should not share the
same namespace. Core events such as `stroke.*`, `page.*`, and `document.*`
represent editor truth. Integration events such as `sync.*` or `extension.*`
represent adapter activity around that truth.

This keeps the editor contract focused and prevents sync or extension concerns
from polluting the core taxonomy.

## Alternatives Considered

### Expose every input sample as a public event

Rejected because it would increase transport and listener churn on the hottest
path in the app and blur the distinction between editor internals and stable
domain mutations.

### Keep adding one-off public events directly in the controller

Rejected because it does not scale once tools, pages, documents, PDF, and
integration adapters all need consistent semantics and shared metadata.

### Use a tool-specific event taxonomy

Rejected because it fragments consumers across `pen.*`, `highlighter.*`,
`eraser.*`, and similar families when the real consumers care about domain
mutations such as committed strokes, erasures, selection changes, or saved
documents.

## Risks / Trade-offs

- More explicit metadata increases implementation effort.
  - Mitigation: add envelope metadata in stages while keeping backwards
    compatibility through `eventVersion`.
- Distinguishing `document` and `session` scope adds event taxonomy nuance for
  consumers.
  - Mitigation: keep the scope model small, document it in the envelope, and
    reserve durable replay rules for `document` scoped events only.
- A shared mutation pipeline can become over-engineered if it tries to solve
  every future integration upfront.
  - Mitigation: start with a minimal command result model and keep raw traces
    optional.
- Replay-safe imports require explicit duplicate detection and operator-visible
  failure modes.
  - Mitigation: key idempotency on stable event identity and reject duplicates
    before they reach document mutation code.
- Public event growth can become noisy if every UI action is exposed.
  - Mitigation: enforce the rule that public events reflect committed domain
    mutations or explicitly session-scoped editor state, not transient UI
    gestures.

## Migration Plan

1. Keep the existing `ink-core` MVP behavior intact.
2. Introduce the new interaction pipeline capability alongside the current
   controller and publisher seams.
3. Add typed command results and rejected outcomes before broadening the number
   of callers that can drive the editor core.
4. Expand event metadata incrementally, starting with `eventId`,
   `eventScope`, and `documentRevision` for durable mutations.
5. Add stroke lifecycle boundaries, tool changes, and history operations using
   the scoped envelope rules.
6. Add page, document, PDF, and integration events only once the corresponding
   commands exist in the editor.
7. Introduce replay-safe sync handling only after authoritative core event
   identities can round-trip through local publisher seams.

## Open Questions

- Whether raw trace replay should be a first-class persisted format or a debug
  facility only
