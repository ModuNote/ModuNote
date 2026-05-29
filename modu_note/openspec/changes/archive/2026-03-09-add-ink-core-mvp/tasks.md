## 1. Domain Model
- [x] 1.1 Create note document, page, stroke, and stroke point domain types
      with stable identifiers, object types, schema versioning, and explicit
      API documentation
- [x] 1.2 Separate persisted document state from transient viewport and active
      input state
- [x] 1.3 Define separate internal hot-path signals and public serializable
      core event types for stroke lifecycle, document mutations, history
      changes, and tool changes
- [x] 1.4 Fix the public event envelope to include at least `eventName`,
      `eventVersion`, `entityIds`, `occurredAt`, and `source`
- [x] 1.5 Add unit tests for stroke creation, stroke commit, and page-level
      history operations, including persisted coordinate and brush snapshot
      invariants
- [x] 1.6 Add in-memory round-trip serialization tests for document payloads
      and representative public event payloads without selecting a concrete
      storage backend
- [x] 1.7 Keep the document contract serializable for future storage adapters,
      but leave concrete disk persistence out of this MVP

## 2. Input Pipeline
- [x] 2.1 Implement stylus-first raw pointer collection using a canvas-specific
      controller with a strict no-touch-inking policy for the MVP and an
      explicit non-touch fallback policy
- [x] 2.2 Treat touch-only devices as unsupported for this MVP and reflect that
      boundary in acceptance checks and manual validation notes
- [x] 2.3 Normalize available pointer metadata such as pressure, tilt, and
      orientation and map sampled input into page-local logical coordinates
- [x] 2.4 Keep the active stroke buffer isolated from surrounding screen state
      and add tests for pointer-to-stroke conversion, cancellation, and
      secondary-pointer handling
- [x] 2.5 Route input results through a core-facing publisher seam instead of
      directly binding future listeners to widget callbacks

## 3. Rendering Workspace
- [x] 3.1 Replace the placeholder blank-note action with a drawing workspace
      screen
- [x] 3.2 Implement layered painting for background, committed strokes, active
      stroke, and lightweight overlays
- [x] 3.3 Add widget tests that verify the blank-note workspace renders tool
      state, active strokes, and committed strokes correctly
- [x] 3.4 Keep widget tests focused on logical editor state and painter inputs
      rather than pixel-perfect canvas snapshots
- [x] 3.5 Keep shell navigation and presentation widgets outside the core editor
      state so new toolbars or extension surfaces can be added later without
      changing the stroke engine

## 4. MVP Tools And History
- [x] 4.1 Provide MVP controls for pen, undo, and redo
- [x] 4.2 Ensure undo and redo operate on committed stroke units at the page
      level and never include canceled input in history
- [x] 4.3 Emit structured core events for tool selection and history operations
      using serializable payloads
- [x] 4.4 Avoid emitting transport-ready serializable events for every raw point
      sample on the hot drawing path
- [x] 4.5 Record follow-up work for highlighter, eraser, presets, and external
      event subscription APIs as later changes instead of expanding this MVP

## 5. Validation
- [x] 5.1 Run formatting, analyzer checks, and the Flutter test suite
- [ ] 5.2 Perform a manual profile-mode check that confirms the blank canvas can
      accept continuous stylus input without obvious frame drops or stray
      canceled-touch artifacts, within the supported stylus and non-touch
      desktop device scope
- [x] 5.3 Validate that document payloads and representative public event
      payloads survive in-memory round-trip serialization without semantic loss
- [x] 5.4 Record follow-up gaps for PDF overlay, collaboration, and extension
      hooks as out-of-scope work for later changes
