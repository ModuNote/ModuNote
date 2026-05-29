## Context
The repository research is aligned on one immediate milestone: a local
handwriting MVP that proves ModuNote can capture stylus-like input and render
strokes smoothly before PDF, collaboration, or plugin work begins. The current
application contains only a landing screen, so the first real capability must
establish both the ink pipeline and the domain model that later features will
reuse.

Relevant findings already documented in the repository:
- `기록/2주차/10_구현_우선순위_및_기술_선택_권고안.md`
  recommends `Listener + CustomPainter + stroke model + undo/redo`
- `기록/2주차/12_파생_Flutter_렌더링_성능_및_플랫폼브리지_심화.md`
  recommends separating active stroke buffering from committed document state
  and using layered painters
- `기록/2주차/20_파생_실행로드맵_수용기준_및_리스크_심화.md`
  sets the first gate as a blank canvas with natural pen input and basic
  undo/redo
- `README.md`
  defines the long-term product direction as a modular app with an event-driven
  extension system
- `기록/2주차/15_파생_GitHub_아키텍처_패턴_추출_심화.md`
  recommends splitting `core editor`, `app shell`, `extension host`, and `sync
  backend`
- `기록/2주차/14_파생_스크립트_샌드박스_권한모델_및_배포정책_심화.md`
  recommends capability-based `events.subscribe` with a logically separate host
  API bridge

External patterns reviewed before revising this proposal:
- `tldraw` separates persistent document records from session and presence state
  and includes schema-aware snapshots and migrations
- `Xournal/Xournal++` persists pages, layers, strokes, and brush attributes as
  document objects rather than keeping them tied to transient widget state
- Android stylus guidance treats canceled palm-like touches as rollback cases
  rather than committed input
- Apple Pencil and PencilKit expose rich per-point metadata and treat tool
  switching as a separate interaction from raw stroke capture

## Goals / Non-Goals
- Goals:
  - Deliver a blank-note drawing workspace inside the Flutter app
  - Define durable document and stroke types early enough for later PDF and
    collaboration work
  - Make the persisted stroke contract explicit enough to avoid a document-model
    rewrite when PDF or collaboration is added later
  - Keep the first milestone compatible with later local persistence adapters
    without forcing a storage choice into the core design yet
  - Ensure core actions can later be surfaced through an external subscription
    API without leaking Flutter widget internals
  - Fix a minimal public event contract early enough that future listeners can
    depend on a versioned envelope instead of ad hoc payloads
  - Preserve a performance-friendly boundary between canvas updates and app UI
  - Ship with unit and widget test coverage for logical handwriting flows, while
    leaving pixel-perfect stroke quality to manual verification
- Non-Goals:
  - On-disk persistence backend selection or storage engine adoption
  - PDF import/export
  - Network collaboration or replay protocols
  - Plugin APIs, manifests, or script execution
  - Advanced brush physics, vector editing, or full eraser semantics
  - Platform-specific Apple Pencil extensions beyond what Flutter already
    exposes in pointer events
  - Touch-only mobile or tablet inking support in this MVP milestone

## Decisions
- Decision: use a dedicated `ink-core` capability rather than bundling this
  into a general home-screen or note-shell spec.
  - Why: the behavior being introduced is a reusable domain capability that will
    later support blank notes, PDF overlay, and collaboration.

- Decision: define document state as `document -> page -> stroke` with stable
  identifiers.
  - Why: repository research repeatedly notes that later replay, export, and
    collaboration work depends on durable object identity instead of ad hoc
    arrays tied to a widget.

- Decision: keep the first milestone in-memory while requiring all persisted
  document payloads to remain serializable and storage-agnostic.
  - Why: the MVP needs fast iteration on the editor core first, but future local
    storage adapters such as SQLite, Isar, Hive, or JSON file persistence should
    be able to adopt the same document contract without reshaping the core.

- Decision: store persisted stroke points in page-local logical coordinates and
  version the document schema from the first milestone.
  - Why: the repository research and the external project survey both point to
    early separation between input coordinates, viewport state, and durable page
    coordinates, plus a schema contract that can survive later migrations.

- Decision: require persisted stroke objects to capture object type and brush
  style snapshot separately from transient input buffering state.
  - Why: later export, undo/redo, and collaboration need stable stroke payloads,
    not just a replay of whatever the active input buffer happened to contain.

- Decision: separate transient active input state from committed document state.
  - Why: the performance research shows that active input updates occur at a
    much higher frequency than surrounding UI state, and combining them risks
    unnecessary rebuilds and frame drops.

- Decision: define a stylus-first input boundary with explicit fallback and
  cancellation behavior.
  - Why: input hardware is inconsistent across devices, and the MVP still needs
    deterministic behavior for canceled touches, missing metadata, and
    accidental secondary contact.

- Decision: use a strict inking policy for the MVP where stylus input, and
  mouse input on non-touch platforms, may create strokes while touch input does
  not create ink.
  - Why: this reduces palm-like accidental input ambiguity now and preserves
    touch for future navigation gestures such as pan and zoom.

