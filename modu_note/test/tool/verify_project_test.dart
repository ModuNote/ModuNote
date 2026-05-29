import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/verify_project.dart';

/// Verifies the standard project verification gate command order.
void main() {
  test('runs freshness, analyzer, and tests in order', () async {
    final Directory projectRoot = await Directory.systemTemp.createTemp(
      'modunote-verify-project-',
    );
    final List<List<String>> commands = <List<String>>[];
    addTearDown(() {
      if (projectRoot.existsSync()) {
        projectRoot.deleteSync(recursive: true);
      }
    });

    final int exitCode = await runProjectVerification(
      projectRoot: projectRoot,
      commandRunner:
          (
            String executable,
            List<String> arguments, {
            required String workingDirectory,
          }) async {
            commands.add(<String>[executable, ...arguments]);
            expect(workingDirectory, projectRoot.path);
            return const ProjectVerificationCommandResult(
              exitCode: 0,
              stdoutText: '',
              stderrText: '',
            );
          },
      stdoutSink: (_) {},
      stderrSink: (_) {},
    );

    expect(exitCode, 0);
    expect(commands, <List<String>>[
      <String>['dart', 'run', 'tool/verify_bundled_extensions.dart', '--check'],
      <String>['dart', 'run', 'tool/verify_extension_archives.dart'],
      <String>['flutter', 'analyze'],
      <String>['flutter', 'test'],
    ]);
  });

  test('stops when a verification command fails', () async {
    final Directory projectRoot = await Directory.systemTemp.createTemp(
      'modunote-verify-project-failure-',
    );
    final List<String> stderrMessages = <String>[];
    int invocationCount = 0;
    addTearDown(() {
      if (projectRoot.existsSync()) {
        projectRoot.deleteSync(recursive: true);
      }
    });

    final int exitCode = await runProjectVerification(
      projectRoot: projectRoot,
      commandRunner:
          (
            String executable,
            List<String> arguments, {
            required String workingDirectory,
          }) async {
            invocationCount += 1;
            return const ProjectVerificationCommandResult(
              exitCode: 7,
              stdoutText: 'stdout details',
              stderrText: 'stderr details',
            );
          },
      stdoutSink: (_) {},
      stderrSink: stderrMessages.add,
    );

    expect(exitCode, 7);
    expect(invocationCount, 1);
    expect(stderrMessages.join('\n'), contains('bundled extension freshness'));
    expect(stderrMessages.join('\n'), contains('stdout details'));
    expect(stderrMessages.join('\n'), contains('stderr details'));
  });
}
