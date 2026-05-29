import 'package:modu_note/editor_core/infrastructure/persistence/ink_json.dart';

/// Immutable hit-testing profile used by destructive erase targeting.
class InkEraseHitProfile {
  /// Creates an erase hit profile.
  const InkEraseHitProfile({required this.id, required this.radius});

  /// Default profile used by the essential pen workbench.
  const InkEraseHitProfile.standard() : id = 'standard', radius = 18.0;

  /// Stable profile identifier for diagnostics and future presets.
  final String id;

  /// Logical radius used to test whether a pointer intersects a stroke segment.
  final double radius;

  /// Converts the profile into a JSON payload.
  JsonMap toJson() {
    return <String, Object?>{'id': id, 'radius': radius};
  }

  /// Restores a hit profile from JSON.
  factory InkEraseHitProfile.fromJson(JsonMap json) {
    return InkEraseHitProfile(
      id: jsonString(json['id']),
      radius: jsonDouble(json['radius']),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is InkEraseHitProfile &&
        other.id == id &&
        other.radius == radius;
  }

  @override
  int get hashCode {
    return Object.hash(id, radius);
  }
}
