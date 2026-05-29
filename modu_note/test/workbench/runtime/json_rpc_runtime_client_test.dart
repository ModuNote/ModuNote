import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/workbench/runtime/json_rpc_runtime_client.dart';
import 'package:modu_note/workbench/runtime/runtime_transport.dart';
import 'package:modu_note/workbench/runtime/script_runtime_models.dart';

/// Verifies JSON-RPC runtime client behavior.
void main() {
  test('correlates execution request responses', () async {
    final InMemoryRuntimeTransport transport = InMemoryRuntimeTransport();
    final JsonRpcRuntimeClient client = JsonRpcRuntimeClient(
      transport: transport,
    );
    addTearDown(client.dispose);
    final Completer<Map<String, dynamic>> outgoingRequest =
        Completer<Map<String, dynamic>>();
    transport.outgoingMessages.listen((String message) {
      if (!outgoingRequest.isCompleted) {
        outgoingRequest.complete(jsonDecode(message) as Map<String, dynamic>);
      }
    });

    final Future<ScriptRuntimeExecutionResult> execution = client.execute(
      const ScriptRuntimeExecutionRequest(
        language: ScriptRuntimeLanguage.python,
        code: 'print("ok")',
        executionId: 'execution-1',
        workspaceRoot: '/workspace',
        workingDirectory: '/workspace',
        timeout: Duration(seconds: 1),
        environment: <String, String>{'PATH': '/usr/bin'},
      ),
    );
    final Map<String, dynamic> request = await outgoingRequest.future;
    expect(request['method'], 'runtime.execute');
    expect(
      (request['params'] as Map<String, dynamic>)['workingDirectory'],
      '/workspace',
    );
    transport.addIncoming(
      jsonEncode(<String, Object?>{
        'jsonrpc': '2.0',
        'id': request['id'],
        'result': <String, Object?>{
          'executionId': 'execution-1',
          'exitCode': 0,
          'durationMs': 12,
          'result': '42',
        },
      }),
    );

    final ScriptRuntimeExecutionResult result = await execution;
    expect(result.executionId, 'execution-1');
    expect(result.exitCode, 0);
    expect(result.result, '42');
  });

  test('delivers user output as structured notifications', () async {
    final InMemoryRuntimeTransport transport = InMemoryRuntimeTransport();
    final JsonRpcRuntimeClient client = JsonRpcRuntimeClient(
      transport: transport,
    );
    addTearDown(client.dispose);
    client.start();

    final Future<ScriptRuntimeOutputEntry> output = client.outputs.first;
    transport.addIncoming(
      jsonEncode(<String, Object?>{
        'jsonrpc': '2.0',
        'method': 'runtime.output',
        'params': <String, Object?>{
          'executionId': 'execution-1',
          'stream': 'stdout',
          'text': 'not json: {',
        },
      }),
    );

    final ScriptRuntimeOutputEntry entry = await output;
    expect(entry.type, ScriptRuntimeOutputType.stdout);
    expect(entry.message, 'not json: {');
  });

  test('returns JSON-RPC method errors for unsupported app requests', () async {
    final InMemoryRuntimeTransport transport = InMemoryRuntimeTransport();
    final JsonRpcRuntimeClient client = JsonRpcRuntimeClient(
      transport: transport,
    );
    addTearDown(client.dispose);
    final Completer<Map<String, dynamic>> outgoingResponse =
        Completer<Map<String, dynamic>>();
    transport.outgoingMessages.listen((String message) {
      if (!outgoingResponse.isCompleted) {
        outgoingResponse.complete(jsonDecode(message) as Map<String, dynamic>);
      }
    });
    client.start();

    transport.addIncoming(
      jsonEncode(<String, Object?>{
        'jsonrpc': '2.0',
        'id': 99,
        'method': 'workspace.readFile',
        'params': <String, Object?>{'path': '../secret.txt'},
      }),
    );

    final Map<String, dynamic> response = await outgoingResponse.future;
    expect(response['id'], 99);
    expect((response['error'] as Map<String, dynamic>)['code'], -32601);
  });
}
