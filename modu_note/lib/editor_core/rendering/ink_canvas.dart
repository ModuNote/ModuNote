import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:modu_note/editor_core/domain/entities/ink_brush_style.dart';
import 'package:modu_note/editor_core/domain/entities/ink_stroke.dart';
import 'package:modu_note/editor_core/domain/entities/ink_stroke_point.dart';
import 'package:modu_note/editor_core/input/ink_canvas_input_adapter.dart';
import 'package:modu_note/editor_core/session/ink_editor_controller.dart';

/// Builds viewport-transformed editor content and receives edit-state changes.
typedef InkCanvasViewportContentBuilder =
    Widget Function(
      BuildContext context,
      ValueChanged<bool> onEditingInteractionChanged,
    );

/// Built-in page backgrounds supported by the layered ink canvas.
enum InkCanvasPaperTemplate {
  /// A clean blank page with no guide lines.
  blank,

  /// A wide ruled page with a left margin.
  ruled,

  /// A graph-paper page with square cells.
  grid,

  /// A dotted page for lightweight structure.
  dotted,
}

/// Layered drawing surface used by the blank-note workspace.
class InkCanvas extends StatefulWidget {
  /// Creates the layered ink canvas.
  const InkCanvas({
    required this.controller,
    this.paperTemplate = InkCanvasPaperTemplate.ruled,
    this.onEditingInteractionChanged,
    this.borderRadius = const BorderRadius.all(Radius.circular(28)),
    super.key,
  });

  /// Core editor controller that owns document and input state.
  final InkEditorController controller;

  /// Presentational paper template rendered behind committed strokes.
  final InkCanvasPaperTemplate paperTemplate;

  /// Notifies the viewport when pointer editing starts or ends.
  final ValueChanged<bool>? onEditingInteractionChanged;

  /// Corner radius used to clip the rendered paper surface.
  final BorderRadiusGeometry borderRadius;

  @override
  State<InkCanvas> createState() {
    return _InkCanvasState();
  }
}

class _InkCanvasState extends State<InkCanvas> {
  late InkCanvasInputAdapter _inputAdapter;
  final Set<int> _activeEditingPointers = <int>{};

  @override
  void initState() {
    super.initState();
    _inputAdapter = InkCanvasInputAdapter(controller: widget.controller);
  }

