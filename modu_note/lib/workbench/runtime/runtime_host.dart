import 'dart:async';

import 'package:modu_note/workbench/runtime/json_rpc_runtime_client.dart';
import 'package:modu_note/workbench/runtime/process_runtime_transport.dart';
import 'package:modu_note/workbench/runtime/runtime_executable_resolver.dart';
import 'package:modu_note/workbench/runtime/runtime_host_script_resolver.dart';
import 'package:modu_note/workbench/runtime/runtime_platform_capability.dart';
import 'package:modu_note/workbench/runtime/runtime_transport.dart';
import 'package:modu_note/workbench/runtime/script_runtime_models.dart';

/// Factory for creating runtime transports.
typedef RuntimeTransportFactory =
    Future<RuntimeTransport> Function({
      required String workingDirectory,
      required Map<String, String> environment,
    });

/// Runtime host adapter used by the workbench service.
abstract interface class ScriptRuntimeHost {
  /// Language handled by this host.
  ScriptRuntimeLanguage get language;

  /// Structured output emitted by this host.
  Stream<ScriptRuntimeOutputEntry> get outputs;

  /// Structured diagnostics emitted by this host.
  Stream<ScriptRuntimeDiagnostic> get diagnostics;

  /// Whether the host has been started.
  bool get isStarted;

  /// Starts the host if needed.
  Future<void> start({
    required String workingDirectory,
    required Map<String, String> environment,
  });

  /// Executes code through this host.
  Future<ScriptRuntimeExecutionResult> execute(
    ScriptRuntimeExecutionRequest request,
  );

  /// Cancels an active execution.
  Future<void> cancel(String executionId);

  /// Disposes host resources.
  Future<void> dispose();
}

/// JSON-RPC-backed runtime host.
class JsonRpcScriptRuntimeHost implements ScriptRuntimeHost {
  /// Creates a JSON-RPC-backed host for one language.
  JsonRpcScriptRuntimeHost({
    required this.language,
    required RuntimeTransportFactory transportFactory,
  }) : _transportFactory = transportFactory;

  @override
  final ScriptRuntimeLanguage language;

  final RuntimeTransportFactory _transportFactory;
  final StreamController<ScriptRuntimeOutputEntry> _outputController =
      StreamController<ScriptRuntimeOutputEntry>.broadcast();
  final StreamController<ScriptRuntimeDiagnostic> _diagnosticController =
      StreamController<ScriptRuntimeDiagnostic>.broadcast();
  JsonRpcRuntimeClient? _client;
  StreamSubscription<ScriptRuntimeOutputEntry>? _outputSubscription;
  StreamSubscription<ScriptRuntimeDiagnostic>? _diagnosticSubscription;

  @override
  bool get isStarted {
    return _client != null;
  }

  @override
  Stream<ScriptRuntimeOutputEntry> get outputs {
    return _outputController.stream;
  }

  @override
  Stream<ScriptRuntimeDiagnostic> get diagnostics {
    return _diagnosticController.stream;
  }

  @override
  Future<void> start({
    required String workingDirectory,
    required Map<String, String> environment,
  }) async {
    if (_client != null) {
      return;
    }
    final RuntimeTransport transport = await _transportFactory(
      workingDirectory: workingDirectory,
      environment: environment,
    );
    final JsonRpcRuntimeClient client = JsonRpcRuntimeClient(
      transport: transport,
    );
    _outputSubscription = client.outputs.listen(_outputController.add);
    _diagnosticSubscription = client.diagnostics.listen(
      _diagnosticController.add,
    );
    _client = client;
    await client.initialize(language);
  }

  @override
  Future<ScriptRuntimeExecutionResult> execute(
    ScriptRuntimeExecutionRequest request,
  ) async {
    final JsonRpcRuntimeClient? client = _client;
    if (client == null) {
      throw const ScriptRuntimeException('Runtime host is not started.');
    }
    return client.execute(request);
  }

  @override
  Future<void> cancel(String executionId) async {
    final JsonRpcRuntimeClient? client = _client;
    if (client == null) {
      return;
    }
    await client.cancel(executionId);
  }

  @override
  Future<void> dispose() async {
    final JsonRpcRuntimeClient? client = _client;
    _client = null;
    await _outputSubscription?.cancel();
    await _diagnosticSubscription?.cancel();
    if (client != null) {
      await client.dispose();
    }
    await _outputController.close();
    await _diagnosticController.close();
  }
}

/// Runtime host used when subprocess execution is unavailable.
class UnavailableScriptRuntimeHost implements ScriptRuntimeHost {
  /// Creates an unavailable runtime host for [language].
  UnavailableScriptRuntimeHost({required this.language});

  @override
  final ScriptRuntimeLanguage language;

  final StreamController<ScriptRuntimeOutputEntry> _outputController =
      StreamController<ScriptRuntimeOutputEntry>.broadcast();
  final StreamController<ScriptRuntimeDiagnostic> _diagnosticController =
      StreamController<ScriptRuntimeDiagnostic>.broadcast();

