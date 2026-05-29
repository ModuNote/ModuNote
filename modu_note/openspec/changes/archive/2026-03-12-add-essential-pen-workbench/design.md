## Context

The editor already has a stronger core than the visible workspace suggests.
`InkTool` defines `pen`, `highlighter`, `eraser`, `selection`, and `idle`, and
the controller tests already cover preset rejection, committed erase mutations,
selection transforms, and page or PDF lifecycle commands. The gap is no longer
"can the core represent these actions?" but "how should the user-facing
workbench expose them without breaking the current command-centered boundary?"

Week 2 research across Goodnotes, Notability, OneNote, Apple Notes, Samsung
Notes, Nebo, and Concepts showed a clear baseline:

- pen plus highlighter is mandatory
- users expect both partial and whole-stroke erasing
- selection is a core editing tool, not an advanced add-on
- brush presets and last-used tool settings reduce friction more than adding
  exotic tools early

The proposal should cover that baseline and stop short of the next tier
features such as shapes, rulers, or presentation tools.

## Goals / Non-Goals

- Goals:
  - Expose the existing essential tool families through a stable workbench
    surface
  - Preserve the command-centered editor boundary instead of moving mutation
    logic into widgets
  - Add deterministic dual eraser modes that can round-trip through history and
    future sync or persistence flows
  - Retain independent brush settings for pen and highlighter
  - Keep selection preview separate from committed selection mutations
- Non-Goals:
  - Add straight-line, shape, ruler, or laser-pointer tools
  - Implement full resize, rotate, or copy-paste geometry editing
  - Introduce hover-aware or pressure-specialized brush physics
  - Finalize a production PDF viewer or document persistence backend

## Decisions

### Decision: Add a dedicated pen-tool workbench capability

The new capability will own the user-facing workspace contract for:

- tool availability
- active tool presentation
- brush settings and presets
- eraser mode controls
- selection actions tied to the editor core

This keeps `ink-core` focused on local drawing guarantees and keeps
`editor-interaction-pipeline` focused on command semantics and event contracts.

### Decision: Retain per-tool brush state for stroke-capable tools

Pen and highlighter will each remember their last effective brush snapshot.
Switching tools should restore the last-used settings for that tool family
instead of flattening everything into one global brush state.

This matches user expectations from mainstream handwriting apps and reduces
repeated tool setup friction in lecture workflows.

The public session contract should expose the effective brush snapshot whenever
tool selection or preset application changes the active stroke-capable tool
state.

### Decision: Model eraser behavior with explicit `segment` and `stroke` modes

The eraser workbench should expose two modes:

- `segment`: erase only the intersecting portion of a committed stroke
- `stroke`: remove the entire targeted stroke with one durable mutation

The editor should treat eraser mode as session-scoped tool state and record the
applied mode on durable erase mutations. For partial erase, the durable
mutation must identify the original stroke and the replacement stroke objects
created by the erase so undo, redo, persistence, and future sync consumers do
not depend on transient pointer samples.

Segment erase should also preserve selection semantics predictably:

- erasing an unselected stroke must not create a fresh selection as a side
  effect
- if the original stroke was already selected, the replacement strokes should
  inherit that selection context so follow-up selection actions stay coherent

### Decision: Parameterize erase hit testing behind a hit profile contract

The first milestone may still ship with a fixed default hit-testing profile for
segment erasing, but the core erase path should not hard-code that profile into
an inflexible command signature.

The controller-side erase API should be designed so future behavior such as:

- eraser radius or thickness settings
- platform-specific pointer targeting adjustments
- pressure-aware eraser behavior
- accessibility or precision presets

can be introduced by supplying or resolving a `hitProfile`-style parameter
rather than redesigning the destructive editing entry point.

This means the implementation should keep the hit-testing decision behind a
small parameterized contract, even if the initial workbench always uses one
default profile.

### Decision: Keep selection actions narrow in this milestone

The selection workbench will cover:

- selecting committed strokes
- committing move actions
- deleting the selected strokes

Preview movement, hover outlines, or marquee feedback remain internal editor
signals. Resize, rotate, duplicate, and arbitrary multi-object formatting are
explicitly left for later changes.

This keeps the change aligned with the current controller support while still
raising the visible editor quality to the level users expect.

### Decision: Leave geometry and presentation tools to later proposals

The research clearly supports straight lines, shape snapping, rulers, and laser
pointers as valuable follow-up features. They are intentionally excluded from
this change because they introduce different domain concerns:

- geometry object types or shape inference
- guides and snapping rules
- presentation-only session state

Combining those with dual eraser behavior and selection surfacing would make
approval and implementation too broad for the current milestone.

## Alternatives Considered

### Add shapes and rulers in the same change

Rejected because the scope becomes too broad and mixes baseline editing tools
with geometry-authoring features that require separate modeling decisions.

### Keep a single global brush state across pen and highlighter

Rejected because it forces users to reconfigure tool settings after every tool
switch and does not match the behavior of common handwriting apps.

### Treat partial erasing as a purely visual crop on the original stroke

Rejected because durable history, persistence, and future sync would be forced
to reconstruct the resulting geometry from opaque implementation details.
Explicit replacement stroke objects are more stable.

## Risks / Trade-offs

- Partial erase introduces more document mutation complexity than whole-stroke
  removal.
  - Mitigation: require deterministic replacement stroke identifiers, keep
    erase-mode metadata in the public mutation payload, and isolate hit testing
    behind a parameterized profile contract.
- A richer toolbar can tempt widget-level shortcuts that bypass the controller.
  - Mitigation: keep every tool action routed through the shared editor
    commands and test the workbench against controller behavior.
- Remembering per-tool brush state adds session-state nuance to tool switching.
  - Mitigation: surface the effective brush snapshot explicitly on session
    events and UI state.

## Migration Plan

1. Add the `pen-tool-workbench` capability and update
   `editor-interaction-pipeline` requirements for retained brush state and dual
   eraser modes.
2. Extend controller state so the effective stroke-capable brush snapshot can be
   restored per tool.
3. Introduce explicit eraser-mode session state, a parameterized erase
   hit-profile contract, and deterministic segment-erase mutation results.
4. Surface the new tools and settings in the workspace shell.
5. Add controller and widget tests for tool switching, segment erase, stroke
   erase, and selection actions.

## Open Questions

- Whether the first shipped workbench should expose multiple user-selectable
  hit profiles immediately or keep one default profile while the core API stays
  extensible
- Whether delete-from-selection should emit a dedicated selection deletion
  event or reuse the existing erase mutation family for the first iteration
