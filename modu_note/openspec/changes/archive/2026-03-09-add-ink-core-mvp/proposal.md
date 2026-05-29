# Change: Add ink core MVP

## Why
ModuNote currently has only a branded landing screen and no handwriting
behavior. The research documents in the repository consistently identify the
first milestone as a local drawing MVP built on `Listener + CustomPainter +
stroke model + minimal undo/redo`, with document structure separated early
enough to support later PDF and collaboration work.

## What Changes
- Add a first-class `ink-core` capability for a blank-note drawing workspace
- Define a document model with `note document`, `page`, `stroke`, and
  `stroke point` objects using stable identifiers, object types, and schema
  versioning
- Keep the first milestone storage-agnostic by requiring serializable document
  payloads while leaving disk persistence adapters out of scope
- Require in-memory round-trip validation for document payloads and public
  event payloads before any concrete persistence backend is chosen
- Define a core-editor boundary that keeps document mutations, tool state, and
  event emission decoupled from the app shell
- Specify raw pointer capture, stylus-first input policy, transient
  active-stroke buffering, canceled-input handling, committed-stroke storage,
  and minimal undo/redo behavior
- Specify separate internal hot-path signals and public serializable domain
  events so future external listeners can subscribe without forcing a rewrite
  of the ink core, while avoiding per-sample serialization overhead on hot
  input paths
- Fix a minimal public event envelope with `eventName`, `eventVersion`,
  `entityIds`, `occurredAt`, and `source`
- Specify a layered rendering approach that keeps canvas updates separate from
  surrounding UI state
- Define the MVP acceptance boundary so PDF, collaboration, extension work, and
  non-essential brush variants stay out of scope for this change, and treat
  touch-only devices as unsupported for the milestone

## Impact
- Affected specs: `ink-core`
- Affected code: `lib/` feature structure, document models, painters, home
  screen routing, tool state, event publisher seam, widget tests, unit tests
