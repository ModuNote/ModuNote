import 'dart:async';
import 'dart:io';

import 'package:modu_note/workbench/runtime/runtime_host.dart';
import 'package:modu_note/workbench/runtime/runtime_platform_capability.dart';
import 'package:modu_note/workbench/runtime/script_runtime_models.dart';

/// Source of environment variables for runtime execution.
typedef RuntimeEnvironmentSource = Map<String, String> Function();

/// Creates stable runtime execution identifiers.
typedef ScriptRuntimeExecutionIdFactory = String Function();

/// Workbench-owned script runtime orchestration service.
class ScriptRuntimeService {
  /// Creates a script runtime service.
  ScriptRuntimeService({
    required RuntimeHostRegistry hostRegistry,
    required this.workspaceRoot,
    RuntimeEnvironmentSource environmentSource = _defaultEnvironmentSource,
    ScriptRuntimeExecutionIdFactory executionIdFactory =
        _defaultExecutionIdFactory,
    this.timeout = const Duration(seconds: 10),
  }) : _hostRegistry = hostRegistry,
       _environmentSource = environmentSource,
       _executionIdFactory = executionIdFactory;

  /// Creates the default desktop runtime service.
  factory ScriptRuntimeService.localDesktop({
    String? projectRoot,
    RuntimePlatformCapability? platformCapability,
  }) {
    final String effectiveProjectRoot = projectRoot ?? Directory.current.path;
    return ScriptRuntimeService(
      hostRegistry: RuntimeHostRegistry.localDesktop(
        projectRoot: effectiveProjectRoot,
        platformCapability: platformCapability,
      ),
      workspaceRoot: effectiveProjectRoot,
    );
  }

  static int _nextExecutionSequence = 0;

  final RuntimeHostRegistry _hostRegistry;
  final RuntimeEnvironmentSource _environmentSource;
  final ScriptRuntimeExecutionIdFactory _executionIdFactory;

  /// Active workspace or collection root used as runtime cwd.
  final String workspaceRoot;

  /// Default execution timeout.
  final Duration timeout;

  /// Executes code in the selected runtime language.
  Future<ScriptRuntimeExecutionResult> execute({
    required ScriptRuntimeLanguage language,
    required String code,
  }) async {
    return executeRequest(
      createExecutionRequest(language: language, code: code),
    );
  }

  /// Creates a fully scoped execution request without executing it.
  ScriptRuntimeExecutionRequest createExecutionRequest({
    required ScriptRuntimeLanguage language,
    required String code,
  }) {
    final Map<String, String> environment = buildAllowlistedEnvironment(
      _environmentSource(),
    );
    return ScriptRuntimeExecutionRequest(
      language: language,
      code: code,
      executionId: _executionIdFactory(),
      workspaceRoot: workspaceRoot,
      workingDirectory: workspaceRoot,
      timeout: timeout,
      environment: environment,
    );
  }

  /// Executes a prebuilt request.
  Future<ScriptRuntimeExecutionResult> executeRequest(
    ScriptRuntimeExecutionRequest request,
  ) async {
    final ScriptRuntimeHost host = _hostRegistry.hostFor(request.language);
    await host.start(
      workingDirectory: request.workingDirectory,
      environment: request.environment,
    );
    return host.execute(request);
  }

  /// Cancels an execution for the selected language.
  Future<void> cancel({
    required ScriptRuntimeLanguage language,
    required String executionId,
  }) {
    return _hostRegistry.hostFor(language).cancel(executionId);
  }

  /// Returns structured output for one language.
  Stream<ScriptRuntimeOutputEntry> outputsFor(ScriptRuntimeLanguage language) {
    return _hostRegistry.hostFor(language).outputs;
  }

  /// Returns diagnostics for one language.
  Stream<ScriptRuntimeDiagnostic> diagnosticsFor(
    ScriptRuntimeLanguage language,
  ) {
    return _hostRegistry.hostFor(language).diagnostics;
  }

  /// Disposes runtime hosts.
  Future<void> dispose() {
    return _hostRegistry.dispose();
  }

  /// Builds the allowlisted runtime environment.
  static Map<String, String> buildAllowlistedEnvironment(
    Map<String, String> source,
  ) {
    const Set<String> allowedKeys = <String>{
      'PATH',
      'LANG',
      'LC_ALL',
      'SYSTEMROOT',
      'WINDIR',
    };
    return <String, String>{
      for (final MapEntry<String, String> entry in source.entries)
        if (allowedKeys.contains(entry.key)) entry.key: entry.value,
    };
  }

  static Map<String, String> _defaultEnvironmentSource() {
    return Platform.environment;
  }

  static String _defaultExecutionIdFactory() {
    _nextExecutionSequence += 1;
    return 'runtime-execution-$_nextExecutionSequence';
  }
}
