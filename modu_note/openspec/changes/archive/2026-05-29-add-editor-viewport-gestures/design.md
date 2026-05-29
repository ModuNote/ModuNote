## Context
The current editor uses a custom `Listener + CustomPaint` canvas. Pointer
events are translated from global viewport coordinates directly into canvas
local coordinates, and those coordinates become page-local stroke points. This
works while the page is fixed, but zooming or panning the visible page requires
an explicit transform boundary so viewport movement does not change durable
stroke geometry.

Flutter already provides gesture primitives for scale, pan, trackpad scroll,
pointer signal events, and `TransformationController`. The implementation
should use Flutter framework primitives rather than adding a new dependency.

## Goals
- Let users reposition and resize the visible note page on desktop, laptop,
  tablet, and stylus devices.
- Keep stylus input dedicated to handwriting and editing tools.
- Keep touch and trackpad gestures available for viewport navigation.
- Keep stored strokes in page-local logical coordinates.
- Keep viewport state session-local for this change.

## Non-Goals
- Persisting per-note viewport position or zoom.
- Adding keyboard-only canvas navigation.
- Adding multi-page continuous scrolling.
- Changing the document schema, stroke schema, undo/redo model, or public
  durable event contract.

## Decisions
- Add the viewport behavior outside `InkCanvas`, either as a new editor-core
  viewport widget or a focused workbench wrapper that owns a
  `TransformationController`.
- Feed pointer drawing positions to the existing input adapter in page-local
  coordinates by applying the inverse viewport transform before calling the
  current pointer handlers.
- Treat viewport pan and zoom as session UI state. It may be observable by
  local UI if needed, but it must not emit default document-scoped mutation
  events or create undo/redo entries.
- Lock the viewport transform while a stylus, inverted stylus, or allowed
  desktop pointer editing interaction is active so palm, touch, trackpad, and
  wheel input cannot shift the page beneath an in-progress stroke, eraser, or
  selection operation.
- Clamp viewport scale and translation to keep the page recoverable, and expose
  a reset or fit-to-page action that restores a usable view without mutating the
  document.
- Prefer gesture ownership by input kind:
  - Stylus and inverted stylus route to ink/editing tools.
  - Touch routes to viewport gestures.
  - Trackpad scroll and scale route to viewport gestures.
  - Mouse pointer drawing remains compatible with the existing MVP desktop
    fallback; mouse wheel signals route to viewport pan or zoom.

## Risks
- Flutter gesture recognizers can compete with raw pointer listeners. The
  implementation must ensure stylus sequences continue to reach the existing
  canvas input adapter.
- Existing screenshot-region selection and collaboration preview overlays depend
  on visible editor coordinates. Tests should verify these overlays still align
  with the transformed canvas or explicitly keep them scoped to the visible
  viewport.
- Viewport clamping needs careful tuning across compact and wide layouts so the
  page remains recoverable without preventing intentional close-up inspection.
- Trackpad behavior differs by platform. Tests should cover transform math and
  widget-level routing, with manual verification on macOS trackpad hardware.
