## Why
The docking-backed workbench layout is causing unstable panel lifecycle and
pointer behavior around extension widgets. In practice, selected extension
panels can be rebuilt repeatedly, which churns widget sessions and makes the UI
look like a timer is incrementing. The interaction bugs are blocking normal
note controls, so the safer short-term path is to remove the docking package and
return to a deterministic fixed workbench layout.

This change intentionally steps back from VSCode-like docking until the core
extension host, native-window HTML widgets, and note controls are stable.

## What Changes
- Remove the `docking` package dependency and all direct `docking` imports.
- Remove the concrete `DockingWorkbenchLayoutHost` wrapper and its focused
  docking adapter tests.
- Remove internal docking panel state and helper APIs that only exist to support
  dock items, dock areas, tab selection, and closeable dock panels.
- Route the wide workspace back through the fixed panes layout adapter.
- Keep first-party controls, editor, inspector, runtime bottom panel, and
  selected extension panel rendering available through fixed slots.
- Keep extension HTML rendering and native-window widget behavior in the
  extension widget layer; only the workbench layout engine changes.
- Update architecture and layout tests so concrete layout dependencies are
  confined to the fixed panes adapter.

## Dependencies
- Supersedes `add-docking-workbench-layout`. That change MUST be archived,
  abandoned, or otherwise removed from the active proposal set before this change
  is applied, because it requires the docking-backed behavior this change
  removes.

## Impact
- Users lose tabbed/right-dock extension panel switching from the docking
  package for now.
- The fixed layout supports one selected auxiliary panel at a time. Installed
  extension panels remain available through deterministic selection and extension
  management surfaces, but multi-extension tab switching is deferred to a later
  non-docking proposal.
- Note controls should no longer be affected by docking package overlays,
  docking tab surfaces, or docking item rebuild behavior.
- Future docking can be reintroduced behind a separate proposal after lifecycle
  and pointer behavior are proven with targeted tests.
