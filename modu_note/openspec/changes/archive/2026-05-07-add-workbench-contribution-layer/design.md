## Context

The app already separates `editor_core/`, `workbench/`, and `app/`. The editor
runtime exposes public domain events, and the workbench owns shell state and
low-frequency controls through bloc orchestration. The next product direction
is an IDE-like workspace, but the split-view layout itself is not implemented.

Without a contribution layer, first-party widgets, future split panes, and
future JS or Python extensions would be forced to couple directly to workbench
implementation details. That would make the eventual layout system harder to
change and would blur the boundary between trusted built-in UI and untrusted
external runtime code.

## Goals / Non-Goals

- Goals:
  - Define stable contracts for workbench-visible panels, commands, and toolbar
    entries.
  - Let first-party Dart components register through the same conceptual path
    that future extension-provided contributions will use.
  - Keep contribution registration separate from concrete split-view placement.
  - Preserve `editor_core/` as a lower-level boundary that does not import
    workbench, contribution, extension, or runtime-adapter modules.
  - Make the first implementation testable with fake contributions and without
    adding JS or Python runtime dependencies.
- Non-Goals:
  - Implement split panes, docking, tab groups, drag resize, or layout
    persistence.
  - Execute user scripts or load third-party extension bundles.
  - Give external code direct access to editor controllers, bloc instances, or
    native APIs.

## Decisions

- Decision: Add a contribution contract layer before split-view layout.
  - Rationale: The layout system should consume a catalog of eligible workbench
    surfaces instead of discovering ad hoc widgets directly.
  - Alternatives considered: Implement split view first and retrofit
    contribution registration later. This was rejected because layout state
    would likely encode first-party widget details before the registration
    contract is stable.

- Decision: Treat first-party components as trusted Dart contributions.
  - Rationale: Built-in panels and commands are part of the product UX and
    should not be implemented as JS or Python extensions.
  - Alternatives considered: Put built-in components under the future extension
    system. This was rejected because script runtimes are optional execution
    technology, not the owner of core workbench UI.

- Decision: Keep extension hosts as future providers, not layout owners.
  - Rationale: A future extension host may request panel, command, or toolbar
    registrations, but the workbench must retain authority over placement,
    rendering constraints, permissions, and lifecycle.
  - Alternatives considered: Let extensions directly create workbench panes.
    This was rejected because it weakens policy enforcement and makes App Store
    and platform constraints harder to satisfy later.

- Decision: Separate contribution identity and placement hints from split-tree
  layout state.
  - Rationale: A contribution can say what it is and where it prefers to appear,
    while a later split-view capability decides how panels are arranged,
    persisted, restored, and resized.

## Boundary Model

The intended dependency direction is:

```text
app
  -> workbench

workbench
  -> contributions
  -> editor_core

extensions
  -> contributions only through host-validated descriptors

runtime_adapters
  -> used by future extension_host only

editor_core
  -> no workbench, contribution, extension, or runtime-adapter imports
```

The exact folder names can be adjusted during implementation, but the boundary
must remain explicit and covered by tests. In particular, `editor_core/` must
not learn about contribution IDs, panel descriptors, split-view regions, or
script runtime concepts. Contribution descriptors must also remain
editor-agnostic: they can expose stable contribution IDs and command request
IDs, but the workbench is responsible for translating those requests into
`WorkspaceEvent` values or session/controller calls.

## Risks / Trade-offs

- Risk: The contribution abstraction becomes too broad before split view exists.
  - Mitigation: Limit the first contract to panels, commands, toolbar entries,
    stable IDs, lifecycle, and simple placement hints.
- Risk: The registry duplicates behavior that `WorkspaceBloc` already owns.
  - Mitigation: The registry owns discoverability and lifecycle metadata only;
    low-frequency shell state and editor commands remain routed through
    workbench/session-owned surfaces.
- Risk: Future extension needs force contract changes.
  - Mitigation: Keep extension-specific permissions and runtime execution out
    of this proposal, while reserving a provider path that can be refined later.

## Migration Plan

1. Add contribution contracts and a small registry without changing the current
   visible editor layout.
2. Register the existing undo and redo shell actions as first-party command
   contributions through the registry while preserving current UI behavior.
3. Add tests for registry validation, deterministic ordering, lifecycle, and
   dependency boundaries.
4. Use a later `add-workbench-split-view-layout` proposal to consume the same
   contribution catalog for docked and split panel placement.

## Open Questions

- Should contribution descriptors expose only coarse placement hints now, or
  should placement be fully deferred until the split-view proposal?
