# Change: Add Docking Workbench Layout

## Why
The fixed panes layout can show one auxiliary surface, but extension-heavy
workflows need VSCode-like panel placement, tabs, and user-controlled docking.
The `docking` Flutter package provides split and tabbed docking surfaces that
fit this direction better than a fixed side-panel arrangement.

## What Changes
- Introduce a new docking-backed workbench layout adapter using the `docking`
  Flutter package.
- Map first-party and extension panel contributions into dockable items while
  keeping contribution descriptors independent from concrete docking types.
- Add a selected/open panel model for docked panel visibility, tab selection,
  close behavior, and deterministic default placement.
- Preserve compact fallback and editor hot-path isolation.
- Keep the existing extension widget rendering boundary reusable inside docked
  panel item content.

## Dependencies
- Depends on `render-extension-html-panels`; docking SHALL reuse the extension
  widget-layer renderer instead of introducing a second HTML/WebView bridge path.
- Apply or merge `render-extension-html-panels` first so both proposals do not
  compete over the first-stage fixed panel behavior.

## Impact
- Affected specs: `workbench-layout-adapter`,
  `workbench-contribution-layer`, `extension-host`
- Affected code: layout adapter boundary, dependency manifest/lockfile,
  workspace layout widgets, panel selection state, architecture tests
