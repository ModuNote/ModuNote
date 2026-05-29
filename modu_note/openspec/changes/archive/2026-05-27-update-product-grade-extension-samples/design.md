## Context
ModuNote already has a first-stage extension host: local npm package discovery,
validated manifests, HTML panel rendering through InAppWebView, capability-gated
bridge calls, and public editor event subscriptions. The sample extensions,
however, still read like bridge smoke tests:

- `lecture-timer` displays a snapshot but does not provide a useful timer
  workflow.
- `command-timeline-recorder` records only widget-triggered undo/redo commands,
  but the name can imply global host command capture.
- `a-gemini-screenshot-assistant` has a useful core flow, but it needs clearer
  handoff state, prompt preparation, and better user-facing recovery.

## Goals
- Make each shipped sample demonstrate one realistic classroom or note-taking
  workflow.
- Keep extension privileges minimal and visible in each manifest.
- Complete the widget-owned command invocation loop from workbench contribution
  to active widget session to JavaScript handler.
- Preserve the existing host security posture: no raw pointer access, no direct
  controller objects, no unrestricted file or network access, and no embedded
  external web apps inside trusted extension panels.
- Add tests that fail when a sample drifts from its manifest, bridge contract,
  or documented user flow.

## Non-Goals
- Do not add marketplace distribution, remote extension install, global
  extension roots, or background extension runtimes.
- Do not add global command observation for extensions in this change.
- Do not expose raw strokes, raw pointer traces, whole-document payloads, local
  filesystem paths, or arbitrary network fetch to sample widgets.
- Do not load Gemini or any external AI web app inside the extension WebView.

## Decisions

### Widget-owned commands become an explicit widget API
The host already has `ExtensionWidgetCommandDispatcher`, and the JavaScript
bootstrap forwards non-event host messages as `modunote:host-message` DOM
events. This change should formalize that into the TypeScript API so widget
authors do not need to depend on raw DOM events.

Add an authoring API such as `moduNote.hostCommands.onInvoke(handler)` that
receives command id and arguments, returns a disposable subscription, and is
backed by the existing `command.invoke` host message. This keeps the protocol
host-owned while making examples readable and testable.

Widget-owned command invocation is delivery-level in this milestone. The host
reports whether the command reached an enabled extension's active widget
session. The widget API is responsible for catching missing handlers, thrown
errors, and rejected promises, then reporting a redacted diagnostic without
breaking future invocations. A later proposal may add request/response
acknowledgements if widget commands need synchronous success or failure results.

### Extension command routing remains host-mediated
Workbench command contribution descriptors should continue to carry handler
metadata. Invocation should route as follows:

- `handler: "host"`: validate that the command maps to a supported public host
  route before it appears executable.
- `handler: "widget"`: dispatch to the active widget session for that extension;
  if no session is active, return a structured failure and surface a diagnostic.
- `handler: "background"`: remain rejected for this milestone.

### Samples should be capability-minimal
Each sample manifest should declare only the capabilities used by the workflow:

- Lecture session companion: public stroke event read and workspace snapshot
  read. It should not request undo/redo unless it actually executes those
  commands.
- Command macro pad: undo/redo command execution only.
- AI handoff assistant: editor region capture, image clipboard handoff, and
  approved Gemini external open only.

### Product-grade means useful, bounded, and honest
The samples should not pretend to be features the host does not support. The
command recorder should either be renamed or copy-adjusted so users understand
it records only commands initiated inside the widget. The lecture sample should
be useful during a note-taking session without needing extra host privileges.

### Lecture sample identity stays stable
The implementation should keep the existing `extensions/lecture-timer` package
path and `modunote.lecture-timer` extension id for compatibility. The sample may
change its display name, panel title, UI copy, and behavior to "Lecture Session
Companion", but persisted enablement state and existing discovery references
should continue to resolve through the original stable id.

## Test Strategy
- TypeScript unit tests for timer/session state, macro recording/replay, and AI
  handoff state machines.
- Manifest/discovery tests that assert each sample's id, panel, commands, and
  minimal capability set.
- Flutter bridge tests for widget-owned command dispatch, unavailable sessions,
  disabled extensions, and host-message delivery.
- Widget tests for extension manager and workbench panel selection paths.
- Integration smoke coverage for loading sample HTML through the real WebView
  bridge on supported platforms.
