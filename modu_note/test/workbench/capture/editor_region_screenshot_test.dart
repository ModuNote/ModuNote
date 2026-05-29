import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/editor_core/rendering/ink_canvas.dart';
import 'package:modu_note/workbench/capture/editor_region_screenshot.dart';
import 'package:modu_note/workbench/capture/editor_region_screenshot_controller.dart';

/// Verifies editor-region screenshot selection and capture behavior.
void main() {
  test('normalizes a drag region to the visible editor viewport', () {
    final Rect region = normalizeEditorRegion(
      dragRect: const Rect.fromLTRB(-10, 70, 40, 10),
      viewportSize: const Size(100, 80),
    );

    expect(region, const Rect.fromLTRB(0, 10, 40, 70));
    expect(isNonEmptyScreenshotRegion(region), isTrue);
  });

  test('rejects unsupported request payloads', () {
    expect(
      () => EditorRegionScreenshotRequest.fromJson(<String, Object?>{
        'source': 'desktop',
      }),
      throwsA(isA<EditorRegionScreenshotException>()),
    );
  });

  testWidgets('cancels an active screenshot selection from the overlay', (
    WidgetTester tester,
  ) async {
    final EditorRegionScreenshotController controller =
        EditorRegionScreenshotController();
    addTearDown(controller.dispose);
    await _pumpCaptureSurface(tester, controller);

    final Future<EditorRegionScreenshot> request = controller
        .requestRegionScreenshot(const EditorRegionScreenshotRequest());
    await tester.pump();
    final Future<void> expectation = expectLater(
      request,
      throwsA(
        isA<EditorRegionScreenshotException>().having(
          (EditorRegionScreenshotException error) => error.code,
          'code',
          EditorRegionScreenshotFailureCode.cancelled,
        ),
      ),
    );
    expect(
      find.byKey(const Key('editor-region-screenshot-cancel-button')),
      findsOneWidget,
    );
    controller.cancelSelection();
    await tester.pump();
    await expectation;
  });

  testWidgets('captures selected editor pixels with metadata', (
    WidgetTester tester,
  ) async {
    final EditorRegionScreenshotController controller =
        EditorRegionScreenshotController(
          metadataReader: () {
            return (documentId: 'document-1', pageId: 'page-1');
          },
          now: () => DateTime.utc(2026, 5, 21),
          imageEncoder: _fakeEncoder(bytes: <int>[1, 2, 3, 4]),
        );
    addTearDown(controller.dispose);
    await _pumpCaptureSurface(tester, controller);

    final Future<EditorRegionScreenshot> request = controller
        .requestRegionScreenshot(const EditorRegionScreenshotRequest());
    await tester.pump();
    controller.startSelection(const Offset(20, 20));
    controller.updateSelection(const Offset(60, 50));
    await controller.completeSelection();
    await tester.pump();

    final EditorRegionScreenshot screenshot = await request;
    expect(screenshot.mimeType, 'image/png');
    expect(screenshot.width, greaterThan(0));
    expect(screenshot.height, greaterThan(0));
    expect(screenshot.documentId, 'document-1');
    expect(screenshot.pageId, 'page-1');
    expect(screenshot.dataUrl, startsWith('data:image/png;base64,'));
  });

  testWidgets('rejects captures that exceed the encoded size limit', (
    WidgetTester tester,
  ) async {
    final EditorRegionScreenshotController controller =
        EditorRegionScreenshotController(
          maxEncodedBytes: 1,
          imageEncoder: _fakeEncoder(bytes: <int>[1, 2, 3, 4]),
        );
    addTearDown(controller.dispose);
    await _pumpCaptureSurface(tester, controller);

    final Future<EditorRegionScreenshot> request = controller
        .requestRegionScreenshot(const EditorRegionScreenshotRequest());
    await tester.pump();
    final Future<void> expectation = expectLater(
      request,
      throwsA(
        isA<EditorRegionScreenshotException>().having(
          (EditorRegionScreenshotException error) => error.code,
          'code',
          EditorRegionScreenshotFailureCode.sizeLimitExceeded,
        ),
      ),
    );
    controller.startSelection(const Offset(10, 10));
    controller.updateSelection(const Offset(40, 40));
    await controller.completeSelection();
    await tester.pump();
    await expectation;
  });

  testWidgets('captures a selected visible region after viewport zoom', (
    WidgetTester tester,
  ) async {
    final EditorRegionScreenshotController controller =
        EditorRegionScreenshotController(
          imageEncoder: _fakeEncoder(bytes: <int>[5, 6, 7, 8]),
        );
    addTearDown(controller.dispose);
    await _pumpViewportCaptureSurface(tester, controller);

    final Rect viewportRect = tester.getRect(
      find.byKey(const Key('viewport-capture-content')),
    );
    await _zoomViewportWithWheel(tester: tester, position: viewportRect.center);

    final Future<EditorRegionScreenshot> request = controller
        .requestRegionScreenshot(const EditorRegionScreenshotRequest());
    await tester.pump();
    await tester.dragFrom(const Offset(24, 22), const Offset(54, 42));
    await tester.pumpAndSettle();

    final EditorRegionScreenshot screenshot = await request;
    expect(screenshot.width, greaterThan(0));
    expect(screenshot.height, greaterThan(0));
    expect(screenshot.mimeType, 'image/png');
  });
}

EditorRegionScreenshotImageEncoder _fakeEncoder({required List<int> bytes}) {
  return ({
    required RenderRepaintBoundary boundary,
    required Rect region,
    required double pixelRatio,
  }) async {
    return EncodedEditorRegionScreenshot(
      width: region.width.round(),
      height: region.height.round(),
      bytes: Uint8List.fromList(bytes),
    );
  };
}

Future<void> _pumpCaptureSurface(
  WidgetTester tester,
  EditorRegionScreenshotController controller,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 120,
          height: 100,
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              RepaintBoundary(
                key: controller.repaintBoundaryKey,
                child: const ColoredBox(color: Colors.white),
              ),
              EditorRegionScreenshotOverlay(controller: controller),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Pumps a viewport-wrapped capture surface with the overlay outside it.
Future<void> _pumpViewportCaptureSurface(
  WidgetTester tester,
  EditorRegionScreenshotController controller,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 120,
          height: 100,
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              InkCanvasViewport(
                repaintBoundaryKey: controller.repaintBoundaryKey,
                builder:
                    (
                      BuildContext context,
                      ValueChanged<bool> onEditingInteractionChanged,
                    ) {
                      return const ColoredBox(
                        key: Key('viewport-capture-content'),
                        color: Colors.white,
                      );
                    },
              ),
              EditorRegionScreenshotOverlay(controller: controller),
            ],
          ),
        ),
      ),
    ),
  );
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
