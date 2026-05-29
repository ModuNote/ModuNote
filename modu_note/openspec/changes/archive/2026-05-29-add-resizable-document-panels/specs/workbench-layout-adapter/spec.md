## ADDED Requirements
### Requirement: Resizable document-first secondary panels
The document-first note editor shell SHALL let users resize visible secondary
panel overlays on wide viewports without exposing docking, tabbed layout, or
extension-owned layout state.

#### Scenario: Resize a visible secondary panel
- **WHEN** a user opens an eligible inspector, runtime, collaboration, or
  extension panel from the document-first note shell on a wide viewport
- **THEN** the panel SHALL expose a drag target on its left edge
- **AND** dragging that target left SHALL widen the visible panel
- **AND** dragging that target right SHALL narrow the visible panel
- **AND** the resized width SHALL be clamped to documented minimum and maximum
  bounds derived from the available viewport
- **AND** the active editor page and floating note chrome SHALL remain usable
  while the panel is resized

#### Scenario: Preserve compact panel behavior
- **WHEN** the document-first note shell is shown on a compact viewport
- **THEN** secondary panels SHALL continue to use the compact near-full-width
  overlay behavior
- **AND** the resize handle MAY be hidden or inactive to avoid small-screen
  drag targets that compete with note controls

#### Scenario: Share width within the active editor session
- **WHEN** a user resizes one secondary panel and then switches to another
  eligible secondary panel without leaving the editor route
- **THEN** the new panel SHALL use the same session-local resized width
- **AND** the width SHALL NOT be written into the durable note document
