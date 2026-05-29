import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/workbench/runtime/runtime_host.dart';
import 'package:modu_note/workbench/runtime/runtime_platform_capability.dart';
import 'package:modu_note/workbench/runtime/script_runtime_models.dart';
import 'package:modu_note/workbench/runtime/script_runtime_service.dart';

/// Verifies runtime service safety policy behavior.
void main() {
  test(
    'builds trusted local execution request without sandbox claim',
    () async {
      final _FakeRuntimeHost host = _FakeRuntimeHost(
        language: ScriptRuntimeLanguage.python,
      );
      final ScriptRuntimeService service = ScriptRuntimeService(
        hostRegistry: RuntimeHostRegistry(
          hosts: <ScriptRuntimeLanguage, ScriptRuntimeHost>{
            ScriptRuntimeLanguage.python: host,
          },
        ),
        workspaceRoot: '/workspace',
        environmentSource: () {
          return <String, String>{
            'PATH': '/usr/bin',
            'OPENAI_API_KEY': 'secret',
            'LANG': 'en_US.UTF-8',
          };
        },
        executionIdFactory: () {
          return 'execution-1';
        },
      );
      addTearDown(service.dispose);

      final ScriptRuntimeExecutionResult result = await service.execute(
        language: ScriptRuntimeLanguage.python,
        code: 'print("ok")',
      );

      expect(result.executionId, 'execution-1');
      expect(host.startedWorkingDirectory, '/workspace');
      expect(host.lastRequest?.workspaceRoot, '/workspace');
      expect(host.lastRequest?.workingDirectory, '/workspace');
      expect(host.startedEnvironment, containsPair('PATH', '/usr/bin'));
      expect(host.startedEnvironment, containsPair('LANG', 'en_US.UTF-8'));
      expect(host.startedEnvironment, isNot(contains('OPENAI_API_KEY')));
    },
  );

  test('passes timeout policy into execution requests', () {
    final _FakeRuntimeHost host = _FakeRuntimeHost(
      language: ScriptRuntimeLanguage.javascript,
    );
    final ScriptRuntimeService service = ScriptRuntimeService(
      hostRegistry: RuntimeHostRegistry(
        hosts: <ScriptRuntimeLanguage, ScriptRuntimeHost>{
          ScriptRuntimeLanguage.javascript: host,
        },
      ),
      workspaceRoot: '/workspace',
      timeout: const Duration(milliseconds: 250),
    );
    addTearDown(service.dispose);

    final ScriptRuntimeExecutionRequest request = service
        .createExecutionRequest(
          language: ScriptRuntimeLanguage.javascript,
          code: '1 + 1',
        );

    expect(request.timeout, const Duration(milliseconds: 250));
    expect(request.environment, isNot(contains('OPENAI_API_KEY')));
  });

  test(
    'reports process runtime unavailable without starting a process',
    () async {
      bool processStarted = false;
      final ScriptRuntimeService service = ScriptRuntimeService(
        hostRegistry: RuntimeHostRegistry.localDesktop(
          projectRoot: '/workspace',
          platformCapability: const RuntimePlatformCapability(
            supportsProcessRuntime: false,
          ),
          processStarter:
              (
                String executable,
                List<String> arguments, {
                String? workingDirectory,
                Map<String, String>? environment,
              }) {
                processStarted = true;
                throw const ProcessException('unexpected', <String>[]);
              },
        ),
        workspaceRoot: '/workspace',
      );
      addTearDown(service.dispose);

      await expectLater(
        service.execute(
          language: ScriptRuntimeLanguage.python,
          code: 'print("mobile")',
        ),
        throwsA(isA<ScriptRuntimeException>()),
      );

      expect(processStarted, isFalse);
    },
  );
}

class _FakeRuntimeHost implements ScriptRuntimeHost {
  _FakeRuntimeHost({required this.language});

  @override
  final ScriptRuntimeLanguage language;

  @override
  bool isStarted = false;

  String? startedWorkingDirectory;
  Map<String, String>? startedEnvironment;
  ScriptRuntimeExecutionRequest? lastRequest;
  final StreamController<ScriptRuntimeOutputEntry> _outputs =
      StreamController<ScriptRuntimeOutputEntry>.broadcast();
  final StreamController<ScriptRuntimeDiagnostic> _diagnostics =
      StreamController<ScriptRuntimeDiagnostic>.broadcast();

  @override
  Stream<ScriptRuntimeOutputEntry> get outputs {
    return _outputs.stream;
  }

  @override
  Stream<ScriptRuntimeDiagnostic> get diagnostics {
    return _diagnostics.stream;
  }

  @override
  Future<void> start({
    required String workingDirectory,
    required Map<String, String> environment,
  }) async {
    isStarted = true;
    startedWorkingDirectory = workingDirectory;
    startedEnvironment = environment;
  }

  @override
  Future<ScriptRuntimeExecutionResult> execute(
    ScriptRuntimeExecutionRequest request,
  ) async {
    lastRequest = request;
    return ScriptRuntimeExecutionResult(
      executionId: request.executionId,
      exitCode: 0,
      duration: Duration.zero,
      result: 'ok',
    );
  }

  @override
  Future<void> cancel(String executionId) async {}

  @override
  Future<void> dispose() async {
    await _outputs.close();
    await _diagnostics.close();
  }
}
