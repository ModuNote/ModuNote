# Change: Add Editor Interaction Pipeline

## Why
The current `ink-core` MVP proves that the editor can separate high-frequency
internal signals from public serializable events, but it only exposes a small
subset of the interactions required by the planned handwriting editor.
Highlighter, eraser, presets, page and document lifecycle, PDF overlay, and
future extension or sync adapters all need a richer interaction model without
regressing the low-latency drawing path.

## What Changes
- Add a new `editor-interaction-pipeline` capability that defines how
  editor interactions flow through raw traces, internal signals, and public
  domain events.
- Define a command-centered mutation pipeline so widgets, extensions, and
  future sync adapters can drive the same editor core without duplicating
  mutation logic.
- Define typed rejection behavior for stale, missing, duplicate, or otherwise
  unsupported mutation requests so validation stays inside the shared editor
  core instead of drifting into shell-specific checks.
- Specify lifecycle events for stroke input, tools, presets, erasing,
  selection, pages, documents, and PDF attachment/export boundaries.
- Expand the public event envelope with identity, scope, ordering, revision,
  and actor/session metadata suitable for persistence, extension, and sync
  consumers.
- Distinguish durable document mutation events from session-scoped editor state
  events so tool changes, page focus, and other session behavior do not
  masquerade as persisted document history.
- Define replay-safe integration rules so remote authoritative events can be
  re-applied idempotently without duplicate mutations or namespace pollution.
- Tighten authoritative replay validation so malformed structural payloads,
  missing durable targets, and unsupported replay gaps are rejected before
  document state changes.
- Require `page.focused` session events to carry an explicit
  `selectionContext` payload so shells and future extensions can rely on a
  stable navigation contract even when no objects are selected.
- Reserve separate public namespaces for core editor events and
  integration-layer events such as sync and extension execution.

## Impact
- Affected specs: `editor-interaction-pipeline`
- Related existing specs: `ink-core`
- Affected code:
  - `lib/features/ink/core/ink_editor_controller.dart`
  - `lib/features/ink/core/events/ink_editor_event_publisher.dart`
  - `lib/features/ink/core/events/ink_editor_public_event.dart`
  - `test/features/ink/core/ink_editor_controller_test.dart`
  - future `document`, `toolbar`, `pdf`, and `extensions` feature modules
