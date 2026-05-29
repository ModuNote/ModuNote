import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/workbench/runtime/process_runtime_transport.dart';
import 'package:modu_note/workbench/runtime/script_runtime_models.dart';

/// Verifies process transport startup diagnostics.
void main() {
  test('wraps process startup failures with a safe diagnostic', () async {
    Future<Process> throwingStarter(
      String executable,
      List<String> arguments, {
      String? workingDirectory,
      Map<String, String>? environment,
    }) async {
      throw ProcessException(
        executable,
        arguments,
        'OPENAI_API_KEY=secret no such file or directory',
        2,
      );
    }

    await expectLater(
      ProcessRuntimeTransport.start(
        executable: 'missing-runtime',
        arguments: <String>['host.py'],
        workingDirectory: Directory.current.path,
        environment: <String, String>{},
        processStarter: throwingStarter,
      ),
      throwsA(
        isA<ScriptRuntimeException>().having(
          (ScriptRuntimeException error) {
            return error.message;
          },
          'message',
          allOf(
            contains('Unable to start runtime executable "missing-runtime"'),
            contains('OPENAI_API_KEY=<redacted>'),
          ),
        ),
      ),
    );
  });
}
