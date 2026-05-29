## Context

The existing workbench renders the editor canvas and toolbar directly from the
workspace screen. The contribution layer now provides editor-agnostic
descriptors for commands, panels, and toolbar entries, but there is no layout
host that consumes panel contributions.

The desired product direction is an IDE-like workspace. The `panes` package is
currently the closest fit among reviewed Flutter packages because it targets
complex pane layouts and includes tabbed interfaces, layout save/load, and
keyboard-accessible behavior. However, adopting a layout package as an app-wide
model would make future replacement expensive. This proposal therefore treats
`panes` as an adapter implementation hidden inside `workbench/layout`.

## Goals / Non-Goals

- Goals:
  - Introduce a workbench layout host that can place panel contributions next
    to the editor canvas.
  - Use `panes` behind a narrow workbench adapter boundary.
  - Keep contribution descriptors independent from `panes` types.
  - Keep editor canvas input and rendering on the existing editor hot path.
  - Start with a deterministic fixed pane arrangement that can be tested
    without user layout persistence.
- Non-Goals:
  - Build a custom docking library.
  - Expose `panes` controllers or layout objects outside `workbench/layout`.
  - Add extension-provided panels.
  - Persist user-customized layout state.
  - Support free drag-to-rearrange docking in the first implementation.

## Decisions

- Decision: Use `panes` as the first layout engine candidate.
  - Rationale: It is closer to the intended IDE-style pane direction than a
    simple splitter package, and it lets the project validate a richer layout
    model quickly.
  - Alternatives considered:
    - `multi_split_view`: stable and simple, but it would require more custom
      work for tabbed or IDE-like pane behavior.
    - `docking`: mature and directly supports docking, but its docking tree
      model may become the app's layout model too early.
    - custom docking implementation: maximal control, but too much scope for
      the current product milestone.

- Decision: Contain `panes` inside `lib/workbench/layout/`.
  - Rationale: `contributions/` should describe what can be placed; the
    workbench layout adapter should decide how those descriptors are rendered.
  - Constraint: direct `panes` imports are allowed only in concrete adapter
    implementation files matching `lib/workbench/layout/panes_*.dart` and
    focused panes adapter tests. `contributions/`, `editor_core/`, `app/`,
    public layout contract files, and `WorkspaceBloc` must not import `panes`.

- Decision: Start with fixed pane placement.
  - Rationale: The first milestone should verify contribution-to-layout
    integration without also solving persistence, drag-rearrange, and tab
    management.
  - First layout shape: a main editor canvas with a right-side auxiliary panel
    region on wide screens. Compact screens preserve the existing stacked
    workspace shell and hide auxiliary panels.

- Decision: Use a first-party inspector placeholder panel contribution.
  - Rationale: An inspector placeholder validates the panel descriptor,
    placement, layout host, and tests without introducing page-list semantics,
    document-structure controls, or new editor mutation behavior.

## Boundary Model

The intended dependency direction is:

```text
app
  -> workbench

workbench
  -> layout adapter
  -> contributions
  -> editor_core

workbench/layout/panes_*.dart
  -> panes

contributions
  -> no panes, workbench, app, editor_core, extension, or runtime imports

editor_core
  -> no panes, contribution, workbench, app, extension, or runtime imports
```

The workbench may translate contribution descriptors into widgets and pane
items. The contribution descriptor itself must not store `panes` controllers,
pane IDs, tab IDs, or serialized `panes` state.

## First-Stage Layout

The first implementation should keep the workspace familiar:

```text
wide viewport:
  toolbar / context row
  main editor canvas | auxiliary panel region

compact viewport:
  existing stacked workspace shell
  auxiliary panels hidden
```

The right-side auxiliary region should consume the first-party inspector
placeholder panel contribution. If no eligible panel exists, the layout host
should render the editor canvas without failing.

## Risks / Trade-offs

- Risk: `panes` is a newer package and may not fit all long-term needs.
  - Mitigation: Keep a narrow adapter boundary and avoid storing `panes` types
    in durable app state or public contracts.
- Risk: Fixed placement feels less like an IDE than full docking.
  - Mitigation: Treat fixed placement as a first-stage validation step. The
    same adapter boundary can later unlock tab groups and layout persistence.
- Risk: The layout layer accidentally absorbs editor hot-path concerns.
  - Mitigation: Keep `InkCanvas` bound to the existing controller path and use
    layout only for spatial composition.

## Migration Plan

1. Add `panes` as a dependency.
2. Create a `workbench/layout` adapter boundary and a `panes` implementation
   file.
3. Add a first-party inspector placeholder panel contribution.
4. Render the workspace through the layout host on wide viewports while
   preserving current toolbar and canvas behavior.
5. Extend boundary tests so `panes` imports remain confined to the adapter.
6. Add widget tests for wide layout rendering and compact fallback behavior.

## Open Questions

- What real inspector content should replace the placeholder after the pane
  layout path is validated?
