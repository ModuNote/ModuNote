# Change: Update Safe Replay Payload Validation

## Why
The current editor rejects some malformed restore and authoritative replay
inputs, but nested payload decoding still relies on throwing parsers. Helpers
such as `jsonString()`, `jsonMap()`, and enum restoration methods use force
casts and `firstWhere()` without a fallback, so a payload with the right
top-level shape but invalid nested fields can still escape as an uncaught
exception.

That breaks the existing spec promise that malformed restore or replay inputs
are rejected with typed outcomes before mutation. It also makes sync/import
error handling harder because callers cannot reliably distinguish bad external
data from unexpected internal failures.

## What Changes
- Modify `editor-state-architecture` so restore validation covers nested decode
  failures and requires a controller-owned serialized restore/import ingress to
  surface typed rejection outcomes instead of uncaught exceptions before an
  adoptable document reaches the typed load path.
- Modify `editor-interaction-pipeline` so authoritative replay of recognized
  event families validates malformed nested payload members such as enum
  values, required nested maps/lists, and primitive field types before any
  mutation is committed.
- Clarify that the no-uncaught-exception contract applies to controller-owned
  replay/restore ingress boundaries rather than arbitrary direct calls to
  low-level JSON factory helpers outside those boundaries.
- Require malformed nested restore/replay rejections to preserve a stable
  rejection reason and the existing structured-diagnostic contract used for
  rejected authoritative work.
- Keep this change tightly scoped to safe decoding and normalization for
  already-recognized restore/replay payloads.

## Out Of Scope
- Changing replay batch atomicity or rollback behavior
- Changing session-binding or provenance rules for authoritative replay
- Adding broader structural invariants such as non-empty restored page lists
- Redesigning public event schemas or introducing new event families
- Redesigning every public `fromJson()` model/event factory to become a
  general-purpose non-throwing API outside controller-owned ingress wrappers

## Impact
- Affected specs:
  - `editor-state-architecture`
  - `editor-interaction-pipeline`
- Affected code:
  - `lib/features/ink/core/model/ink_json.dart`
  - `lib/features/ink/core/model/ink_tool.dart`
  - `lib/features/ink/core/model/ink_eraser_mode.dart`
  - `lib/features/ink/core/model/ink_brush_style.dart`
  - `lib/features/ink/core/model/ink_note_document.dart`
  - `lib/features/ink/core/ink_editor_controller.dart`
  - `test/features/ink/core/`
