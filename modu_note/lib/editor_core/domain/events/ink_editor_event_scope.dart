import 'package:modu_note/editor_core/infrastructure/persistence/ink_json.dart';

/// Scope assigned to a public editor event.
enum InkEditorEventScope {
  /// Durable document-level mutation or lifecycle event.
  document,

  /// Session-level editor state event that does not mutate document history.
  session,
}

/// Serialization helpers for [InkEditorEventScope].
extension InkEditorEventScopeSerialization on InkEditorEventScope {
  /// Converts the scope into a JSON-safe value.
  String toJsonValue() {
    return name;
  }
}

/// Restores an [InkEditorEventScope] from a JSON payload.
InkEditorEventScope inkEditorEventScopeFromJson(Object? value) {
  final String scopeName = jsonString(value);
  return InkEditorEventScope.values.firstWhere(
    (InkEditorEventScope scope) => scope.name == scopeName,
  );
}
