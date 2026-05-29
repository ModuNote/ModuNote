import 'package:flutter/gestures.dart';
import 'package:modu_note/editor_core/session/ink_editor_controller.dart';
import 'package:modu_note/editor_core/domain/commands/ink_editor_command_result.dart';
import 'package:modu_note/editor_core/domain/entities/ink_tool.dart';

/// Adapts canvas-local pointer input into editor-session mutations.
class InkCanvasInputAdapter {
  /// Creates a canvas input adapter for one editor session host.
  InkCanvasInputAdapter({required this.controller});

  /// Session-owned editor host used during the compatibility migration window.
  final InkEditorController controller;

  /// Pointer-scoped interaction sessions established on pointer-down.
  final Map<int, _InkCanvasInteractionSession> _activeInteractions =
      <int, _InkCanvasInteractionSession>{};

  /// Handles one pointer-down event translated into canvas-local coordinates.
  bool handlePointerDown({
    required int pointerId,
    required PointerDeviceKind kind,
    required Offset localPosition,
    required Duration timeStamp,
  }) {
    final InkTool selectedTool = controller.selectedTool;
    final _InkCanvasInteractionMode? interactionMode = _resolveInteractionMode(
      tool: selectedTool,
      kind: kind,
    );
    if (interactionMode == null) {
      _activeInteractions.remove(pointerId);
      return false;
    }
    final _InkCanvasInteractionSession interactionSession =
        _InkCanvasInteractionSession(mode: interactionMode);
    switch (interactionMode) {
      case _InkCanvasInteractionMode.stroke:
        final InkEditorCommandResult result = controller.handlePointerDown(
          pointerId: pointerId,
          kind: kind,
          localPosition: localPosition,
          timeStamp: timeStamp,
        );
        if (result.isApplied) {
          _activeInteractions[pointerId] = interactionSession;
          return true;
        }
        return false;
      case _InkCanvasInteractionMode.selection:
        _activeInteractions[pointerId] = interactionSession;
        return true;
      case _InkCanvasInteractionMode.eraser:
        _activeInteractions[pointerId] = interactionSession;
        controller.eraseAtPoint(localPosition: localPosition);
        return true;
    }
  }

  /// Handles one pointer-move event translated into canvas-local coordinates.
  void handlePointerMove({
    required int pointerId,
    required PointerDeviceKind kind,
    required Offset localPosition,
    required Duration timeStamp,
    required double pressure,
    required double tilt,
    required double orientation,
  }) {
    final _InkCanvasInteractionSession? interactionSession =
        _activeInteractions[pointerId];
    if (interactionSession == null ||
        interactionSession.mode != _InkCanvasInteractionMode.stroke) {
      return;
    }
    controller.handlePointerMove(
      pointerId: pointerId,
      kind: kind,
      localPosition: localPosition,
      timeStamp: timeStamp,
      pressure: pressure,
      tilt: tilt,
      orientation: orientation,
    );
  }

  /// Handles one pointer-up event translated into canvas-local coordinates.
  void handlePointerUp({
    required int pointerId,
    required PointerDeviceKind kind,
    required Offset localPosition,
    required Duration timeStamp,
    required double pressure,
    required double tilt,
    required double orientation,
  }) {
    final _InkCanvasInteractionSession? interactionSession = _activeInteractions
        .remove(pointerId);
    if (interactionSession == null) {
      return;
    }
    switch (interactionSession.mode) {
      case _InkCanvasInteractionMode.selection:
        controller.selectStrokeAtPoint(localPosition: localPosition);
        return;
      case _InkCanvasInteractionMode.eraser:
        return;
      case _InkCanvasInteractionMode.stroke:
        controller.handlePointerUp(
          pointerId: pointerId,
          kind: kind,
          localPosition: localPosition,
          timeStamp: timeStamp,
          pressure: pressure,
          tilt: tilt,
          orientation: orientation,
        );
        return;
    }
  }

  /// Handles one pointer-cancel event for the active interaction.
  void handlePointerCancel({required int pointerId}) {
    final _InkCanvasInteractionSession? interactionSession = _activeInteractions
        .remove(pointerId);
    if (interactionSession == null) {
      return;
    }
    if (interactionSession.mode == _InkCanvasInteractionMode.stroke) {
      controller.handlePointerCancel(pointerId: pointerId);
    }
  }

  _InkCanvasInteractionMode? _resolveInteractionMode({
    required InkTool tool,
    required PointerDeviceKind kind,
  }) {
    if (!controller.allowsPointerKind(kind)) {
      return null;
    }
    switch (tool) {
      case InkTool.eraser:
        return _InkCanvasInteractionMode.eraser;
      case InkTool.selection:
        return _InkCanvasInteractionMode.selection;
      case InkTool.idle:
        return null;
      case InkTool.pen:
      case InkTool.highlighter:
        return _InkCanvasInteractionMode.stroke;
    }
  }
}

/// Interaction mode established for one active canvas pointer sequence.
enum _InkCanvasInteractionMode {
  /// Routes the sequence through the controller-owned stroke lifecycle.
  stroke,

  /// Routes the sequence through selection hit testing on pointer-up.
  selection,

  /// Routes the sequence through immediate eraser mutation on pointer-down.
  eraser,
}

/// Pointer-scoped routing metadata for one active interaction.
class _InkCanvasInteractionSession {
  /// Creates one pointer-scoped interaction session.
  const _InkCanvasInteractionSession({required this.mode});

  /// Interaction mode locked at pointer-down time.
  final _InkCanvasInteractionMode mode;
}
