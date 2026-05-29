## 1. Extension Package
- [x] 1.1 Create the recorder extension package with npm metadata, TypeScript
      config, tests, and build output structure matching existing project-local
      extensions.
- [x] 1.2 Add a `moduNote` manifest with a stable extension id, right-panel HTML
      panel contribution, supported engine constraint, and command execution
      capabilities for `editor.history.undo` and `editor.history.redo`.
- [x] 1.3 Keep generated or installed dependency folders out of the intended
      source changes.

## 2. Command Timeline Model And UI
- [x] 2.1 Implement an explicit typed recorded-command model with elapsed
      milliseconds, command id, and structured arguments.
- [x] 2.2 Implement record, stop, clear, replay, undo, and redo controls with
      deterministic disabled states.
- [x] 2.3 Execute undo/redo immediately through `moduNote.commands.execute` when
      the widget command buttons are pressed.
- [x] 2.4 Capture command invocation elapsed time before awaiting bridge
      completion and the current recording generation for each pending command,
      append only successful widget-triggered undo/redo entries whose generation
      still matches, and keep failed live command executions out of the
      replayable timeline.
- [x] 2.5 Replay captured commands using their recorded elapsed timing and
      cancel replay cleanly on Stop or Clear.
- [x] 2.6 Reset existing entries, replay cursor/status state, and command-error
      state when starting a new recording, and invalidate pending response
      generations when clearing a timeline.
- [x] 2.7 Show useful empty, recording, stopped, replaying, completed, and
      command-error states without requiring host state mutation.

## 3. Validation
- [x] 3.1 Add TypeScript tests for recording successful command entries,
      preserving invocation-time elapsed values across delayed bridge responses,
      excluding failed live commands, ignoring stale successful responses from
      previous recording generations, replacing old entries on new recording,
      preventing delayed successes from repopulating a cleared timeline, replay
      scheduling, cancellation, clearing, command errors, and button state
      transitions.
- [x] 3.2 Run the recorder extension package build and tests.
- [x] 3.3 Add and run a focused extension discovery test proving the recorder
      manifest is valid, discovered, and exposes the expected panel and command
      capabilities.
- [x] 3.4 Add and run a focused bridge or workspace integration test proving the
      recorder's declared undo/redo command capabilities route through
      `moduNote.commands.execute` and unauthorized commands still fail.
- [x] 3.5 Run `openspec validate add-command-timeline-recorder-extension-widget --strict`.
