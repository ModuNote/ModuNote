import 'package:modu_note/editor_core/infrastructure/persistence/ink_json.dart';

/// Describes the destructive behavior of the eraser tool.
enum InkEraserMode {
  /// Removes only the intersecting segment from a committed stroke.
  segment,

  /// Removes the entire targeted stroke.
  stroke,
}

/// Serialization helpers for [InkEraserMode].
extension InkEraserModeSerialization on InkEraserMode {
  /// Converts the mode into a JSON-safe value.
  String toJsonValue() {
    return name;
  }

  /// Human-readable label for UI controls.
  String get label {
    switch (this) {
      case InkEraserMode.segment:
        return 'Segment';
      case InkEraserMode.stroke:
        return 'Stroke';
    }
  }
}

/// Restores an [InkEraserMode] from a JSON payload.
InkEraserMode inkEraserModeFromJson(Object? value) {
  final String modeName = jsonString(value);
  return InkEraserMode.values.firstWhere(
    (InkEraserMode mode) => mode.name == modeName,
  );
}
