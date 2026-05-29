import 'package:modu_note/editor_core/domain/entities/ink_brush_style.dart';
import 'package:modu_note/editor_core/infrastructure/persistence/ink_json.dart';
import 'package:modu_note/editor_core/domain/entities/ink_object_type.dart';
import 'package:modu_note/editor_core/domain/entities/ink_stroke_point.dart';

/// Persisted stroke object stored inside a note page.
class InkStroke {
  /// Creates a persisted stroke.
  InkStroke({
    required this.id,
    required this.createdAt,
    required List<InkStrokePoint> points,
    required this.brushStyle,
    this.objectType = InkObjectType.stroke,
  }) : points = List<InkStrokePoint>.unmodifiable(points);

  /// Stable stroke identifier.
  final String id;

  /// Persisted object type marker.
  final InkObjectType objectType;

  /// Creation timestamp for future ordering or replay.
  final DateTime createdAt;

  /// Logical page-space samples stored with the stroke.
  final List<InkStrokePoint> points;

  /// Brush snapshot used to redraw the stroke later.
  final InkBrushStyle brushStyle;

  /// Returns a translated copy of the stroke.
  InkStroke translate({required double dx, required double dy}) {
    return InkStroke(
      id: id,
      objectType: objectType,
      createdAt: createdAt,
      points: points
          .map((InkStrokePoint point) {
            return point.translate(dx: dx, dy: dy);
          })
          .toList(growable: false),
      brushStyle: brushStyle,
    );
  }

  /// Converts the stroke into a JSON payload.
  JsonMap toJson() {
    return <String, Object?>{
      'id': id,
      'objectType': objectType.toJsonValue(),
      'createdAt': createdAt.toIso8601String(),
      'points': points.map((InkStrokePoint point) => point.toJson()).toList(),
      'brushStyle': brushStyle.toJson(),
    };
  }

  /// Restores a stroke from a JSON payload.
  factory InkStroke.fromJson(JsonMap json) {
    final List<InkStrokePoint> points = jsonList(
      json['points'],
    ).map((Object? value) => InkStrokePoint.fromJson(jsonMap(value))).toList();

    return InkStroke(
      id: jsonString(json['id']),
      objectType: inkObjectTypeFromJson(json['objectType']),
      createdAt: DateTime.parse(jsonString(json['createdAt'])),
      points: points,
      brushStyle: InkBrushStyle.fromJson(jsonMap(json['brushStyle'])),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is InkStroke &&
        other.id == id &&
        other.objectType == objectType &&
        other.createdAt == createdAt &&
        _listEquals<InkStrokePoint>(other.points, points) &&
        other.brushStyle == brushStyle;
  }

  @override
  int get hashCode {
    return Object.hash(
      id,
      objectType,
      createdAt,
      Object.hashAll(points),
      brushStyle,
    );
  }
}

bool _listEquals<T>(List<T> left, List<T> right) {
  if (identical(left, right)) {
    return true;
  }
  if (left.length != right.length) {
    return false;
  }
  for (int index = 0; index < left.length; index += 1) {
    if (left[index] != right[index]) {
      return false;
    }
  }
  return true;
}
