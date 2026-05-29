## ADDED Requirements

### Requirement: Essential pen workbench surfaces
The system SHALL provide a user-facing pen workbench for the local handwriting
workspace that exposes pen, highlighter, eraser, selection, undo, and redo
through shell controls that drive the shared editor command pipeline.

#### Scenario: Switch the active drawing tool from the workbench
- **WHEN** the user selects pen, highlighter, eraser, or selection from the
  workspace tool surface
- **THEN** the workspace SHALL update its active-tool presentation to match the
  selected editor tool
- **AND** subsequent input or action handling SHALL flow through the shared
  editor controller rather than widget-local mutation logic
- **AND** unavailable tools SHALL be hidden or disabled rather than simulated
  with ad hoc shell behavior

#### Scenario: Keep history controls available on the same workbench
- **WHEN** the user commits or undoes handwriting mutations
- **THEN** the same workbench SHALL surface undo and redo availability
- **AND** the history controls SHALL reflect controller state instead of
  tracking a separate shell-only history model

### Requirement: Retained brush settings and presets for stroke-capable tools
The system SHALL let the user adjust color, size, opacity, and presets for
stroke-capable tools and SHALL retain the last effective brush snapshot for
each stroke-capable tool family independently.

#### Scenario: Restore the retained pen brush after using a highlighter
- **WHEN** the user changes the pen brush settings, switches to highlighter,
  and later returns to pen
- **THEN** the workspace SHALL restore the last retained pen brush snapshot
- **AND** the highlighter SHALL retain its own last effective settings
- **AND** the tool switch SHALL not itself create a durable document mutation

#### Scenario: Apply a preset from the workbench
- **WHEN** the user applies a preset for the active stroke-capable tool
- **THEN** the workspace SHALL update the effective brush settings through the
  shared editor command path
- **AND** the resulting preset application SHALL be observable as session tool
  state rather than a widget-only visual shortcut

### Requirement: Dual eraser modes for partial and whole-stroke removal
The system SHALL expose at least `segment` and `stroke` eraser modes so the
user can remove part of a stroke or an entire stroke without changing to a
different destructive tool family.

#### Scenario: Partially erase a committed stroke
- **WHEN** the user erases only an intersecting segment of a committed stroke
- **THEN** the durable document result SHALL preserve the untouched geometry
  and remove only the intersecting segment
- **AND** undo SHALL restore the original pre-erase stroke geometry
- **AND** the active eraser mode SHALL be visible to the user
- **AND** erasing an unselected stroke segment SHALL not create a new selection
- **AND** if the erased stroke was already selected, the workspace SHALL keep
  the effective selection aligned to the replacement committed geometry

#### Scenario: Remove a whole stroke with the eraser
- **WHEN** the user uses `stroke` erase mode on a committed stroke
- **THEN** the entire targeted stroke SHALL be removed as one durable mutation
- **AND** the erase result SHALL not require the user to scrub every segment of
  the target stroke manually

### Requirement: Selection workbench for committed stroke editing
The system SHALL expose a selection workbench for committed strokes that
supports selection, committed move, and delete actions while keeping preview
interaction outside durable mutation history.

#### Scenario: Commit a move for selected strokes
- **WHEN** the user selects one or more committed strokes and completes a move
  action
- **THEN** the workspace SHALL commit a durable selection transform through the
  shared editor command pipeline
- **AND** preview-only selection movement SHALL remain non-durable

#### Scenario: Delete the current selection
- **WHEN** the user deletes the current committed-stroke selection
- **THEN** the workspace SHALL route the deletion through the shared durable
  editing pipeline
- **AND** undo SHALL restore the deleted strokes
- **AND** clearing or changing the selection preview alone SHALL not count as a
  durable mutation
