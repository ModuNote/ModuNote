import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/workbench/runtime/runtime_executable_resolver.dart';

/// Verifies desktop runtime executable discovery.
void main() {
  test('resolves an executable from the provided PATH', () async {
    final Directory binaryDirectory = await Directory.systemTemp.createTemp(
      'runtime_bin_',
    );
    addTearDown(() async {
      await binaryDirectory.delete(recursive: true);
    });
    final File nodeExecutable = File('${binaryDirectory.path}/node');
    await nodeExecutable.writeAsString('');
    final RuntimeExecutableResolver resolver = RuntimeExecutableResolver();

    final String executable = resolver.resolveJavaScriptExecutable(
      environment: <String, String>{'PATH': binaryDirectory.path},
    );

    expect(executable, nodeExecutable.path);
  });

  test(
    'resolves an executable from extra desktop candidate directories',
    () async {
      final Directory binaryDirectory = await Directory.systemTemp.createTemp(
        'runtime_extra_bin_',
      );
      addTearDown(() async {
        await binaryDirectory.delete(recursive: true);
      });
      final File pythonExecutable = File('${binaryDirectory.path}/python3');
      await pythonExecutable.writeAsString('');
      final RuntimeExecutableResolver resolver = RuntimeExecutableResolver(
        extraCandidateDirectories: <String>[binaryDirectory.path],
      );

      final String executable = resolver.resolvePythonExecutable(
        environment: <String, String>{},
      );

      expect(executable, pythonExecutable.path);
    },
  );

  test('falls back to the command name when no candidate exists', () {
    final RuntimeExecutableResolver resolver = RuntimeExecutableResolver(
      extraCandidateDirectories: <String>[],
    );

    final String executable = resolver.resolveExecutable(
      command: 'missing-runtime-command',
      environment: <String, String>{'PATH': ''},
    );

    expect(executable, 'missing-runtime-command');
  });
}
