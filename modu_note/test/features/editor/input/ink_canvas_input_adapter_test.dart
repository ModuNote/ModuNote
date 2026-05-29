import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/editor_core/session/ink_editor_controller.dart';
import 'package:modu_note/editor_core/domain/commands/ink_editor_command_result.dart';
import 'package:modu_note/editor_core/domain/entities/ink_tool.dart';
import 'package:modu_note/editor_core/input/ink_canvas_input_adapter.dart';

/// Verifies pointer-routing behavior for the canvas input adapter.
void main() {
  test('commits a stroke through the canvas input adapter', () {
    final InkEditorController controller = InkEditorController();
    addTearDown(controller.dispose);
    final InkCanvasInputAdapter adapter = InkCanvasInputAdapter(
      controller: controller,
    );

    adapter.handlePointerDown(
      pointerId: 1,
      kind: PointerDeviceKind.stylus,
      localPosition: const Offset(12, 16),
      timeStamp: Duration.zero,
    );
    adapter.handlePointerMove(
      pointerId: 1,
      kind: PointerDeviceKind.stylus,
      localPosition: const Offset(28, 40),
      timeStamp: const Duration(milliseconds: 8),
      pressure: 0.7,
      tilt: 0.2,
      orientation: 0.1,
    );
    adapter.handlePointerUp(
      pointerId: 1,
      kind: PointerDeviceKind.stylus,
      localPosition: const Offset(48, 56),
      timeStamp: const Duration(milliseconds: 16),
      pressure: 0.8,
      tilt: 0.25,
      orientation: 0.15,
    );

    expect(controller.currentPage.strokes, hasLength(1));
  });

  test(
    'routes selection taps through the adapter without starting a stroke',
    () {
      final InkEditorController controller = InkEditorController();
      addTearDown(controller.dispose);
      final InkCanvasInputAdapter adapter = InkCanvasInputAdapter(
        controller: controller,
      );

      adapter.handlePointerDown(
        pointerId: 1,
        kind: PointerDeviceKind.stylus,
        localPosition: const Offset(32, 32),
        timeStamp: Duration.zero,
      );
      adapter.handlePointerMove(
        pointerId: 1,
        kind: PointerDeviceKind.stylus,
        localPosition: const Offset(56, 56),
        timeStamp: const Duration(milliseconds: 8),
        pressure: 0.7,
        tilt: 0.2,
        orientation: 0.1,
      );
      adapter.handlePointerUp(
        pointerId: 1,
        kind: PointerDeviceKind.stylus,
        localPosition: const Offset(72, 72),
        timeStamp: const Duration(milliseconds: 16),
        pressure: 0.8,
        tilt: 0.25,
        orientation: 0.15,
      );

      final String committedStrokeId = controller.currentPage.strokes.single.id;
      controller.selectTool(InkTool.selection);

      adapter.handlePointerDown(
        pointerId: 2,
        kind: PointerDeviceKind.stylus,
        localPosition: const Offset(56, 56),
        timeStamp: const Duration(milliseconds: 24),
      );
      adapter.handlePointerUp(
        pointerId: 2,
        kind: PointerDeviceKind.stylus,
        localPosition: const Offset(56, 56),
        timeStamp: const Duration(milliseconds: 32),
        pressure: 0.0,
        tilt: 0.0,
        orientation: 0.0,
      );

      expect(controller.currentPage.strokes, hasLength(1));
      expect(controller.isStrokeSelected(committedStrokeId), isTrue);
    },
  );

  test(
    'clears an active stroke when pointer cancel is routed through the adapter',
    () {
      final InkEditorController controller = InkEditorController();
      addTearDown(controller.dispose);
      final InkCanvasInputAdapter adapter = InkCanvasInputAdapter(
        controller: controller,
      );

      adapter.handlePointerDown(
        pointerId: 1,
        kind: PointerDeviceKind.stylus,
        localPosition: const Offset(12, 16),
        timeStamp: Duration.zero,
      );
      adapter.handlePointerMove(
        pointerId: 1,
        kind: PointerDeviceKind.stylus,
        localPosition: const Offset(28, 40),
        timeStamp: const Duration(milliseconds: 8),
        pressure: 0.7,
        tilt: 0.2,
        orientation: 0.1,
      );

      adapter.handlePointerCancel(pointerId: 1);

      expect(controller.currentPage.strokes, isEmpty);
      expect(controller.activeStrokePoints, isEmpty);

      final InkEditorCommandResult restartedStroke = controller
          .handlePointerDown(
            pointerId: 2,
            kind: PointerDeviceKind.stylus,
            localPosition: const Offset(20, 24),
            timeStamp: const Duration(milliseconds: 16),
          );
      expect(restartedStroke.isApplied, isTrue);
    },
  );

  test('preserves the pointer-down interaction mode across a tool switch', () {
    final InkEditorController controller = InkEditorController();
    addTearDown(controller.dispose);
    final InkCanvasInputAdapter adapter = InkCanvasInputAdapter(
      controller: controller,
    );

    adapter.handlePointerDown(
      pointerId: 1,
      kind: PointerDeviceKind.stylus,
      localPosition: const Offset(12, 16),
      timeStamp: Duration.zero,
    );
    adapter.handlePointerMove(
      pointerId: 1,
      kind: PointerDeviceKind.stylus,
      localPosition: const Offset(28, 40),
      timeStamp: const Duration(milliseconds: 8),
      pressure: 0.7,
      tilt: 0.2,
      orientation: 0.1,
    );

    controller.selectTool(InkTool.selection);

    adapter.handlePointerMove(
      pointerId: 1,
      kind: PointerDeviceKind.stylus,
      localPosition: const Offset(48, 56),
      timeStamp: const Duration(milliseconds: 16),
      pressure: 0.8,
      tilt: 0.25,
      orientation: 0.15,
    );
    adapter.handlePointerUp(
      pointerId: 1,
      kind: PointerDeviceKind.stylus,
      localPosition: const Offset(64, 72),
      timeStamp: const Duration(milliseconds: 24),
      pressure: 0.85,
      tilt: 0.3,
      orientation: 0.2,
    );

    expect(controller.selectedTool, equals(InkTool.selection));
    expect(controller.currentPage.strokes, hasLength(1));
    expect(controller.activeStrokePoints, isEmpty);
    expect(controller.selectedStrokeIds, isEmpty);
  });

  test('rejects touch input for eraser interactions during the MVP stage', () {
    final InkEditorController controller = InkEditorController();
    addTearDown(controller.dispose);
    final InkCanvasInputAdapter adapter = InkCanvasInputAdapter(
      controller: controller,
    );

    adapter.handlePointerDown(
      pointerId: 1,
      kind: PointerDeviceKind.stylus,
      localPosition: const Offset(12, 16),
      timeStamp: Duration.zero,
    );
    adapter.handlePointerUp(
      pointerId: 1,
      kind: PointerDeviceKind.stylus,
      localPosition: const Offset(48, 56),
      timeStamp: const Duration(milliseconds: 16),
      pressure: 0.8,
      tilt: 0.25,
      orientation: 0.15,
    );

    controller.selectTool(InkTool.eraser);

    adapter.handlePointerDown(
      pointerId: 2,
      kind: PointerDeviceKind.touch,
      localPosition: const Offset(28, 36),
      timeStamp: const Duration(milliseconds: 24),
    );
    adapter.handlePointerUp(
      pointerId: 2,
      kind: PointerDeviceKind.touch,
      localPosition: const Offset(28, 36),
      timeStamp: const Duration(milliseconds: 32),
      pressure: 0.0,
      tilt: 0.0,
      orientation: 0.0,
    );

    expect(controller.currentPage.strokes, hasLength(1));
  });

  test(
    'rejects touch input for selection interactions during the MVP stage',
    () {
      final InkEditorController controller = InkEditorController();
      addTearDown(controller.dispose);
      final InkCanvasInputAdapter adapter = InkCanvasInputAdapter(
        controller: controller,
      );

      adapter.handlePointerDown(
        pointerId: 1,
        kind: PointerDeviceKind.stylus,
        localPosition: const Offset(12, 16),
        timeStamp: Duration.zero,
      );
      adapter.handlePointerUp(
        pointerId: 1,
        kind: PointerDeviceKind.stylus,
        localPosition: const Offset(48, 56),
        timeStamp: const Duration(milliseconds: 16),
        pressure: 0.8,
        tilt: 0.25,
        orientation: 0.15,
      );

      final String committedStrokeId = controller.currentPage.strokes.single.id;
      controller.selectTool(InkTool.selection);

      adapter.handlePointerDown(
        pointerId: 2,
        kind: PointerDeviceKind.touch,
        localPosition: const Offset(28, 36),
        timeStamp: const Duration(milliseconds: 24),
      );
      adapter.handlePointerUp(
        pointerId: 2,
        kind: PointerDeviceKind.touch,
        localPosition: const Offset(28, 36),
        timeStamp: const Duration(milliseconds: 32),
        pressure: 0.0,
        tilt: 0.0,
        orientation: 0.0,
      );

      expect(controller.isStrokeSelected(committedStrokeId), isFalse);
    },
  );
}
