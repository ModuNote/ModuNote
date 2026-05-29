import 'package:modu_note/workbench/runtime/script_runtime_models.dart';

/// Immutable script runtime state consumed by workbench UI.
class ScriptRuntimeState {
  /// Creates runtime state.
  const ScriptRuntimeState({
    required this.selectedLanguage,
    required this.status,
    required this.outputs,
    this.activeExecutionId,
    this.message,
  });

  /// Creates initial runtime state.
  const ScriptRuntimeState.initial()
    : selectedLanguage = ScriptRuntimeLanguage.python,
      status = ScriptRuntimeStatus.idle,
      outputs = const <ScriptRuntimeOutputEntry>[],
      activeExecutionId = null,
      message = null;

  /// Selected runtime language.
  final ScriptRuntimeLanguage selectedLanguage;

  /// Current runtime status.
  final ScriptRuntimeStatus status;

  /// Ordered output history.
  final List<ScriptRuntimeOutputEntry> outputs;

  /// Active execution identifier, when one is running.
  final String? activeExecutionId;

  /// Optional status or failure message.
  final String? message;

  /// Whether an execution is currently active.
  bool get isRunning {
    return status == ScriptRuntimeStatus.running;
  }

  /// User-visible status label.
  String get statusLabel {
    switch (status) {
      case ScriptRuntimeStatus.idle:
        return 'Idle';
      case ScriptRuntimeStatus.starting:
        return 'Starting';
      case ScriptRuntimeStatus.ready:
        return 'Ready';
      case ScriptRuntimeStatus.running:
        return 'Running';
      case ScriptRuntimeStatus.cancelled:
        return 'Cancelled';
      case ScriptRuntimeStatus.timedOut:
        return 'Timed out';
      case ScriptRuntimeStatus.failed:
        return 'Failed';
      case ScriptRuntimeStatus.disposed:
        return 'Disposed';
    }
  }

  /// Creates a modified state copy.
  ScriptRuntimeState copyWith({
    ScriptRuntimeLanguage? selectedLanguage,
    ScriptRuntimeStatus? status,
    List<ScriptRuntimeOutputEntry>? outputs,
    String? activeExecutionId,
    bool clearActiveExecutionId = false,
    String? message,
    bool clearMessage = false,
  }) {
    return ScriptRuntimeState(
      selectedLanguage: selectedLanguage ?? this.selectedLanguage,
      status: status ?? this.status,
      outputs: outputs ?? this.outputs,
      activeExecutionId: clearActiveExecutionId
          ? null
          : activeExecutionId ?? this.activeExecutionId,
      message: clearMessage ? null : message ?? this.message,
    );
  }
}
