import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/verify_bundled_extensions.dart';

/// Verifies bundled extension asset freshness tooling behavior.
void main() {
  test('writes generated bundled assets after package verification', () async {
    final Directory projectRoot = await Directory.systemTemp.createTemp(
      'modunote-verify-bundled-write-',
    );
    final List<_RecordedCommand> commands = <_RecordedCommand>[];
    final List<String> stdoutMessages = <String>[];
    final List<String> stderrMessages = <String>[];
    final Directory sourceRoot = Directory('${projectRoot.path}/examples');
    addTearDown(() {
      if (projectRoot.existsSync()) {
        projectRoot.deleteSync(recursive: true);
      }
    });
    _writeExtensionFixture(sourceRoot, 'fixture-extension', '<html>v1</html>');

    final int exitCode = await runBundledExtensionVerifier(
      arguments: const <String>['--write'],
      projectRoot: projectRoot,
      sourceRoot: sourceRoot,
      packageDirs: const <String>['fixture-extension'],
      commandRunner: _recordingRunner(commands),
      stdoutSink: stdoutMessages.add,
      stderrSink: stderrMessages.add,
    );

    expect(exitCode, 0);
    expect(stderrMessages, isEmpty);
    expect(
      commands.map((_RecordedCommand command) => command.arguments),
      <List<String>>[
        <String>['run', 'test', '--workspace', 'fixture-extension'],
        <String>['run', 'build', '--workspace', 'fixture-extension'],
      ],
    );
    expect(
      File(
        '${projectRoot.path}/assets/extensions/fixture-extension/dist/widget/index.html',
      ).readAsStringSync(),
      '<html>v1</html>',
    );
  });

  test('fails when regenerated widget assets differ', () async {
    final Directory projectRoot = await Directory.systemTemp.createTemp(
      'modunote-verify-bundled-stale-',
    );
    final List<String> stderrMessages = <String>[];
    final Directory sourceRoot = Directory('${projectRoot.path}/examples');
    addTearDown(() {
      if (projectRoot.existsSync()) {
        projectRoot.deleteSync(recursive: true);
      }
    });
    _writeExtensionFixture(sourceRoot, 'fixture-extension', '<html>v1</html>');
    await runBundledExtensionVerifier(
      arguments: const <String>['--write'],
      projectRoot: projectRoot,
      sourceRoot: sourceRoot,
      packageDirs: const <String>['fixture-extension'],
      commandRunner: _recordingRunner(<_RecordedCommand>[]),
      stdoutSink: (_) {},
      stderrSink: (_) {},
    );
    File(
      '${sourceRoot.path}/fixture-extension/dist/widget/index.html',
    ).writeAsStringSync('<html>v2</html>');

    final int exitCode = await runBundledExtensionVerifier(
      arguments: const <String>['--check'],
      projectRoot: projectRoot,
      sourceRoot: sourceRoot,
      packageDirs: const <String>['fixture-extension'],
      commandRunner: _recordingRunner(<_RecordedCommand>[]),
      stdoutSink: (_) {},
      stderrSink: stderrMessages.add,
    );

    expect(exitCode, 1);
    expect(stderrMessages.join('\n'), contains('fixture-extension'));
    expect(stderrMessages.join('\n'), contains('changed asset'));
  });

  test('reports the affected package when npm verification fails', () async {
    final Directory projectRoot = await Directory.systemTemp.createTemp(
      'modunote-verify-bundled-command-failure-',
    );
    final List<String> stderrMessages = <String>[];
    final Directory sourceRoot = Directory('${projectRoot.path}/examples');
    addTearDown(() {
      if (projectRoot.existsSync()) {
        projectRoot.deleteSync(recursive: true);
      }
    });
    _writeExtensionFixture(sourceRoot, 'fixture-extension', '<html>v1</html>');

    final int exitCode = await runBundledExtensionVerifier(
      arguments: const <String>['--check'],
      projectRoot: projectRoot,
      sourceRoot: sourceRoot,
      packageDirs: const <String>['fixture-extension'],
      commandRunner:
          (
            String executable,
            List<String> arguments, {
            required String workingDirectory,
          }) async {
            return const ExtensionCommandResult(
              exitCode: 1,
              stdoutText: '',
              stderrText: '',
            );
          },
      stdoutSink: (_) {},
      stderrSink: stderrMessages.add,
    );

    expect(exitCode, 1);
    expect(stderrMessages.single, contains('fixture-extension'));
    expect(stderrMessages.single, contains('failed command'));
  });
}

ExtensionCommandRunner _recordingRunner(List<_RecordedCommand> commands) {
  return (
    String executable,
    List<String> arguments, {
    required String workingDirectory,
  }) async {
    commands.add(
      _RecordedCommand(
        executable: executable,
        arguments: List<String>.unmodifiable(arguments),
        workingDirectory: workingDirectory,
      ),
    );
    return const ExtensionCommandResult(
      exitCode: 0,
      stdoutText: '',
      stderrText: '',
    );
  };
}

void _writeExtensionFixture(
  Directory sourceRoot,
  String packageDirName,
  String html,
) {
  final Directory packageRoot = Directory('${sourceRoot.path}/$packageDirName')
    ..createSync(recursive: true);
  File('${packageRoot.path}/package.json').writeAsStringSync('''
{
  "name": "$packageDirName",
  "version": "0.1.0",
  "moduNote": {
    "id": "modunote.$packageDirName",
    "displayName": "$packageDirName",
    "engines": {
      "moduNote": "^0.1.0"
    },
    "activationEvents": [
      "onWorkbenchReady"
    ],
    "contributes": {
      "panels": [
        {
          "id": "modunote.$packageDirName.panel",
          "title": "$packageDirName",
          "placement": "rightPanel",
          "html": "dist/widget/index.html"
        }
      ]
    },
    "capabilities": []
  }
}
''');
  final Directory widgetRoot = Directory('${packageRoot.path}/dist/widget')
    ..createSync(recursive: true);
  File('${widgetRoot.path}/index.html').writeAsStringSync(html);
}

class _RecordedCommand {
  const _RecordedCommand({
    required this.executable,
    required this.arguments,
    required this.workingDirectory,
  });

  final String executable;
  final List<String> arguments;
  final String workingDirectory;
}
