import 'package:modu_note/editor_core/infrastructure/persistence/ink_json.dart';

/// Represents the current editor tool selection.
enum InkTool {
  /// Draws committed handwriting strokes.
  pen,

  /// Draws transparent highlight strokes.
  highlighter,

  /// Erases existing committed strokes.
  eraser,

  /// Selects existing committed objects for later transforms.
  selection,

  /// Disables inking while keeping the editor session active.
  idle,
}

/// Serialization helpers for [InkTool].
extension InkToolSerialization on InkTool {
  /// Converts the tool into a JSON-safe value.
  String toJsonValue() {
    return name;
  }

  /// Human-readable label for UI controls.
  String get label {
    switch (this) {
      case InkTool.pen:
        return 'Pen';
      case InkTool.highlighter:
        return 'Highlighter';
      case InkTool.eraser:
        return 'Eraser';
      case InkTool.selection:
        return 'Select';
      case InkTool.idle:
        return 'Ink Off';
    }
  }
}

/// Restores an [InkTool] from a JSON payload.
InkTool inkToolFromJson(Object? value) {
  final String toolName = jsonString(value);
  return InkTool.values.firstWhere((InkTool tool) => tool.name == toolName);
}
