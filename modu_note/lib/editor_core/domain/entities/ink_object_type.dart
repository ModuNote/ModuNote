import 'package:modu_note/editor_core/infrastructure/persistence/ink_json.dart';

/// Identifies the persisted object category inside the note document.
enum InkObjectType {
  /// Top-level note document object.
  document,

  /// Single page object within the note document.
  page,

  /// Persisted stroke object within a page.
  stroke,
}

/// Serialization helpers for [InkObjectType].
extension InkObjectTypeSerialization on InkObjectType {
  /// Converts the object type into a JSON-safe value.
  String toJsonValue() {
    return name;
  }
}

/// Restores an [InkObjectType] from a JSON payload.
InkObjectType inkObjectTypeFromJson(Object? value) {
  final String typeName = jsonString(value);
  return InkObjectType.values.firstWhere(
    (InkObjectType type) => type.name == typeName,
  );
}
