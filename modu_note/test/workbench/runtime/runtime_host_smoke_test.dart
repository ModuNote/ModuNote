import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/workbench/runtime/json_rpc_runtime_client.dart';
import 'package:modu_note/workbench/runtime/process_runtime_transport.dart';
import 'package:modu_note/workbench/runtime/script_runtime_models.dart';
import 'package:modu_note/workbench/runtime/script_runtime_service.dart';

/// Verifies desktop host scripts when local interpreters are available.
void main() {
  test('executes a simple Python snippet when python3 is available', () async {
    final bool hasPython = await _hasExecutable('python3');
    if (!hasPython) {
      return;
    }
    final JsonRpcRuntimeClient client = await _startClient(
      executable: 'python3',
      arguments: <String>['runtime_hosts/python/host.py'],
    );
    addTearDown(client.dispose);

    await client.initialize(ScriptRuntimeLanguage.python);
    final ScriptRuntimeExecutionResult result = await client.execute(
      ScriptRuntimeExecutionRequest(
        language: ScriptRuntimeLanguage.python,
        code: 'print("python-ok")',
        executionId: 'python-smoke',
        workspaceRoot: Directory.current.path,
        workingDirectory: Directory.current.path,
        timeout: const Duration(seconds: 3),
        environment: ScriptRuntimeService.buildAllowlistedEnvironment(
          Platform.environment,
        ),
      ),
    );

    expect(result.exitCode, 0);
  });

  test('executes a simple JavaScript snippet when node is available', () async {
    final bool hasNode = await _hasExecutable('node');
    if (!hasNode) {
      return;
    }
    final JsonRpcRuntimeClient client = await _startClient(
      executable: 'node',
      arguments: <String>['runtime_hosts/javascript/host.mjs'],
    );
    addTearDown(client.dispose);

    await client.initialize(ScriptRuntimeLanguage.javascript);
    final ScriptRuntimeExecutionResult result = await client.execute(
      ScriptRuntimeExecutionRequest(
        language: ScriptRuntimeLanguage.javascript,
        code: '1 + 1',
        executionId: 'javascript-smoke',
        workspaceRoot: Directory.current.path,
        workingDirectory: Directory.current.path,
        timeout: const Duration(seconds: 3),
        environment: ScriptRuntimeService.buildAllowlistedEnvironment(
          Platform.environment,
        ),
      ),
    );

    expect(result.exitCode, 0);
    expect(result.result, '2');
  });
}

Future<JsonRpcRuntimeClient> _startClient({
  required String executable,
  required List<String> arguments,
}) async {
  final ProcessRuntimeTransport transport = await ProcessRuntimeTransport.start(
    executable: executable,
    arguments: arguments,
    workingDirectory: Directory.current.path,
    environment: ScriptRuntimeService.buildAllowlistedEnvironment(
      Platform.environment,
    ),
  );
  return JsonRpcRuntimeClient(transport: transport);
}

Future<bool> _hasExecutable(String executable) async {
  final ProcessResult result = await Process.run('which', <String>[executable]);
  return result.exitCode == 0;
}
