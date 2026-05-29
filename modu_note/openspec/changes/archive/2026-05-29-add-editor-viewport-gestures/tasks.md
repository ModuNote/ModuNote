## 1. Specification
- [x] 1.1 Review the approved gesture mapping before implementation.
- [x] 1.2 Confirm whether viewport state remains session-only for this change.

## 2. Implementation
- [x] 2.1 Add a typed, documented viewport transform owner for note canvas pan
  and zoom state.
- [x] 2.2 Wrap the note canvas with viewport gesture handling for touch,
  trackpad, wheel, and modifier-assisted zoom.
- [x] 2.3 Convert viewport input positions back into page-local coordinates
  before forwarding stylus or mouse drawing events to the existing input
  adapter.
- [x] 2.4 Preserve screenshot selection, collaboration preview, and page badge
  overlays so they remain coherent with the visible editor region.
- [x] 2.5 Lock viewport pan and zoom while an active stroke, eraser, or
  selection interaction is in progress.
- [x] 2.6 Clamp viewport scale and translation so the page remains recoverable.
- [x] 2.7 Add a reset or fit-to-page viewport action.

## 3. Tests
- [x] 3.1 Add widget tests proving touch or trackpad viewport gestures do not
  create committed strokes.
- [x] 3.2 Add tests proving stylus drawing still commits strokes after the
  viewport has been panned or zoomed.
- [x] 3.3 Add tests for wheel or scroll-driven pan and modifier-assisted zoom
  where Flutter test APIs can represent those inputs.
- [x] 3.4 Run focused Flutter tests for the workspace and editor input surface.
- [x] 3.5 Add tests for viewport clamping and reset behavior.
- [x] 3.6 Add widget tests proving screenshot selection remains aligned after
  viewport pan or zoom.
- [x] 3.7 Add tests or focused assertions for collaboration preview transform
  alignment where the existing test surface can cover it.

## 4. Validation
- [x] 4.1 Run `dart format` on changed Dart files.
- [x] 4.2 Run `flutter analyze`.
- [x] 4.3 Run the relevant `flutter test` targets.
- [x] 4.4 Manually verify macOS trackpad pan and pinch zoom if hardware is
  available.
