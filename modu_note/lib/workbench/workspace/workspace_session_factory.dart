import 'package:modu_note/editor_core/domain/entities/ink_eraser_mode.dart';
import 'package:modu_note/editor_core/domain/entities/ink_tool.dart';
import 'package:modu_note/editor_core/infrastructure/runtime/ink_editor_event_runtime.dart';
import 'package:modu_note/editor_core/session/ink_editor_controller.dart';
import 'package:modu_note/workbench/workspace/workspace_session_handle.dart';
import 'package:modu_note/workbench/workspace/workspace_session_seed.dart';

/// Synchronous factory that creates a fully initialized workspace session.
typedef WorkspaceSessionFactory =
    WorkspaceSessionHandle Function({WorkspaceSessionSeed? seed});

/// Creates the default blank-note workspace session for app boot.
WorkspaceSessionHandle createDefaultWorkspaceSession({
  WorkspaceSessionSeed? seed,
}) {
  final InkEditorEventRuntime eventRuntime = StreamInkEditorEventRuntime();
  final InkEditorController controller = InkEditorController(
    initialDocument: seed?.initialDocument,
    initialTool: seed?.initialTool ?? controllerDefaultTool,
    eventRuntime: eventRuntime,
    rawTraceCaptureEnabled: true,
  );
  _applySessionSeed(controller: controller, seed: seed);
  return WorkspaceSessionHandle.owned(
    controller: controller,
    eventRuntime: eventRuntime,
    disposeCallback: () {
      controller.dispose();
      eventRuntime.dispose();
    },
  );
}

/// Default tool used when no explicit restore seed is provided.
const InkTool controllerDefaultTool = InkTool.pen;

void _applySessionSeed({
  required InkEditorController controller,
  required WorkspaceSessionSeed? seed,
}) {
  if (seed == null) {
    return;
  }
  if (seed.initialBrushStyle != null) {
    controller.updateBrushStyle(brushStyle: seed.initialBrushStyle!);
  }
  final InkEraserMode effectiveEraserMode = _effectiveInitialEraserMode(seed);
  if (controller.selectedEraserMode != effectiveEraserMode) {
    controller.setEraserMode(effectiveEraserMode);
  }
}

/// Resolves the eraser mode policy used when restoring a workspace session.
InkEraserMode _effectiveInitialEraserMode(WorkspaceSessionSeed seed) {
  if (seed.initialTool == InkTool.eraser) {
    return InkEraserMode.stroke;
  }
  return seed.initialEraserMode;
}
