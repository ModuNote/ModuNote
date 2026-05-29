import 'package:modu_note/editor_core/infrastructure/persistence/ink_json.dart';

/// Single sampled point within a stroke, expressed in page-local coordinates.
class InkStrokePoint {
  /// Creates a stroke point snapshot.
  const InkStrokePoint({
    required this.x,
    required this.y,
    required this.timeOffset,
    required this.pressure,
    required this.tilt,
    required this.orientation,
  });

  /// Logical horizontal coordinate in page space.
  final double x;

  /// Logical vertical coordinate in page space.
  final double y;

  /// Time elapsed since the beginning of the stroke.
  final Duration timeOffset;

  /// Optional normalized pressure value from supported stylus hardware.
  final double? pressure;

  /// Optional tilt value from supported stylus hardware.
  final double? tilt;

  /// Optional orientation value from supported stylus hardware.
  final double? orientation;

  /// Returns a translated copy of the point in page space.
  InkStrokePoint translate({required double dx, required double dy}) {
    return InkStrokePoint(
      x: x + dx,
      y: y + dy,
      timeOffset: timeOffset,
      pressure: pressure,
      tilt: tilt,
      orientation: orientation,
    );
  }

  /// Converts the point into a JSON payload.
  JsonMap toJson() {
    return <String, Object?>{
      'x': x,
      'y': y,
      'timeOffsetMicros': timeOffset.inMicroseconds,
      'pressure': pressure,
      'tilt': tilt,
      'orientation': orientation,
    };
  }

  /// Restores a stroke point from a JSON payload.
  factory InkStrokePoint.fromJson(JsonMap json) {
    return InkStrokePoint(
      x: jsonDouble(json['x']),
      y: jsonDouble(json['y']),
      timeOffset: Duration(microseconds: jsonInt(json['timeOffsetMicros'])),
      pressure: json['pressure'] == null ? null : jsonDouble(json['pressure']),
      tilt: json['tilt'] == null ? null : jsonDouble(json['tilt']),
      orientation: json['orientation'] == null
          ? null
          : jsonDouble(json['orientation']),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is InkStrokePoint &&
        other.x == x &&
        other.y == y &&
        other.timeOffset == timeOffset &&
        other.pressure == pressure &&
        other.tilt == tilt &&
        other.orientation == orientation;
  }

  @override
  int get hashCode {
    return Object.hash(x, y, timeOffset, pressure, tilt, orientation);
  }
}
