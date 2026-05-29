import 'package:modu_note/editor_core/infrastructure/persistence/ink_json.dart';
import 'package:modu_note/editor_core/domain/entities/ink_tool.dart';

/// Immutable brush snapshot stored with each committed stroke.
class InkBrushStyle {
  /// Creates a committed brush style snapshot.
  const InkBrushStyle({
    required this.tool,
    required this.colorValue,
    required this.size,
    required this.opacity,
  });

  /// Creates the default pen brush used by the MVP workspace.
  const InkBrushStyle.pen()
    : tool = InkTool.pen,
      colorValue = 0xFF1F5C4F,
      size = 3.25,
      opacity = 1.0;

  /// Creates the default highlighter brush used by future workflows.
  const InkBrushStyle.highlighter()
    : tool = InkTool.highlighter,
      colorValue = 0xFFF2D36B,
      size = 9.0,
      opacity = 0.45;

  /// Tool identity captured with the stroke.
  final InkTool tool;

  /// Stored color value used for redrawing the stroke later.
  final int colorValue;

  /// Stored logical stroke width.
  final double size;

  /// Stored alpha value for future rendering and export.
  final double opacity;

  /// Returns a modified copy of the brush snapshot.
  InkBrushStyle copyWith({
    InkTool? tool,
    int? colorValue,
    double? size,
    double? opacity,
  }) {
    return InkBrushStyle(
      tool: tool ?? this.tool,
      colorValue: colorValue ?? this.colorValue,
      size: size ?? this.size,
      opacity: opacity ?? this.opacity,
    );
  }

  /// Converts the brush style into a JSON payload.
  JsonMap toJson() {
    return <String, Object?>{
      'tool': tool.toJsonValue(),
      'colorValue': colorValue,
      'size': size,
      'opacity': opacity,
    };
  }

  /// Restores a brush style from a JSON payload.
  factory InkBrushStyle.fromJson(JsonMap json) {
    return InkBrushStyle(
      tool: inkToolFromJson(json['tool']),
      colorValue: jsonInt(json['colorValue']),
      size: jsonDouble(json['size']),
      opacity: jsonDouble(json['opacity']),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is InkBrushStyle &&
        other.tool == tool &&
        other.colorValue == colorValue &&
        other.size == size &&
        other.opacity == opacity;
  }

  @override
  int get hashCode {
    return Object.hash(tool, colorValue, size, opacity);
  }
}
