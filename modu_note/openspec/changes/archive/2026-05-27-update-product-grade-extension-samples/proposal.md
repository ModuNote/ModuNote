# Change: Make extension samples product-grade

## Why
The current project-local extension examples prove the HTML bridge contract but
do not feel like complete ModuNote workflows. Some examples expose capabilities
that do not match their user-facing purpose, and widget-owned commands are not
demonstrated through a complete app-to-widget invocation path.

## What Changes
- Strengthen the extension host contract for widget-owned commands, host command
  routing, and widget host-message handling.
- Replace the bare lecture timer sample with a lecture session companion that
  uses timer state, workspace snapshots, and public editor events in a coherent
  classroom workflow.
- Reframe the command timeline recorder as a scope-honest macro pad for
  widget-triggered undo/redo commands unless a later proposal adds global host
  command observation.
- Upgrade the Gemini screenshot assistant into a clearer AI handoff workflow
  with prompt guidance, preview state, explicit clipboard/open steps, and
  recoverable failure handling.
- Add focused TypeScript, Flutter widget, bridge, manifest, and integration
  coverage so the samples are maintained as product examples instead of loose
  demos.

## Impact
- Affected specs: `extension-host`, `workbench-contribution-layer`,
  `lecture-session-companion`, `command-timeline-recorder`,
  `gemini-screenshot-assistant`
- Affected code: `lib/extensions/**`,
  `lib/workbench/workspace/widgets/blank_note_workspace_screen.dart`,
  `extension_api/index.d.ts`, `extensions/**`, `test/extensions/**`,
  `integration_test/extension_widget_inappwebview_smoke_test.dart`
- No intended breaking change for first-party editor commands; project-local
  example extension display names, copy, and internal sample behavior may
  change.
