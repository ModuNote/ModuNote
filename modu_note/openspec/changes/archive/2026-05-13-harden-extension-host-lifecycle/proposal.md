# Change: Harden extension host lifecycle and WebView bridge

## Why
The first HTML extension host milestone added side-loaded extension discovery,
HTML widget rendering, and an extension manager panel, but review found four
gaps before it is safe to build on: real app paths do not feed discovery into
the manager, the WebView bridge lacks a content policy boundary, malformed
JavaScript bridge messages can escape structured diagnostics, and enablement
toggles are UI-only.

## What Changes
- Introduce a host-owned extension state controller for discovery, diagnostics,
  enablement, contribution eligibility, and widget-session disposal.
- Harden the HTML widget renderer by applying a default-deny content policy,
  keeping extension assets package-local, and rejecting remote subresources by
  default.
- Make JavaScript bridge parsing fault-tolerant so malformed or incomplete
  messages produce structured failures and redacted diagnostics instead of
  unhandled async errors.
- Make extension enable/disable behavior authoritative: disabled extensions do
  not register contributions, cannot execute commands, and have active widget
  sessions disposed.
- Keep the extension manager panel as the user-facing view of the host state
  instead of a local-only toggle surface.

## Impact
- Affected specs: `extension-host`, `workbench-contribution-layer`
- Affected code:
  - `lib/extensions/host/*`
  - `lib/extensions/widgets/html_extension_widget_host.dart`
  - `lib/extensions/widgets/extension_manager_panel.dart`
  - `lib/workbench/workspace/widgets/blank_note_workspace_screen.dart`
  - app/library workspace bootstrap paths that create `BlankNoteWorkspaceScreen`
  - extension widget, bridge, manager, architecture, and workspace widget tests
