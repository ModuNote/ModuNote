## MODIFIED Requirements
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
