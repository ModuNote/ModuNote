import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/editor_core/rendering/ink_canvas.dart';

/// Verifies the shared transform behavior of the ink canvas viewport.
void main() {
  testWidgets('keeps transformed overlay layers aligned with content', (
    WidgetTester tester,
  ) async {
    await _pumpViewport(tester);

    final Rect initialContentRect = tester.getRect(
      find.byKey(const Key('viewport-content-layer')),
    );
    final Rect initialOverlayRect = tester.getRect(
      find.byKey(const Key('viewport-overlay-layer')),
    );
    expect(initialOverlayRect, initialContentRect);

    await _zoomViewportWithWheel(
      tester: tester,
      position: initialContentRect.center,
    );

    final Rect zoomedContentRect = tester.getRect(
      find.byKey(const Key('viewport-content-layer')),
    );
    final Rect zoomedOverlayRect = tester.getRect(
      find.byKey(const Key('viewport-overlay-layer')),
    );
    expect(zoomedContentRect.width, greaterThan(initialContentRect.width));
    expect(zoomedOverlayRect, zoomedContentRect);
  });

  testWidgets('zooms the viewport from a trackpad pan zoom sequence', (
    WidgetTester tester,
  ) async {
    await _pumpViewport(tester);

    final Rect initialContentRect = tester.getRect(
      find.byKey(const Key('viewport-content-layer')),
    );

    await _sendTrackpadPanZoom(
      tester: tester,
      position: initialContentRect.center,
      scale: 1.5,
    );

    final Rect zoomedContentRect = tester.getRect(
      find.byKey(const Key('viewport-content-layer')),
    );
    expect(zoomedContentRect.width, greaterThan(initialContentRect.width));
    expect(zoomedContentRect.height, greaterThan(initialContentRect.height));
  });

  testWidgets('ignores a trackpad sequence that started during editing', (
    WidgetTester tester,
  ) async {
    final ValueChanged<bool> setEditingInteractionActive = await _pumpViewport(
      tester,
    );

    final Rect initialContentRect = tester.getRect(
      find.byKey(const Key('viewport-content-layer')),
    );
    setEditingInteractionActive(true);
    await tester.pump();

    GestureBinding.instance.handlePointerEvent(
      PointerPanZoomStartEvent(position: initialContentRect.center),
    );
    GestureBinding.instance.handlePointerEvent(
      PointerPanZoomUpdateEvent(
        position: initialContentRect.center,
        scale: 1.2,
      ),
    );
    await tester.pump();
    setEditingInteractionActive(false);
    await tester.pump();
    GestureBinding.instance.handlePointerEvent(
      PointerPanZoomUpdateEvent(
        position: initialContentRect.center,
        scale: 2,
        pan: const Offset(-60, -40),
      ),
    );
    GestureBinding.instance.handlePointerEvent(
      PointerPanZoomEndEvent(position: initialContentRect.center),
    );
    await tester.pumpAndSettle();

    final Rect lockedContentRect = tester.getRect(
      find.byKey(const Key('viewport-content-layer')),
    );
    expect(lockedContentRect.width, closeTo(initialContentRect.width, 0.1));
    expect(lockedContentRect.height, closeTo(initialContentRect.height, 0.1));
    expect(lockedContentRect.left, closeTo(initialContentRect.left, 0.1));
    expect(lockedContentRect.top, closeTo(initialContentRect.top, 0.1));
  });
}

/// Pumps a minimal viewport with a content layer and an overlay layer.
Future<ValueChanged<bool>> _pumpViewport(WidgetTester tester) async {
  final GlobalKey repaintBoundaryKey = GlobalKey();
  late ValueChanged<bool> setEditingInteractionActive;
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 320,
            height: 240,
            child: InkCanvasViewport(
              repaintBoundaryKey: repaintBoundaryKey,
              builder:
                  (
                    BuildContext context,
                    ValueChanged<bool> onEditingInteractionChanged,
                  ) {
                    setEditingInteractionActive = onEditingInteractionChanged;
                    return const Stack(
                      fit: StackFit.expand,
                      children: <Widget>[
                        ColoredBox(
                          key: Key('viewport-content-layer'),
                          color: Colors.white,
                        ),
                        IgnorePointer(
                          child: ColoredBox(
                            key: Key('viewport-overlay-layer'),
                            color: Color(0x3300FF00),
                          ),
                        ),
                      ],
                    );
                  },
            ),
          ),
        ),
      ),
    ),
  );
  return setEditingInteractionActive;
}

/// Zooms the viewport through the desktop modifier-wheel fallback.
Future<void> _zoomViewportWithWheel({
  required WidgetTester tester,
  required Offset position,
}) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  GestureBinding.instance.handlePointerEvent(
    PointerScrollEvent(
      kind: PointerDeviceKind.mouse,
      position: position,
      scrollDelta: const Offset(0, -240),
    ),
  );
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pumpAndSettle();
}

/// Sends one trackpad pan zoom gesture sequence over the viewport.
Future<void> _sendTrackpadPanZoom({
  required WidgetTester tester,
  required Offset position,
  required double scale,
  Offset pan = Offset.zero,
}) async {
  GestureBinding.instance.handlePointerEvent(
    PointerPanZoomStartEvent(position: position),
  );
  GestureBinding.instance.handlePointerEvent(
    PointerPanZoomUpdateEvent(position: position, scale: scale, pan: pan),
  );
  GestureBinding.instance.handlePointerEvent(
    PointerPanZoomEndEvent(position: position),
  );
  await tester.pumpAndSettle();
}
