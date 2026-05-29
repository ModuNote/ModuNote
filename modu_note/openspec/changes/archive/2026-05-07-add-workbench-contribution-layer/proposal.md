# Change: Add Workbench Contribution Layer

## Why

ModuNote is moving toward an IDE-like workspace where built-in panels,
commands, and future extension-provided surfaces can appear in user-configured
workbench layouts. The current app has workbench widgets and editor shell
controls, but it does not yet have a stable contribution contract that separates
what can be registered from how those contributions are arranged on screen.

Adding this layer first keeps the upcoming split-view proposal smaller and
prevents JS or Python runtime decisions from becoming the foundation of the
workbench UI architecture.

## What Changes

- Add a `workbench-contribution-layer` capability that defines typed
  contribution contracts for panels, commands, and toolbar entries.
- Introduce a registry and lifecycle model for first-party Dart contributions
  before any external extension runtime is connected.
- Define dependency boundaries so `editor_core/` remains unaware of
  contributions, extensions, split-view layout, and script runtimes.
- Allow the current workbench shell to consume contributions through a simple
  catalog while deferring split panes, dock layout, tab groups, drag resize, and
  layout persistence to a later proposal.
- Reserve a future path where extension hosts can provide validated
  contributions through the same contract without owning the workbench layout.

## Impact

- Affected specs:
  - `workbench-contribution-layer`
  - `editor-code-organization`
- Related existing specs:
  - `application-bloc-orchestration`
  - `pen-tool-workbench`
  - `note-library-shell`
  - `editor-event-runtime`
- Affected code:
  - Future `lib/contributions/` or equivalent contribution contract boundary
  - Future workbench registry and shell integration under `lib/workbench/`
  - Architecture tests that enforce dependency direction

## Out of Scope

- IDE split-view, dock, tab, drag-resize, or layout persistence behavior
- JS or Python script runtime integration
- Extension marketplace, plugin packaging, or remote extension loading
- Replacing the current library-first navigation model
