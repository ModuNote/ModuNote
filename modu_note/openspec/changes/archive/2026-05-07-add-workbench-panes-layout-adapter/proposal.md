# Change: Add Workbench Panes Layout Adapter

## Why

ModuNote now has a workbench contribution layer, but the editor workspace still
renders as a single linear shell. The next step is to prove that workbench
panels can be placed in an IDE-like pane layout without coupling
`contributions/` or `editor_core/` to a concrete split-view package.

The `panes` Flutter package is close to the desired long-term interaction model
because it supports pane layouts, tabbed interfaces, state save/load, and
keyboard-aware resizers. This proposal introduces it as a contained
`workbench/layout` implementation detail rather than a cross-layer architecture
dependency.

## What Changes

- Add a `workbench-layout-adapter` capability that defines a workbench-owned
  pane layout host.
- Add `panes` as the first concrete layout engine candidate for the workbench
  layout adapter.
- Confine direct `panes` imports to adapter implementation files under
  `lib/workbench/layout/`.
- Render a first-stage fixed workspace pane arrangement from contribution
  descriptors, without enabling free-form docking or persisted user layouts.
- Add one first-party `inspector` placeholder panel contribution so panel
  placement can be verified before richer panel behavior is built.
- Preserve the existing editor canvas hot path and `WorkspaceBloc` command
  routing.

## Impact

- Affected specs:
  - `workbench-layout-adapter`
  - `workbench-contribution-layer`
  - `editor-code-organization`
- Affected code:
  - `pubspec.yaml` and lockfile for the `panes` dependency
  - Future `lib/workbench/layout/` adapter files
  - `lib/workbench/workspace/` first-party contribution provider
  - Workspace screen composition under `lib/workbench/workspace/widgets/`
  - Architecture tests and analyzer import guidance

## Out of Scope

- User-driven drag-to-rearrange docking
- Detachable or floating panels
- Layout save/load persistence
- Tab group management beyond what a fixed first-stage layout needs
- Compact bottom panels, drawers, or sheets for auxiliary contributions
- Extension-provided panels
- Moving `panes` types into `contributions/`, `editor_core/`, `app/`, or bloc
  state
