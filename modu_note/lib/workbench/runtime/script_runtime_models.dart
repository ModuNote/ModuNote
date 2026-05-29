/// Workbench script runtime domain models.
library;

/// Language supported by the workspace script runtime.
enum ScriptRuntimeLanguage {
  /// Python execution through a runtime host.
  python,

  /// JavaScript execution through a runtime host.
  javascript,
}

/// Display helpers for [ScriptRuntimeLanguage].
extension ScriptRuntimeLanguageLabel on ScriptRuntimeLanguage {
  /// User-visible language label.
  String get label {
    switch (this) {
      case ScriptRuntimeLanguage.python:
        return 'Python';
      case ScriptRuntimeLanguage.javascript:
        return 'JavaScript';
    }
  }

  /// Stable protocol identifier.
  String get protocolName {
    switch (this) {
      case ScriptRuntimeLanguage.python:
        return 'python';
      case ScriptRuntimeLanguage.javascript:
        return 'javascript';
    }
  }
}

/// Runtime lifecycle status exposed to workbench UI.
enum ScriptRuntimeStatus {
  /// No runtime host has been started.
  idle,

  /// A runtime host is being started.
  starting,

  /// A runtime host is available for execution.
  ready,

  /// A script execution is currently active.
  running,

  /// The active or latest execution was cancelled.
  cancelled,

  /// The active or latest execution timed out.
  timedOut,

  /// The runtime failed to start or execute.
  failed,

  /// The runtime has been disposed.
  disposed,
}

/// Type of structured output emitted by a runtime host.
enum ScriptRuntimeOutputType {
  /// User stdout output.
  stdout,

  /// User stderr output.
  stderr,

  /// Execution result output.
  result,

  /// Runtime diagnostic output.
  diagnostic,
}

/// Diagnostic severity emitted by runtime infrastructure.
enum ScriptRuntimeDiagnosticLevel {
  /// Informational diagnostic.
  info,

  /// Warning diagnostic.
  warning,

  /// Error diagnostic.
  error,
}

/// One structured runtime output entry.
class ScriptRuntimeOutputEntry {
  /// Creates a structured output entry.
  const ScriptRuntimeOutputEntry({
    required this.type,
    required this.message,
    required this.executionId,
    this.level,
  });

  /// Output stream or semantic type.
  final ScriptRuntimeOutputType type;

  /// User-visible output message.
  final String message;

  /// Execution identifier associated with this entry.
  final String executionId;

  /// Optional diagnostic level.
  final ScriptRuntimeDiagnosticLevel? level;

  /// Creates an output entry from protocol parameters.
  factory ScriptRuntimeOutputEntry.fromProtocol(Map<dynamic, dynamic> params) {
    final String stream = params['stream']?.toString() ?? 'stdout';
    return ScriptRuntimeOutputEntry(
      type: _outputTypeFromProtocol(stream),
      message: params['text']?.toString() ?? '',
      executionId: params['executionId']?.toString() ?? '',
    );
  }

  static ScriptRuntimeOutputType _outputTypeFromProtocol(String stream) {
    switch (stream) {
      case 'stderr':
        return ScriptRuntimeOutputType.stderr;
      case 'result':
        return ScriptRuntimeOutputType.result;
      case 'diagnostic':
        return ScriptRuntimeOutputType.diagnostic;
      case 'stdout':
      default:
        return ScriptRuntimeOutputType.stdout;
    }
  }
}

/// Structured diagnostic emitted by runtime infrastructure.
class ScriptRuntimeDiagnostic {
  /// Creates a runtime diagnostic.
  const ScriptRuntimeDiagnostic({
    required this.level,
    required this.message,
    this.executionId,
  });

  /// Diagnostic severity.
  final ScriptRuntimeDiagnosticLevel level;

  /// Redacted diagnostic message.
  final String message;

  /// Optional execution identifier.
  final String? executionId;

  /// Converts this diagnostic into an output entry.
  ScriptRuntimeOutputEntry toOutputEntry({
    required String fallbackExecutionId,
  }) {
    return ScriptRuntimeOutputEntry(
      type: ScriptRuntimeOutputType.diagnostic,
      message: message,
      executionId: executionId ?? fallbackExecutionId,
      level: level,
    );
  }
}

/// Request used to execute code through a runtime host.
class ScriptRuntimeExecutionRequest {
  /// Creates an execution request.
  const ScriptRuntimeExecutionRequest({
    required this.language,
    required this.code,
    required this.executionId,
    required this.workspaceRoot,
    required this.workingDirectory,
    required this.timeout,
    required this.environment,
  });

  /// Selected runtime language.
  final ScriptRuntimeLanguage language;

  /// Code submitted by the user.
  final String code;

  /// Stable execution identifier for result correlation.
  final String executionId;

  /// Active workspace or collection root.
  final String workspaceRoot;

  /// Runtime working directory. This is not a filesystem sandbox.
  final String workingDirectory;

  /// Execution timeout.
  final Duration timeout;

  /// Allowlisted environment variables.
  final Map<String, String> environment;

  /// Serializes this request as JSON-RPC parameters.
  Map<String, Object?> toProtocolParams() {
    return <String, Object?>{
      'language': language.protocolName,
      'code': code,
      'executionId': executionId,
      'workspaceRoot': workspaceRoot,
      'workingDirectory': workingDirectory,
      'timeoutMs': timeout.inMilliseconds,
      'environment': environment,
    };
  }
}

/// Result returned after a runtime execution finishes.
class ScriptRuntimeExecutionResult {
  /// Creates an execution result.
  const ScriptRuntimeExecutionResult({
    required this.executionId,
    required this.exitCode,
    required this.duration,
    this.result,
  });

  /// Execution identifier associated with this result.
  final String executionId;

  /// Runtime exit code or semantic completion code.
  final int exitCode;

  /// Runtime-reported duration.
  final Duration duration;

  /// Optional string result.
  final String? result;

  /// Creates an execution result from protocol data.
  factory ScriptRuntimeExecutionResult.fromProtocol(
    Map<dynamic, dynamic> params,
  ) {
    final int durationMs = _intFromProtocol(params['durationMs']);
    return ScriptRuntimeExecutionResult(
      executionId: params['executionId']?.toString() ?? '',
      exitCode: _intFromProtocol(params['exitCode']),
      duration: Duration(milliseconds: durationMs),
      result: params['result']?.toString(),
    );
  }

  static int _intFromProtocol(Object? value) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}

/// Runtime exception with a user-safe diagnostic message.
class ScriptRuntimeException implements Exception {
  /// Creates a runtime exception.
  const ScriptRuntimeException(this.message);

  /// Redacted message safe for diagnostics.
  final String message;

  @override
  String toString() {
    return message;
  }
}
