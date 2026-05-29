/// Typed bridge request sent from an extension widget to the host.
class ExtensionBridgeRequest {
  /// Creates a bridge request.
  const ExtensionBridgeRequest({
    required this.requestId,
    required this.extensionId,
    required this.type,
    this.payload = const <String, Object?>{},
  });

  /// Request identifier used for response correlation.
  final String requestId;

  /// Sending extension identifier.
  final String extensionId;

  /// Bridge message type.
  final String type;

  /// JSON-safe request payload.
  final Map<String, Object?> payload;
}

/// Typed bridge response returned to an extension widget.
class ExtensionBridgeResponse {
  /// Creates a successful bridge response.
  const ExtensionBridgeResponse.success({
    required this.requestId,
    this.payload = const <String, Object?>{},
  }) : error = null;

  /// Creates a failed bridge response.
  const ExtensionBridgeResponse.failure({
    required this.requestId,
    required ExtensionBridgeError this.error,
  }) : payload = const <String, Object?>{};

  /// Request identifier used for response correlation.
  final String requestId;

  /// JSON-safe response payload.
  final Map<String, Object?> payload;

  /// Structured error when the request failed.
  final ExtensionBridgeError? error;

  /// Whether the response is successful.
  bool get isSuccess {
    return error == null;
  }
}

/// Structured bridge error.
class ExtensionBridgeError {
  /// Creates a structured bridge error.
  const ExtensionBridgeError({required this.code, required this.message});

  /// Stable error code.
  final String code;

  /// Redacted human-readable error message.
  final String message;
}

/// Host-to-widget message delivered through an active widget session.
class ExtensionBridgeHostMessage {
  /// Creates a host-to-widget message.
  const ExtensionBridgeHostMessage({
    required this.type,
    this.payload = const <String, Object?>{},
  });

  /// Host message type.
  final String type;

  /// JSON-safe host message payload.
  final Map<String, Object?> payload;
}
