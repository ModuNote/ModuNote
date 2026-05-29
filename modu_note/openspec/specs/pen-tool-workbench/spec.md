# pen-tool-workbench Specification

## Purpose
TBD - created by archiving change add-essential-pen-workbench. Update Purpose after archive.
## Requirements
### Requirement: Essential pen workbench surfaces
The system SHALL provide a user-facing pen workbench for the local handwriting
workspace that exposes pen, highlighter, eraser, selection, undo, and redo
through compact shell controls that drive the shared editor command pipeline
without making diagnostic or developer panels the primary note-taking layout.

#### Scenario: Switch the active drawing tool from the floating workbench
- **WHEN** the user selects pen, highlighter, eraser, or selection from the
  note workspace tool surface
- **THEN** the workspace SHALL update its active-tool presentation to match the
  selected editor tool
- **AND** subsequent input or action handling SHALL flow through the shared
  editor controller rather than widget-local mutation logic
- **AND** unavailable tools SHALL be hidden or disabled rather than simulated
  with ad hoc shell behavior
- **AND** the tool surface SHALL remain visually compact enough that the active
  note page stays the dominant workspace element

#### Scenario: Keep history controls available on the same floating workbench
- **WHEN** the user commits or undoes handwriting mutations
- **THEN** the same note workbench SHALL surface undo and redo availability
- **AND** the history controls SHALL reflect controller state instead of
  tracking a separate shell-only history model
- **AND** undo and redo SHALL remain reachable from the primary floating tool
  area without requiring a side inspector or developer panel

#### Scenario: Render icon-led workbench controls accessibly
- **WHEN** the note workspace renders icon-only or icon-led drawing controls
- **THEN** each control SHALL expose a user-understandable tooltip or semantic
  label
- **AND** each control SHALL remain reachable through keyboard focus traversal
- **AND** pointer-oriented controls SHALL preserve practical minimum hit
  targets
- **AND** active, disabled, destructive, and selected states SHALL be
  distinguishable through semantics as well as visuals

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
- **AND** if the erased stroke segment was unselected before the mutation, the
  active selection set SHALL remain unchanged
- **AND** only if the erased stroke was already selected, the workspace SHALL
  keep the effective selection aligned to the replacement committed geometry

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

### Requirement: Editor Region Screenshot Selection
The workbench SHALL provide a host-owned editor region selection flow that can
capture a user-selected visible editor rectangle as a screenshot for approved
workflows.

#### Scenario: Select a visible editor region for screenshot capture
- **WHEN** a first-party control or authorized extension request starts editor
  region screenshot selection
- **THEN** the workbench SHALL enter a visible screenshot selection mode over
  the editor surface
- **AND** pointer drag input SHALL produce an editor-local rectangular preview
  without committing a document mutation
- **AND** completing the drag SHALL normalize the selected rectangle to the
  visible editor viewport
- **AND** the previous drawing, erasing, or committed-stroke selection tool
  state SHALL be restored after the capture request completes or is cancelled

#### Scenario: Capture the selected editor region
- **WHEN** the user completes a non-empty screenshot region selection
- **THEN** the host SHALL capture the selected visible editor pixels as a PNG
  image
- **AND** the result SHALL include serializable metadata such as capture id,
  MIME type, pixel dimensions, source surface, optional document/page ids, and
  creation timestamp
- **AND** the result SHALL NOT include raw stroke objects, full note document
  payloads, local filesystem paths, private editor controller objects, or raw
  pointer traces
- **AND** the capture operation SHALL be bounded by host-defined image size and
  memory limits

#### Scenario: Cancel or reject screenshot selection
- **WHEN** the user cancels screenshot selection, selects an empty region, or
  the editor surface is unavailable
- **THEN** the host SHALL finish the request with a structured cancellation or
  failure result
- **AND** it SHALL leave the editor document and undo/redo history unchanged
- **AND** it SHALL restore normal workbench input handling
- **AND** the failure SHALL NOT expose partial image data

