## ADDED Requirements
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
