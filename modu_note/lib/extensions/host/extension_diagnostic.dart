/// Severity for an extension host diagnostic.
enum ExtensionDiagnosticLevel {
  /// Informational diagnostic.
  info,

  /// Warning diagnostic.
  warning,

  /// Error diagnostic.
  error,
}

/// Diagnostic emitted by extension discovery, bridge, or widget hosting.
class ExtensionDiagnostic {
  /// Creates an extension diagnostic.
  const ExtensionDiagnostic({
    required this.extensionId,
    required this.level,
    required this.reason,
    required this.message,
    this.packageName,
  });

  /// Extension id when known.
  final String extensionId;

  /// Optional npm package name.
  final String? packageName;

  /// Diagnostic severity.
  final ExtensionDiagnosticLevel level;

  /// Stable reason used by tests and troubleshooting.
  final String reason;

  /// Redacted human-readable diagnostic message.
  final String message;
}
