## Why
After removing docking, installed extension panels need a clear fixed-layout
entry point. The current inspector extension manager exposes enablement toggles,
but it does not let users open a widget panel from the fixed auxiliary slot.

## What Changes
- Replace inspector extension toggles with a selectable extension panel list.
- Let users click an enabled extension panel entry to render that widget in the
  inspector auxiliary slot.
- Provide a return path from the selected widget panel back to the inspector
  extension list.
- Keep the fixed layout to one selected auxiliary panel at a time; do not add
  docking, tabs, or persisted panel layout state.

## Impact
- Affected specs: `extension-host`, `workbench-layout-adapter`,
  `workbench-contribution-layer`
- Affected code: extension manager panel, wide workspace auxiliary panel state,
  workspace widget tests, extension manager tests
