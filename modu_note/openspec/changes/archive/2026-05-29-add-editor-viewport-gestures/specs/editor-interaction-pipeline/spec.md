## ADDED Requirements
### Requirement: Editor viewport pan and zoom gestures
The system SHALL provide session-local viewport pan and zoom for the note
canvas so users can reposition and resize the visible page without changing
durable note content, page-local stroke coordinates, or page-level history.

#### Scenario: Pan the note viewport without mutating the document
- **WHEN** the user pans the visible note page with a touch gesture, trackpad
  scroll gesture, or mouse wheel gesture
- **THEN** the workspace SHALL update the visible viewport position
- **AND** the current note document SHALL keep the same pages, strokes,
  document revision, and undo/redo history
- **AND** the default public document mutation stream SHALL NOT emit a
  document-scoped committed mutation for the viewport movement

#### Scenario: Zoom the note viewport without changing stored ink geometry
- **WHEN** the user zooms the visible note page with a pinch gesture, trackpad
  scale gesture, or Ctrl/Cmd plus wheel or scroll gesture
- **THEN** the workspace SHALL update the visible viewport scale around the
  gesture focal point where the platform provides one
- **AND** previously committed strokes SHALL remain stored in page-local
  logical coordinates
- **AND** future committed strokes SHALL also be stored in page-local logical
  coordinates rather than transformed screen coordinates

#### Scenario: Keep stylus handwriting separate from viewport navigation
- **WHEN** the user draws with a stylus or inverted stylus while the viewport is
  panned or zoomed
- **THEN** the input seam SHALL convert the visible pointer position into
  page-local coordinates before routing it to the active editor tool
- **AND** the stroke, eraser, or selection interaction SHALL follow the same
  controller-owned mutation path used by the fixed-canvas workspace
- **AND** touch and trackpad viewport gestures SHALL NOT create committed ink
  strokes

#### Scenario: Ignore viewport gestures during an active editing interaction
- **WHEN** a stylus, inverted stylus, or allowed desktop pointer begins a stroke,
  eraser, or selection interaction
- **AND** touch, trackpad, wheel, or scale input arrives before that interaction
  completes or cancels
- **THEN** the workspace SHALL preserve the viewport transform for the active
  editing interaction
- **AND** the additional viewport input SHALL NOT pan or zoom the page
- **AND** the active editing interaction SHALL complete or cancel through the
  existing interaction-scoped input routing policy

#### Scenario: Support laptop touchpad navigation
- **WHEN** the app receives trackpad pan or scale input from a laptop touchpad
- **THEN** two-finger scroll-style input SHALL pan the visible page
- **AND** pinch-style scale input SHALL zoom the visible page
- **AND** this viewport handling SHALL NOT require the user to switch away from
  the active pen, highlighter, eraser, or selection tool

#### Scenario: Support mouse viewport fallbacks
- **WHEN** the app receives mouse wheel input over the editor viewport
- **THEN** plain wheel input SHALL pan the viewport vertically
- **AND** Shift plus wheel input SHALL pan the viewport horizontally where the
  platform exposes the modifier state
- **AND** Ctrl/Cmd plus wheel or scroll input SHALL zoom the viewport
- **AND** mouse pointer drawing SHALL remain governed by the existing MVP input
  policy for desktop pointer fallback

#### Scenario: Keep the transformed page recoverable
- **WHEN** viewport pan or zoom changes the visible page transform
- **THEN** the workspace SHALL clamp the scale within defined minimum and maximum
  bounds
- **AND** the workspace SHALL prevent the page from being panned completely out
  of the reachable viewport
- **AND** the workspace SHALL provide a user-reachable reset or fit-to-page
  action that restores a usable page view
- **AND** the reset or fit action SHALL NOT mutate the note document or page
  history

#### Scenario: Keep editor overlays aligned with the transformed viewport
- **WHEN** the viewport is panned or zoomed
- **AND** collaboration preview strokes, screenshot-region selection, or editor
  overlays are visible
- **THEN** those overlays SHALL remain visually aligned with the transformed note
  page
- **AND** overlay hit testing SHALL use the same viewport-to-page coordinate
  mapping as canvas input
- **AND** screenshot-region capture SHALL describe the selected visible editor
  region without exposing raw stroke objects or mutating the note document
