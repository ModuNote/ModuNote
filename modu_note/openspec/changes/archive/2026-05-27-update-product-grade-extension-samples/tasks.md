## 1. Extension Host Contract
- [x] 1.1 Add typed JavaScript authoring support for widget-owned command
      invocations.
- [x] 1.2 Route extension command contributions through handler-aware workbench
      invocation logic.
- [x] 1.3 Return structured failures and diagnostics when widget-owned commands
      are invoked without an active session or while the extension is disabled.
- [x] 1.4 Keep `background` command handlers rejected for this milestone.
- [x] 1.5 Add widget API tests for missing, throwing, and rejecting widget-owned
      command handlers.
- [x] 1.6 Add Dart tests for host-owned, widget-owned, disabled, inactive, and
      unsupported command handler paths.

## 2. Lecture Session Companion
- [x] 2.1 Replace the bare lecture timer behavior with session timer, pause,
      reset, checkpoint, and snapshot/event-driven activity state.
- [x] 2.2 Remove unused command capabilities from the lecture sample manifest.
- [x] 2.3 Preserve the `extensions/lecture-timer` package path and
      `modunote.lecture-timer` extension id while updating display metadata.
- [x] 2.4 Update the panel HTML/CSS to a polished compact panel that fits right
      panel and document-first panel layouts.
- [x] 2.5 Add TypeScript unit tests for timer state, event counting, and
      snapshot rendering decisions.
- [x] 2.6 Add manifest/discovery tests for stable package identity and exact
      capabilities.

## 3. Command Macro Pad
- [x] 3.1 Update copy, commands, and UI so the recorder honestly presents itself
      as a widget-triggered undo/redo macro pad.
- [x] 3.2 Support widget-owned command invocation through the new typed API
      without relying on raw DOM host-message events.
- [x] 3.3 Preserve generation-safe recording, replay cancellation, and failure
      statuses.
- [x] 3.4 Add TypeScript tests for host-invoked widget commands and replay
      failure recovery.
- [x] 3.5 Update Dart manifest/bridge tests to verify the widget-owned record
      command id, handler, scope, and exact capability contract.

## 4. AI Handoff Assistant
- [x] 4.1 Add prompt preparation state that pairs a captured image with
      user-visible Gemini handoff guidance.
- [x] 4.2 Keep image capture, clipboard preparation, and external open as
      separate explicit user actions.
- [x] 4.3 Keep captured previews visible across recoverable handoff failures
      until the user clears them.
- [x] 4.4 Add TypeScript tests for capture, prepare, open, cancellation, and
      failure states.
- [x] 4.5 Update Dart manifest tests to verify the exact capture, clipboard, and
      approved Gemini external-open capability set.

## 5. Documentation And Verification
- [x] 5.1 Document how to build and test project-local extensions.
- [x] 5.2 Document the sample capability model and widget-owned command flow.
- [x] 5.3 Run TypeScript builds and tests for all sample extensions.
- [x] 5.4 Run focused Flutter tests for extension host, bridge, widget, and
      manifest behavior.
- [x] 5.5 Run or document limitations for the WebView integration smoke test on
      the current platform.