  @override
  void didUpdateWidget(covariant InkCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _setEditingInteractionActive(false);
      _activeEditingPointers.clear();
      _inputAdapter = InkCanvasInputAdapter(controller: widget.controller);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Builder(
      builder: (BuildContext canvasContext) {
        return Listener(
          key: const Key('ink-canvas'),
          behavior: HitTestBehavior.opaque,
          onPointerDown: (PointerDownEvent event) {
            final bool didStartEditing = _inputAdapter.handlePointerDown(
              pointerId: event.pointer,
              kind: event.kind,
              localPosition: _toLocal(canvasContext, event.position),
              timeStamp: event.timeStamp,
            );
            if (didStartEditing) {
              _activeEditingPointers.add(event.pointer);
              _setEditingInteractionActive(true);
            }
          },
          onPointerMove: (PointerMoveEvent event) {
            _inputAdapter.handlePointerMove(
              pointerId: event.pointer,
              kind: event.kind,
              localPosition: _toLocal(canvasContext, event.position),
              timeStamp: event.timeStamp,
              pressure: event.pressure,
              tilt: event.tilt,
              orientation: event.orientation,
            );
          },
          onPointerUp: (PointerUpEvent event) {
            _inputAdapter.handlePointerUp(
              pointerId: event.pointer,
              kind: event.kind,
              localPosition: _toLocal(canvasContext, event.position),
              timeStamp: event.timeStamp,
              pressure: event.pressure,
              tilt: event.tilt,
              orientation: event.orientation,
            );
            _removeEditingPointer(event.pointer);
          },
          onPointerCancel: (PointerCancelEvent event) {
            _inputAdapter.handlePointerCancel(pointerId: event.pointer);
            _removeEditingPointer(event.pointer);
          },
          child: RepaintBoundary(
            child: ClipRRect(
              borderRadius: widget.borderRadius,
              child: DecoratedBox(
                decoration: const BoxDecoration(color: Color(0xFFFDFBF6)),
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    CustomPaint(
                      key: ValueKey<String>(
                        'ink-background-layer-${widget.paperTemplate.name}',
                      ),
                      painter: _InkBackgroundPainter(
                        paperTemplate: widget.paperTemplate,
                      ),
                    ),
                    CustomPaint(
                      key: const Key('ink-committed-layer'),
                      painter: _CommittedStrokesPainter(
                        controller: widget.controller,
                      ),
                    ),
                    CustomPaint(
                      key: const Key('ink-active-layer'),
                      painter: _ActiveStrokePainter(
                        controller: widget.controller,
                      ),
                    ),
                    const CustomPaint(
                      key: Key('ink-overlay-layer'),
                      painter: _InkOverlayPainter(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Offset _toLocal(BuildContext context, Offset globalPosition) {
    final RenderBox renderBox = context.findRenderObject()! as RenderBox;
    return renderBox.globalToLocal(globalPosition);
  }

  void _removeEditingPointer(int pointerId) {
    if (!_activeEditingPointers.remove(pointerId)) {
      return;
    }
    if (_activeEditingPointers.isEmpty) {
      _setEditingInteractionActive(false);
    }
  }

  void _setEditingInteractionActive(bool isActive) {
    widget.onEditingInteractionChanged?.call(isActive);
  }
}

/// Session-local viewport transform for the visible ink canvas.
class InkCanvasViewportTransform {
  /// Creates a viewport transform snapshot.
  const InkCanvasViewportTransform({
    required this.scale,
    required this.translation,
  });

  /// Untransformed viewport state.
  static const InkCanvasViewportTransform identity = InkCanvasViewportTransform(
    scale: 1.0,
    translation: Offset.zero,
  );

  /// Uniform scale applied to page content.
  final double scale;

  /// Viewport-space translation applied after scaling.
  final Offset translation;

  /// Converts this snapshot into a Flutter transform matrix.
  Matrix4 toMatrix4() {
    return Matrix4.identity()
      ..translateByDouble(translation.dx, translation.dy, 0, 1)
      ..scaleByDouble(scale, scale, 1, 1);
  }

  /// Returns a copy with selected fields replaced.
  InkCanvasViewportTransform copyWith({double? scale, Offset? translation}) {
    return InkCanvasViewportTransform(
      scale: scale ?? this.scale,
      translation: translation ?? this.translation,
    );
  }
}

/// Adds session-local pan, zoom, and reset behavior around editor content.
class InkCanvasViewport extends StatefulWidget {
  /// Creates a viewport for transformed ink canvas content.
  const InkCanvasViewport({
    required this.repaintBoundaryKey,
    required this.builder,
    this.minScale = 1.0,
    this.maxScale = 4.0,
    super.key,
  }) : assert(minScale > 0),
       assert(maxScale >= minScale);

  /// Boundary that captures the visible transformed editor pixels.
  final GlobalKey repaintBoundaryKey;

  /// Builds content that should share the viewport transform.
  final InkCanvasViewportContentBuilder builder;

  /// Smallest allowed viewport scale.
  final double minScale;

  /// Largest allowed viewport scale.
  final double maxScale;

  @override
  State<InkCanvasViewport> createState() {
    return _InkCanvasViewportState();
  }
}

class _InkCanvasViewportState extends State<InkCanvasViewport> {
  static const double _wheelScaleFactor = 240;

  InkCanvasViewportTransform _transform = InkCanvasViewportTransform.identity;
  bool _isEditingInteractionActive = false;

  /// Whether the active trackpad sequence started while editing was locked.
  bool _ignoreActivePanZoomGesture = false;
  double _touchGestureScale = 1;
  double _panZoomStartScale = 1;
  Offset _panZoomStartFocalPoint = Offset.zero;
  Offset _panZoomStartScenePoint = Offset.zero;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final Size viewportSize = constraints.biggest;
        return Listener(
          key: const Key('ink-canvas-viewport'),
          behavior: HitTestBehavior.opaque,
          onPointerSignal: (PointerSignalEvent event) {
            _handlePointerSignal(event: event, viewportSize: viewportSize);
          },
          onPointerPanZoomStart: (PointerPanZoomStartEvent event) {
            _handlePointerPanZoomStart(event);
          },
          onPointerPanZoomUpdate: (PointerPanZoomUpdateEvent event) {
            _handlePointerPanZoomUpdate(
              event: event,
              viewportSize: viewportSize,
            );
          },
          onPointerPanZoomEnd: (PointerPanZoomEndEvent event) {
            _handlePointerPanZoomEnd(event);
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            supportedDevices: const <PointerDeviceKind>{
              PointerDeviceKind.touch,
            },
            onScaleStart: _isEditingInteractionActive
                ? null
                : (ScaleStartDetails details) {
                    _touchGestureScale = 1;
                  },
            onScaleUpdate: _isEditingInteractionActive
                ? null
                : (ScaleUpdateDetails details) {
                    _handleTouchScaleUpdate(
                      details: details,
                      viewportSize: viewportSize,
                    );
                  },
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                RepaintBoundary(
                  key: widget.repaintBoundaryKey,
                  child: ClipRect(
                    child: Transform(
                      alignment: Alignment.topLeft,
                      transform: _transform.toMatrix4(),
                      child: widget.builder(
                        context,
                        _setEditingInteractionActive,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 12,
                  right: 12,
                  child: _ViewportResetButton(onPressed: _resetViewport),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _setEditingInteractionActive(bool isActive) {
    if (_isEditingInteractionActive == isActive) {
      return;
    }
    setState(() {
      _isEditingInteractionActive = isActive;
    });
  }

  void _handleTouchScaleUpdate({
    required ScaleUpdateDetails details,
    required Size viewportSize,
  }) {
    final double scaleChange = details.scale / _touchGestureScale;
    _touchGestureScale = details.scale;
    if (scaleChange != 1) {
      _scaleAround(
        focalPoint: details.localFocalPoint,
        scaleChange: scaleChange,
        viewportSize: viewportSize,
      );
    }
    if (details.focalPointDelta != Offset.zero) {
      _translateBy(delta: details.focalPointDelta, viewportSize: viewportSize);
    }
  }

  void _handlePointerSignal({
    required PointerSignalEvent event,
    required Size viewportSize,
  }) {
    if (_isEditingInteractionActive || event is! PointerScrollEvent) {
      return;
    }
    final HardwareKeyboard keyboard = HardwareKeyboard.instance;
    final bool shouldZoom = keyboard.isControlPressed || keyboard.isMetaPressed;
    if (shouldZoom) {
      _scaleAround(
        focalPoint: event.localPosition,
        scaleChange: math.exp(-event.scrollDelta.dy / _wheelScaleFactor),
        viewportSize: viewportSize,
      );
      return;
    }
    final Offset scrollDelta = event.scrollDelta;
    final Offset panDelta = keyboard.isShiftPressed
        ? Offset(-scrollDelta.dy, 0)
        : -scrollDelta;
    _translateBy(delta: panDelta, viewportSize: viewportSize);
  }

  void _handlePointerPanZoomStart(PointerPanZoomStartEvent event) {
    _ignoreActivePanZoomGesture = _isEditingInteractionActive;
    if (_ignoreActivePanZoomGesture) {
      return;
    }
    _panZoomStartScale = _transform.scale;
    _panZoomStartFocalPoint = event.localPosition;
    _panZoomStartScenePoint = _toScene(event.localPosition);
  }

  void _handlePointerPanZoomUpdate({
    required PointerPanZoomUpdateEvent event,
    required Size viewportSize,
  }) {
    if (_isEditingInteractionActive || _ignoreActivePanZoomGesture) {
      return;
    }
    final double nextScale = (_panZoomStartScale * event.scale).clamp(
      widget.minScale,
      widget.maxScale,
    );
    final Offset scaledTranslation =
        _panZoomStartFocalPoint - _panZoomStartScenePoint * nextScale;
    final InkCanvasViewportTransform nextTransform = InkCanvasViewportTransform(
      scale: nextScale,
      translation: scaledTranslation + event.pan,
    );
    _setTransform(_clampTransform(nextTransform, viewportSize));
  }

  void _handlePointerPanZoomEnd(PointerPanZoomEndEvent event) {
    _ignoreActivePanZoomGesture = false;
  }

  void _scaleAround({
    required Offset focalPoint,
    required double scaleChange,
    required Size viewportSize,
  }) {
    final double currentScale = _transform.scale;
    final double nextScale = (currentScale * scaleChange).clamp(
      widget.minScale,
      widget.maxScale,
    );
    if (nextScale == currentScale) {
      return;
    }
    final Offset scenePoint = _toScene(focalPoint);
    final Offset nextTranslation = focalPoint - scenePoint * nextScale;
    _setTransform(
      _clampTransform(
        _transform.copyWith(scale: nextScale, translation: nextTranslation),
        viewportSize,
      ),
    );
  }

  void _translateBy({required Offset delta, required Size viewportSize}) {
    if (delta == Offset.zero) {
      return;
    }
    _setTransform(
      _clampTransform(
        _transform.copyWith(translation: _transform.translation + delta),
        viewportSize,
      ),
    );
  }

  Offset _toScene(Offset viewportPoint) {
    return (viewportPoint - _transform.translation) / _transform.scale;
  }

  InkCanvasViewportTransform _clampTransform(
    InkCanvasViewportTransform transform,
    Size viewportSize,
  ) {
    if (viewportSize.isEmpty) {
      return transform;
    }
    final double scale = transform.scale.clamp(
      widget.minScale,
      widget.maxScale,
    );
    final double contentWidth = viewportSize.width * scale;
    final double contentHeight = viewportSize.height * scale;
    final double minX = math.min(0, viewportSize.width - contentWidth);
    final double minY = math.min(0, viewportSize.height - contentHeight);
    final double dx = transform.translation.dx.clamp(minX, 0);
    final double dy = transform.translation.dy.clamp(minY, 0);
    return InkCanvasViewportTransform(
      scale: scale,
      translation: Offset(dx, dy),
    );
  }

  void _resetViewport() {
    _setTransform(InkCanvasViewportTransform.identity);
  }

  void _setTransform(InkCanvasViewportTransform transform) {
    if (_transform.scale == transform.scale &&
        _transform.translation == transform.translation) {
      return;
    }
    setState(() {
      _transform = transform;
    });
  }
}

/// Reset control for the session-local editor viewport.
class _ViewportResetButton extends StatelessWidget {
  /// Creates a compact viewport reset button.
  const _ViewportResetButton({required this.onPressed});

  /// Invoked when the viewport should return to its initial fit.
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xEFFFFFFF),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xFFE6DFD8)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Tooltip(
        message: 'Fit page',
        child: IconButton(
          key: const Key('editor-viewport-reset-button'),
          onPressed: onPressed,
          icon: const Icon(Icons.center_focus_strong_outlined),
        ),
      ),
    );
  }
}

class _InkBackgroundPainter extends CustomPainter {
  const _InkBackgroundPainter({required this.paperTemplate});

  final InkCanvasPaperTemplate paperTemplate;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paperPaint = Paint()..color = const Color(0xFFFDFBF6);
    canvas.drawRect(Offset.zero & size, paperPaint);

    switch (paperTemplate) {
      case InkCanvasPaperTemplate.blank:
        return;
      case InkCanvasPaperTemplate.ruled:
        _paintRuledTemplate(canvas, size);
        return;
      case InkCanvasPaperTemplate.grid:
        _paintGridTemplate(canvas, size);
        return;
      case InkCanvasPaperTemplate.dotted:
        _paintDottedTemplate(canvas, size);
        return;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return oldDelegate is! _InkBackgroundPainter ||
        oldDelegate.paperTemplate != paperTemplate;
  }

  /// Paints the default ruled template with a left margin guide.
  void _paintRuledTemplate(Canvas canvas, Size size) {
    final Paint linePaint = Paint()
      ..color = const Color(0xFFE5DED1)
      ..strokeWidth = 1;

    const double lineGap = 28;
    for (double dy = 40; dy < size.height; dy += lineGap) {
      canvas.drawLine(Offset(0, dy), Offset(size.width, dy), linePaint);
    }

    final Paint marginPaint = Paint()
      ..color = const Color(0xFFE3C9BD)
      ..strokeWidth = 2;
    canvas.drawLine(Offset(56, 0), Offset(56, size.height), marginPaint);
  }

  /// Paints a graph-paper template behind the active note.
  void _paintGridTemplate(Canvas canvas, Size size) {
    final Paint linePaint = Paint()
      ..color = const Color(0xFFD8E0EA)
      ..strokeWidth = 1;

    const double spacing = 28;
    for (double dx = 20; dx < size.width; dx += spacing) {
      canvas.drawLine(Offset(dx, 0), Offset(dx, size.height), linePaint);
    }
    for (double dy = 20; dy < size.height; dy += spacing) {
      canvas.drawLine(Offset(0, dy), Offset(size.width, dy), linePaint);
    }
  }

  /// Paints a dotted template behind the active note.
  void _paintDottedTemplate(Canvas canvas, Size size) {
    final Paint dotPaint = Paint()..color = const Color(0xFFC7D0D6);

    const double spacing = 28;
    for (double dx = 24; dx < size.width; dx += spacing) {
      for (double dy = 24; dy < size.height; dy += spacing) {
        canvas.drawCircle(Offset(dx, dy), 1.4, dotPaint);
      }
    }
  }
}

class _CommittedStrokesPainter extends CustomPainter {
  _CommittedStrokesPainter({required this.controller})
    : super(repaint: controller.canvasListenable);

  final InkEditorController controller;

  @override
  void paint(Canvas canvas, Size size) {
    final List<InkStroke> strokes = controller.currentPage.strokes;
    for (final InkStroke stroke in strokes) {
      if (controller.isStrokeSelected(stroke.id)) {
        _paintSelectionOutline(
          canvas: canvas,
          stroke: stroke,
          brushStyle: stroke.brushStyle,
        );
      }
      _paintStroke(
        canvas: canvas,
        stroke: stroke,
        brushStyle: stroke.brushStyle,
        opacityScale: 1.0,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CommittedStrokesPainter oldDelegate) {
    return oldDelegate.controller != controller;
  }
}

class _ActiveStrokePainter extends CustomPainter {
  _ActiveStrokePainter({required this.controller})
    : super(repaint: controller.canvasListenable);

  final InkEditorController controller;

  @override
  void paint(Canvas canvas, Size size) {
    final List<InkStrokePoint> points = controller.activeStrokePoints;
    final InkBrushStyle? brushStyle = controller.activeBrushStyle;
    if (points.isEmpty || brushStyle == null) {
      return;
    }

    final InkStroke activePreview = InkStroke(
      id: 'active-preview',
      createdAt: DateTime.fromMillisecondsSinceEpoch(0),
      points: points,
      brushStyle: brushStyle,
    );

    _paintStroke(
      canvas: canvas,
      stroke: activePreview,
      brushStyle: brushStyle,
      opacityScale: 0.85,
    );
  }

  @override
  bool shouldRepaint(covariant _ActiveStrokePainter oldDelegate) {
    return oldDelegate.controller != controller;
  }
}

class _InkOverlayPainter extends CustomPainter {
  const _InkOverlayPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final RRect frame = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(28),
    );
    final Paint framePaint = Paint()
      ..color = const Color(0x1F1F2A24)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawRRect(frame.deflate(0.75), framePaint);

    final TextPainter pageLabelPainter = TextPainter(
      text: const TextSpan(
        text: 'Page 1',
        style: TextStyle(
          color: Color(0xFF58645F),
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    pageLabelPainter.paint(canvas, const Offset(20, 18));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return false;
  }
}

void _paintStroke({
  required Canvas canvas,
  required InkStroke stroke,
  required InkBrushStyle brushStyle,
  required double opacityScale,
}) {
  if (stroke.points.isEmpty) {
    return;
  }

  final Paint paint = Paint()
    ..color = Color(
      brushStyle.colorValue,
    ).withValues(alpha: brushStyle.opacity * opacityScale)
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..strokeWidth = brushStyle.size;

  if (stroke.points.length == 1) {
    final InkStrokePoint point = stroke.points.first;
    canvas.drawCircle(Offset(point.x, point.y), brushStyle.size * 0.5, paint);
    return;
  }

  final Path path = Path()
    ..moveTo(stroke.points.first.x, stroke.points.first.y);
  for (int index = 1; index < stroke.points.length; index += 1) {
    final InkStrokePoint point = stroke.points[index];
    path.lineTo(point.x, point.y);
  }
  canvas.drawPath(path, paint);
}

void _paintSelectionOutline({
  required Canvas canvas,
  required InkStroke stroke,
  required InkBrushStyle brushStyle,
}) {
  final Paint outlinePaint = Paint()
    ..color = const Color(0x662F80ED)
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..strokeWidth = brushStyle.size + 8;

  if (stroke.points.isEmpty) {
    return;
  }
  if (stroke.points.length == 1) {
    final InkStrokePoint point = stroke.points.first;
    canvas.drawCircle(
      Offset(point.x, point.y),
      (brushStyle.size * 0.5) + 4,
      outlinePaint,
    );
    return;
  }

  final Path outlinePath = Path()
    ..moveTo(stroke.points.first.x, stroke.points.first.y);
  for (int index = 1; index < stroke.points.length; index += 1) {
    final InkStrokePoint point = stroke.points[index];
    outlinePath.lineTo(point.x, point.y);
  }
  canvas.drawPath(outlinePath, outlinePaint);
}
