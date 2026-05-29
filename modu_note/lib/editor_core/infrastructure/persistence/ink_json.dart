/// JSON-shaped map used by serializable ink-core contracts.
typedef JsonMap = Map<String, Object?>;

/// Result returned by one guarded JSON decode boundary.
class JsonDecodeResult<T> {
  /// Creates a successful guarded decode result.
  const JsonDecodeResult.success(this.value) : message = null;

  /// Creates a failed guarded decode result.
  const JsonDecodeResult.failure({required this.message}) : value = null;

  /// Decoded value when the guarded decode succeeded.
  final T? value;

  /// Human-readable failure detail when guarded decoding fails.
  final String? message;

  /// Whether the guarded decode succeeded.
  bool get isSuccess {
    return value != null;
  }
}

/// Guards one JSON decode boundary against malformed external payloads.
JsonDecodeResult<T> guardedJsonDecode<T>({
  required T Function() decode,
  required String malformedMessage,
}) {
  try {
    return JsonDecodeResult<T>.success(decode());
  } on ArgumentError {
    return JsonDecodeResult<T>.failure(message: malformedMessage);
  } on FormatException {
    return JsonDecodeResult<T>.failure(message: malformedMessage);
  } on StateError {
    return JsonDecodeResult<T>.failure(message: malformedMessage);
  } on TypeError {
    return JsonDecodeResult<T>.failure(message: malformedMessage);
  }
}

/// Reads a JSON map from a loosely typed object.
JsonMap jsonMap(Object? value) {
  return Map<String, Object?>.from(value! as Map<Object?, Object?>);
}

/// Reads a JSON list from a loosely typed object.
List<Object?> jsonList(Object? value) {
  return List<Object?>.from(value! as List<Object?>);
}

/// Reads a string field from a JSON payload.
String jsonString(Object? value) {
  return value! as String;
}

/// Reads an integer field from a JSON payload.
int jsonInt(Object? value) {
  return (value! as num).toInt();
}

/// Reads a floating-point field from a JSON payload.
double jsonDouble(Object? value) {
  return (value! as num).toDouble();
}
