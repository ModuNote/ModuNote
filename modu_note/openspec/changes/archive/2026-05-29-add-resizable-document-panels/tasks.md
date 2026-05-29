## 1. Implementation
- [x] 1.1 Add session-local document panel width state to the document-first
      workspace layout.
- [x] 1.2 Add a visible drag handle on wide viewports for the left edge of the
      secondary panel sheet.
- [x] 1.3 Clamp resized widths to bounded minimum and maximum values derived
      from the current viewport.
- [x] 1.4 Reuse the resized width across first-party and extension panels in
      the active editor session.
- [x] 1.5 Preserve compact viewport behavior without introducing overlapping
      panel or toolbar controls.

## 2. Tests
- [x] 2.1 Add widget coverage that dragging the handle left widens the
      inspector panel.
- [x] 2.2 Add widget coverage that dragging the handle right clamps at the
      minimum panel width.
- [x] 2.3 Run focused workspace tests and `flutter analyze`.