  @override
  bool get isStarted {
    return false;
  }

  @override
  Stream<ScriptRuntimeOutputEntry> get outputs {
    return _outputController.stream;
  }

  @override
  Stream<ScriptRuntimeDiagnostic> get diagnostics {
    return _diagnosticController.stream;
  }

  @override
  Future<void> start({
    required String workingDirectory,
    required Map<String, String> environment,
  }) async {
    final ScriptRuntimeDiagnostic diagnostic = ScriptRuntimeDiagnostic(
      level: ScriptRuntimeDiagnosticLevel.warning,
      message:
          'Process-backed ${language.label} runtime is unavailable on this platform.',
    );
    _diagnosticController.add(diagnostic);
    throw ScriptRuntimeException(diagnostic.message);
  }

  @override
  Future<ScriptRuntimeExecutionResult> execute(
    ScriptRuntimeExecutionRequest request,
  ) async {
    throw ScriptRuntimeException(
      'Process-backed ${language.label} runtime is unavailable on this platform.',
    );
  }

  @override
  Future<void> cancel(String executionId) async {}

  @override
  Future<void> dispose() async {
    await _outputController.close();
    await _diagnosticController.close();
  }
}

/// Registry that resolves a runtime host for each language.
class RuntimeHostRegistry {
  /// Creates a runtime host registry.
  RuntimeHostRegistry({
    required Map<ScriptRuntimeLanguage, ScriptRuntimeHost> hosts,
  }) : _hosts = Map<ScriptRuntimeLanguage, ScriptRuntimeHost>.unmodifiable(
         hosts,
       );

  final Map<ScriptRuntimeLanguage, ScriptRuntimeHost> _hosts;

  /// Creates a desktop registry that discovers local Python and Node.
  factory RuntimeHostRegistry.localDesktop({
    required String projectRoot,
    RuntimeProcessStarter processStarter = startLocalRuntimeProcess,
    RuntimeExecutableResolver executableResolver =
        const RuntimeExecutableResolver(),
    RuntimeHostScriptResolver? scriptResolver,
    RuntimePlatformCapability? platformCapability,
  }) {
    final RuntimePlatformCapability effectiveCapability =
        platformCapability ?? currentRuntimePlatformCapability();
    if (!effectiveCapability.supportsProcessRuntime) {
      return RuntimeHostRegistry(
        hosts: <ScriptRuntimeLanguage, ScriptRuntimeHost>{
          ScriptRuntimeLanguage.python: UnavailableScriptRuntimeHost(
            language: ScriptRuntimeLanguage.python,
          ),
          ScriptRuntimeLanguage.javascript: UnavailableScriptRuntimeHost(
            language: ScriptRuntimeLanguage.javascript,
          ),
        },
      );
    }
    final RuntimeHostScriptResolver effectiveScriptResolver =
        scriptResolver ?? RuntimeHostScriptResolver();
    return RuntimeHostRegistry(
      hosts: <ScriptRuntimeLanguage, ScriptRuntimeHost>{
        ScriptRuntimeLanguage.python: JsonRpcScriptRuntimeHost(
          language: ScriptRuntimeLanguage.python,
          transportFactory:
              ({
                required String workingDirectory,
                required Map<String, String> environment,
              }) async {
                final String hostScriptPath = await effectiveScriptResolver
                    .resolvePythonHostScript(projectRoot: projectRoot);
                final String executable = executableResolver
                    .resolvePythonExecutable(environment: environment);
                return ProcessRuntimeTransport.start(
                  executable: executable,
                  arguments: <String>[hostScriptPath],
                  workingDirectory: workingDirectory,
                  environment: environment,
                  processStarter: processStarter,
                );
              },
        ),
        ScriptRuntimeLanguage.javascript: JsonRpcScriptRuntimeHost(
          language: ScriptRuntimeLanguage.javascript,
          transportFactory:
              ({
                required String workingDirectory,
                required Map<String, String> environment,
              }) async {
                final String hostScriptPath = await effectiveScriptResolver
                    .resolveJavaScriptHostScript(projectRoot: projectRoot);
                final String executable = executableResolver
                    .resolveJavaScriptExecutable(environment: environment);
                return ProcessRuntimeTransport.start(
                  executable: executable,
                  arguments: <String>[hostScriptPath],
                  workingDirectory: workingDirectory,
                  environment: environment,
                  processStarter: processStarter,
                );
              },
        ),
      },
    );
  }

  /// Returns the host for a language.
  ScriptRuntimeHost hostFor(ScriptRuntimeLanguage language) {
    final ScriptRuntimeHost? host = _hosts[language];
    if (host == null) {
      throw ScriptRuntimeException(
        'No runtime host is configured for ${language.label}.',
      );
    }
    return host;
  }

  /// Disposes all registered hosts.
  Future<void> dispose() async {
    for (final ScriptRuntimeHost host in _hosts.values) {
      await host.dispose();
    }
  }
}