- Decision: treat touch-only devices as unsupported for the ink-core MVP.
  - Why: the first milestone is explicitly optimizing for stylus-quality input.
    Declaring touch-only hardware out of scope avoids ambiguous fallback
    behavior during implementation, QA, and demo validation.

- Decision: separate `core editor` behavior from `app shell` concerns even in
  the first milestone.
  - Why: repository research consistently recommends keeping stroke engine,
    document model, and tool state in the core while leaving extension loading,
    collaboration, and product-specific shell features outside that boundary.

- Decision: model editor notifications as structured serializable domain events
  emitted from the core boundary, even though external subscriptions are not yet
  part of the MVP.
  - Why: later extension hosts and sync layers will need to observe document and
    tool changes, and a serializable event seam avoids exposing Flutter widget
    state or forcing a rewrite when `events.subscribe` is introduced.

- Decision: separate internal hot-path editor signals from the public
  serializable domain event contract.
  - Why: active pointer sampling is performance-sensitive, while future
    listeners need a stable observable contract. Treating both as the same
    channel would either leak internals or create unnecessary allocation
    pressure on the hottest path.

- Decision: require the public event envelope to expose at least `eventName`,
  `eventVersion`, `entityIds`, `occurredAt`, and `source`.
  - Why: future extension, sync, and audit-style consumers need stable event
    metadata to filter, version, and replay core actions without depending on
    implementation-specific payload shapes.

- Decision: keep high-frequency pointer sampling off the serializable event bus
  by default.
  - Why: raw pointer moves can arrive at very high rates, and allocating
    transport-ready event payloads for every sample would create avoidable
    garbage collection pressure on the hottest rendering path.

- Decision: keep event categories explicit and domain-oriented rather than
  leaking raw UI callbacks.
  - Why: future listeners should subscribe to stable concepts such as stroke
    lifecycle, document mutation, history changes, and tool changes instead of
    framework-specific widget notifications.

- Decision: specify layered rendering as `background`, `committed strokes`,
  `active stroke`, and `overlay`.
  - Why: this matches the documented recommendation for repaint isolation and
    provides clean seams for later selection, hover, and PDF overlay work.

- Decision: treat undo and redo as page-level stroke history for the MVP.
  - Why: this is the smallest useful history model and avoids prematurely
    designing fine-grained editing commands before the base stroke model is
    proven.

- Decision: keep this change limited to a pen-first milestone and defer
  highlighter, eraser, and preset workflows to later changes.
  - Why: the repository roadmap places those tools after the first drawing gate,
    and keeping them out of this change preserves a crisp MVP acceptance bar.

## Risks / Trade-offs
- Pressure, tilt, and orientation values vary by device.
  - Mitigation: the spec should require preserving available metadata while
    remaining functional when fields are absent or defaulted.

- Touch and stylus events can overlap or be canceled unexpectedly.
  - Mitigation: the spec should define commit-on-clean-end behavior, explicit
    cancellation rollback, and a stylus-versus-touch priority rule.

- A future storage backend can accidentally leak persistence concerns into the
  editor core too early.
  - Mitigation: treat serialization shape as part of the core contract, but keep
    concrete storage adapters and I/O scheduling outside this MVP.

- A single change that mixes drawing, document structure, and tool UI can grow
  too broad.
  - Mitigation: cap the user-visible scope at one blank-page workspace with
    pen plus history controls and explicitly exclude PDF, collaboration,
    extension work, and extra brush modes.

- Early painter architecture can become over-engineered.
  - Mitigation: require only the four minimal layers needed for the MVP and
    defer richer overlays or caching strategies until evidence demands them.

- Event emission can accidentally couple the core to future plugin or network
  transports.
  - Mitigation: require the core to publish plain serializable event payloads
    through an internal publisher interface, while leaving transport, runtime,
    and capability enforcement outside this change, keeping raw point updates
    on a lower-overhead local path and fixing a minimal public event envelope
    early.

- Deferring storage engine selection can hide serialization mismatches until a
  later persistence change.
  - Mitigation: add in-memory round-trip validation for both document payloads
    and public event payloads so the storage-agnostic contract is exercised
    before any disk adapter exists.

- Declaring touch-only hardware unsupported narrows the demo surface area.
  - Mitigation: keep the boundary explicit in the MVP acceptance criteria so the
    team evaluates the milestone against supported stylus and non-touch desktop
    environments only.

## Migration Plan
1. Introduce the `ink-core` spec and approval gate.
2. Implement domain types, history rules, internal signal paths, and public
   event payload types before adding drawing UI.
3. Replace the placeholder blank-note action with the drawing workspace.
4. Wire the workspace through a core-facing controller and publisher seam
   instead of directly coupling it to shell widgets.
5. Validate analyzer, tests, document/event round-trip serialization, and a
   manual profile-mode pass before moving to the next proposal.

## Open Questions
- None blocking for the MVP scope. The existing research already narrows the
  first milestone enough to proceed without adding PDF or collaboration details
  here.
