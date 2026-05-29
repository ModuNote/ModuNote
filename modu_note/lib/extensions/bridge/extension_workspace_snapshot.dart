import 'package:modu_note/editor_core/session/ink_editor_controller.dart';
import 'package:modu_note/editor_core/domain/entities/ink_tool.dart';

/// Approved first-stage workspace snapshot fields.
abstract final class ExtensionSnapshotFields {
  /// Current document id.
  static const String documentId = 'documentId';

  /// Current active page id.
  static const String pageId = 'pageId';

  /// Current document revision.
  static const String documentRevision = 'documentRevision';

  /// Current active editor tool.
  static const String activeTool = 'activeTool';

  /// Whether undo is available.
  static const String canUndo = 'canUndo';

  /// Whether redo is available.
  static const String canRedo = 'canRedo';

  /// All supported first-stage snapshot fields.
  static const Set<String> allowed = <String>{
    documentId,
    pageId,
    documentRevision,
    activeTool,
    canUndo,
    canRedo,
  };
}

/// Reads the approved extension snapshot fields from the active editor.
class ExtensionWorkspaceSnapshotReader {
  /// Creates a snapshot reader.
  const ExtensionWorkspaceSnapshotReader({required this.controller});

  /// Active editor controller.
  final InkEditorController controller;

  /// Reads only the requested approved fields.
  Map<String, Object?> readSnapshot(Iterable<String> fields) {
    final InkEditorUiState uiState = controller.uiStateListenable.value;
    final Map<String, Object?> snapshot = <String, Object?>{};
    for (final String field in fields) {
      switch (field) {
        case ExtensionSnapshotFields.documentId:
          snapshot[field] = controller.document.id;
          break;
        case ExtensionSnapshotFields.pageId:
          snapshot[field] = controller.activePageId;
          break;
        case ExtensionSnapshotFields.documentRevision:
          snapshot[field] = controller.documentRevision;
          break;
        case ExtensionSnapshotFields.activeTool:
          snapshot[field] = _toolSnapshotValue(uiState.selectedTool);
          break;
        case ExtensionSnapshotFields.canUndo:
          snapshot[field] = uiState.canUndo;
          break;
        case ExtensionSnapshotFields.canRedo:
          snapshot[field] = uiState.canRedo;
          break;
      }
    }
    return Map<String, Object?>.unmodifiable(snapshot);
  }

  String _toolSnapshotValue(InkTool tool) {
    return tool.name;
  }
}
