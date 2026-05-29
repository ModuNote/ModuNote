# Change: Render Extension HTML Panels

## Why
Discovered extensions currently appear in the manager and can contribute panel
descriptors, but selected extension panel descriptors are not resolved into
HTML widget surfaces. This leaves valid extensions such as `lecture-timer`
installed but not visible as usable widgets.

## What Changes
- Add an extension widget-layer panel renderer that resolves a selected
  workbench panel descriptor back to its owning extension package and panel
  contribution.
- Create widget sessions and bridges for rendered extension panels through the
  extension widget layer instead of ordinary workspace widgets owning bridge
  internals.
- Wire selected extension panel descriptors from the workbench layout path into
  `HtmlExtensionWidgetHost` so validated HTML assets render in panel slots.
- Clarify the supported project-local extension root policy so the host does not
  scan arbitrary ancestor `extensions/` folders or depend on disabling the macOS
  sandbox.
- Persist extension enablement through app-owned or source-control-ignored local
  state rather than creating tracked runtime files in the project tree.
- Provide bridge command execution, snapshot reads, diagnostics, and event
  delivery from host-owned workspace services.
- Keep first-party inspector/runtime panels working when no extension panel is
  selected or when an extension panel fails to resolve.

## Impact
- Affected specs: `extension-host`, `workbench-contribution-layer`,
  `workbench-layout-adapter`
- Affected code: extension widget layer, bridge construction, workspace panel
  rendering, contribution panel selection, focused widget tests
