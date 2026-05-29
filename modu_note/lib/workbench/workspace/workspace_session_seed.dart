import 'package:modu_note/editor_core/domain/entities/ink_brush_style.dart';
import 'package:modu_note/editor_core/domain/entities/ink_eraser_mode.dart';
import 'package:modu_note/editor_core/domain/entities/ink_note_document.dart';
import 'package:modu_note/editor_core/domain/entities/ink_tool.dart';

/// Low-frequency restore payload used to seed a workspace session.
class WorkspaceSessionSeed {
  /// Creates a workspace session seed.
  const WorkspaceSessionSeed({
    this.initialDocument,
    this.initialTool = InkTool.pen,
    this.initialBrushStyle,
    this.initialEraserMode = InkEraserMode.segment,
  });

  /// Optional note document restored into the next editor session.
  final InkNoteDocument? initialDocument;

  /// Tool selected when the session becomes ready.
  final InkTool initialTool;

  /// Optional brush style restored for stroke-capable tools.
  final InkBrushStyle? initialBrushStyle;

  /// Eraser mode restored for the next session.
  final InkEraserMode initialEraserMode;
}
