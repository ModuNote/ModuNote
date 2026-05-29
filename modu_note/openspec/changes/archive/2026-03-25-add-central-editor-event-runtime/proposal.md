# Change: Add Central Editor Event Runtime

## Why
The current ink editor exposes raw traces, internal signals, and public events
through a thin stream-backed publisher. That is enough for the current shell,
but it is too weak for the next stage of the product: extension-style
components, analytics, sync adapters, centralized debug policy, and deterministic
listener lifecycle management.

If each new consumer subscribes directly to controller-local streams, event
policy will fragment across widgets and helper classes. Ordering, teardown,
logging, and failure isolation will become ad hoc, and future extension
surfaces will have no central place to plug in. The editor needs a true runtime
manager that owns event delivery for the whole session.

## What Changes
- Add a new `editor-event-runtime` capability that requires a central runtime
  manager to own editor event routing, managed subscriptions, lifecycle hooks,
  dispatch ordering, and debug logging policy for each editor session.
- Require the runtime to expose compatibility stream surfaces for `raw`,
  `internal`, and `public` observation so existing tests, widgets, and
  lightweight consumers can migrate without first becoming managed
  components.
- Modify `editor-interaction-pipeline` so controller commands submit event
  frames to the shared runtime instead of publishing directly to shell-facing
  streams or listener collections.
- Require runtime-managed event components and listeners with explicit
  lifecycle boundaries inspired by engine-style component models such as
  `attach`, session activation, dispatch callbacks, and `detach`.
- Require centralized log-level policy and listener fault isolation so one
  consumer cannot silently redefine logging behavior or break committed editor
  mutations for other consumers.
- Keep remote transports, plugin sandboxing, and cross-process execution out of
  scope. This change establishes the in-process runtime contract and the
  implementation plan needed for future extension-driven growth.

## Impact
- Affected specs:
  - `editor-event-runtime`
  - `editor-interaction-pipeline`
- Related existing specs:
  - `ink-core`
  - `pen-tool-workbench`
- Affected code:
  - `lib/features/ink/core/ink_editor_controller.dart`
  - `lib/features/ink/core/events/ink_editor_event_publisher.dart`
  - new `lib/features/ink/core/events/` runtime and listener contracts
  - `lib/features/ink/presentation/blank_note_workspace_screen.dart`
  - current and future toolbar or workbench widgets that consume editor events
  - `test/features/ink/core/`
  - `test/features/ink/presentation/`
