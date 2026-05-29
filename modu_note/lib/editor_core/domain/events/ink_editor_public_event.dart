import 'package:modu_note/editor_core/domain/events/ink_editor_event_scope.dart';
import 'package:modu_note/editor_core/infrastructure/persistence/ink_json.dart';

/// Serializable domain event emitted from the editor core boundary.
class InkEditorPublicEvent {
  /// Creates a versioned public editor event.
  InkEditorPublicEvent({
    required this.eventId,
    required this.eventName,
    required this.eventVersion,
    required this.eventScope,
    required Map<String, String> entityIds,
    required this.occurredAt,
    required this.source,
    required Map<String, Object?> payload,
    this.documentRevision,
    this.sequenceInMutation = 0,
    this.actorId,
    this.sessionId,
    this.causationId,
    this.correlationId,
  }) : entityIds = Map<String, String>.unmodifiable(entityIds),
       payload = Map<String, Object?>.unmodifiable(payload);

  /// Stable event identifier exposed to future listeners.
  final String eventId;

  /// Stable event name exposed to future listeners.
  final String eventName;

  /// Event contract version used for future compatibility.
  final int eventVersion;

  /// Scope that tells consumers whether the event is durable or session-only.
  final InkEditorEventScope eventScope;

  /// Relevant document entity identifiers carried by the event.
  final Map<String, String> entityIds;

  /// Timestamp when the core event occurred.
  final DateTime occurredAt;

  /// Source label describing where the action originated.
  final String source;

  /// Monotonic revision for durable document mutations.
  final int? documentRevision;

  /// Stable ordering index when one mutation emits multiple public events.
  final int sequenceInMutation;

  /// Optional actor identifier for future multi-actor workflows.
  final String? actorId;

  /// Optional session identifier for the emitting editor session.
  final String? sessionId;

  /// Optional originating event identifier for replay or transport workflows.
  final String? causationId;

  /// Optional correlation identifier for multi-step integration flows.
  final String? correlationId;

  /// Event-specific serializable payload.
  final JsonMap payload;

  /// Converts the public event into a JSON payload.
  JsonMap toJson() {
    return <String, Object?>{
      'eventId': eventId,
      'eventName': eventName,
      'eventVersion': eventVersion,
      'eventScope': eventScope.toJsonValue(),
      'entityIds': entityIds,
      'occurredAt': occurredAt.toIso8601String(),
      'source': source,
      'documentRevision': documentRevision,
      'sequenceInMutation': sequenceInMutation,
      'actorId': actorId,
      'sessionId': sessionId,
      'causationId': causationId,
      'correlationId': correlationId,
      'payload': payload,
    };
  }

  /// Restores a public event from a JSON payload.
  factory InkEditorPublicEvent.fromJson(JsonMap json) {
    return InkEditorPublicEvent(
      eventId: jsonString(json['eventId']),
      eventName: jsonString(json['eventName']),
      eventVersion: jsonInt(json['eventVersion']),
      eventScope: inkEditorEventScopeFromJson(json['eventScope']),
      entityIds: Map<String, String>.from(jsonMap(json['entityIds'])),
      occurredAt: DateTime.parse(jsonString(json['occurredAt'])),
      source: jsonString(json['source']),
      documentRevision: json['documentRevision'] == null
          ? null
          : jsonInt(json['documentRevision']),
      sequenceInMutation: json['sequenceInMutation'] == null
          ? 0
          : jsonInt(json['sequenceInMutation']),
      actorId: json['actorId'] as String?,
      sessionId: json['sessionId'] as String?,
      causationId: json['causationId'] as String?,
      correlationId: json['correlationId'] as String?,
      payload: jsonMap(json['payload']),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is InkEditorPublicEvent &&
        other.eventId == eventId &&
        other.eventName == eventName &&
        other.eventVersion == eventVersion &&
        other.eventScope == eventScope &&
        _mapEquals<String, String>(other.entityIds, entityIds) &&
        other.occurredAt == occurredAt &&
        other.source == source &&
        other.documentRevision == documentRevision &&
        other.sequenceInMutation == sequenceInMutation &&
        other.actorId == actorId &&
        other.sessionId == sessionId &&
        other.causationId == causationId &&
        other.correlationId == correlationId &&
        _mapEquals<String, Object?>(other.payload, payload);
  }

  @override
  int get hashCode {
    return Object.hash(
      eventId,
      eventName,
      eventVersion,
      eventScope,
      Object.hashAllUnordered(entityIds.entries),
      occurredAt,
      source,
      documentRevision,
      sequenceInMutation,
      actorId,
      sessionId,
      causationId,
      correlationId,
      Object.hashAllUnordered(payload.entries),
    );
  }
}

bool _mapEquals<T, U>(Map<T, U> left, Map<T, U> right) {
  if (identical(left, right)) {
    return true;
  }
  if (left.length != right.length) {
    return false;
  }
  for (final MapEntry<T, U> entry in left.entries) {
    if (!right.containsKey(entry.key) || right[entry.key] != entry.value) {
      return false;
    }
  }
  return true;
}
