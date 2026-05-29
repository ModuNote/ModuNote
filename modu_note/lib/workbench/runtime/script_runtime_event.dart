import 'package:modu_note/workbench/runtime/script_runtime_models.dart';

/// Base type for script runtime events.
sealed class ScriptRuntimeEvent {
  /// Creates a script runtime event.
  const ScriptRuntimeEvent();
}

/// Selects the active runtime language.
final class ScriptRuntimeLanguageSelected extends ScriptRuntimeEvent {
  /// Creates a language-selection event.
  const ScriptRuntimeLanguageSelected({required this.language});

  /// Selected language.
  final ScriptRuntimeLanguage language;
}

/// Requests execution of user code.
final class ScriptRuntimeExecutionRequested extends ScriptRuntimeEvent {
  /// Creates an execution request event.
  const ScriptRuntimeExecutionRequested({required this.code});

  /// Code to execute.
  final String code;
}

/// Requests cancellation of the active execution.
final class ScriptRuntimeCancelRequested extends ScriptRuntimeEvent {
  /// Creates a cancellation event.
  const ScriptRuntimeCancelRequested();
}

/// Observes one runtime output entry.
final class ScriptRuntimeOutputObserved extends ScriptRuntimeEvent {
  /// Creates an output observation event.
  const ScriptRuntimeOutputObserved({required this.output});

  /// Observed runtime output.
  final ScriptRuntimeOutputEntry output;
}

/// Observes one runtime diagnostic.
final class ScriptRuntimeDiagnosticObserved extends ScriptRuntimeEvent {
  /// Creates a diagnostic observation event.
  const ScriptRuntimeDiagnosticObserved({required this.diagnostic});

  /// Observed diagnostic.
  final ScriptRuntimeDiagnostic diagnostic;
}

/// Requests runtime shutdown.
final class ScriptRuntimeDisposeRequested extends ScriptRuntimeEvent {
  /// Creates a runtime disposal event.
  const ScriptRuntimeDisposeRequested();
}
