import 'dart:convert';
import 'dart:io';

/// First-party extension packages that are bundled with app builds.
const List<String> firstPartyExtensionPackageDirs = <String>[
  'a-gemini-screenshot-assistant',
  'command-timeline-recorder',
];

/// Receives a verifier status or error message.
typedef VerificationMessageSink = void Function(String message);

/// Runs a package-scoped command for extension verification.
typedef ExtensionCommandRunner =
    Future<ExtensionCommandResult> Function(
      String executable,
      List<String> arguments, {
      required String workingDirectory,
    });

/// Result returned by an extension verification command.
class ExtensionCommandResult {
  /// Creates a command result.
  const ExtensionCommandResult({
    required this.exitCode,
    required this.stdoutText,
    required this.stderrText,
  });

  /// Process exit code.
  final int exitCode;

  /// Captured standard output.
  final String stdoutText;

  /// Captured standard error.
  final String stderrText;
}

/// Entry point for bundled extension asset generation and verification.
Future<void> main(List<String> arguments) async {
  exitCode = await runBundledExtensionVerifier(
    arguments: arguments,
    projectRoot: Directory.current,
    commandRunner: runExtensionCommand,
    stdoutSink: stdout.writeln,
    stderrSink: stderr.writeln,
  );
}

/// Runs bundled extension verification and returns a process-style exit code.
Future<int> runBundledExtensionVerifier({
  required List<String> arguments,
  required Directory projectRoot,
  required ExtensionCommandRunner commandRunner,
  required VerificationMessageSink stdoutSink,
  required VerificationMessageSink stderrSink,
  List<String> packageDirs = firstPartyExtensionPackageDirs,
  Directory? sourceRoot,
}) async {
  final bool shouldWrite = arguments.contains('--write');
  final bool shouldCheck = arguments.contains('--check');
  if (shouldWrite == shouldCheck) {
    stderrSink(
      'Usage: dart run tool/verify_bundled_extensions.dart --write|--check',
    );
    return 64;
  }

  final Directory effectiveSourceRoot =
      sourceRoot ?? _defaultFirstPartyExtensionSourceRoot(projectRoot);
  final Directory generatedRoot = await Directory.systemTemp.createTemp(
    'modunote-bundled-extensions-',
  );
  try {
    await _prepareFirstPartyExtensionPackages(
      sourceRoot: effectiveSourceRoot,
      packageDirs: packageDirs,
      commandRunner: commandRunner,
      stdoutSink: stdoutSink,
    );
    await _generateBundledExtensions(
      sourceRoot: effectiveSourceRoot,
      destinationRoot: generatedRoot,
      packageDirs: packageDirs,
    );
    final Directory assetRoot = Directory(
      '${projectRoot.path}/assets/extensions',
    );
    if (shouldWrite) {
      if (assetRoot.existsSync()) {
        assetRoot.deleteSync(recursive: true);
      }
      await _copyDirectory(generatedRoot, assetRoot);
      return 0;
    }
    final List<String> differences = await _directoryDifferences(
      expectedRoot: generatedRoot,
      actualRoot: assetRoot,
    );
    if (differences.isEmpty) {
      return 0;
    }
    stderrSink('Bundled extension assets are stale:');
    for (final String difference in differences) {
      stderrSink('- $difference');
    }
    stderrSink('Run: dart run tool/verify_bundled_extensions.dart --write');
    return 1;
  } on ExtensionVerificationException catch (error) {
    stderrSink(error.message);
    return error.exitCode;
  } on Object catch (error) {
    stderrSink('Bundled extension verification failed: $error');
    return 1;
  } finally {
    if (generatedRoot.existsSync()) {
      generatedRoot.deleteSync(recursive: true);
    }
  }
}

/// Runs an external command and captures text output.
Future<ExtensionCommandResult> runExtensionCommand(
  String executable,
  List<String> arguments, {
  required String workingDirectory,
}) async {
  final ProcessResult result = await Process.run(
    executable,
    arguments,
    workingDirectory: workingDirectory,
    runInShell: Platform.isWindows,
  );
  return ExtensionCommandResult(
    exitCode: result.exitCode,
    stdoutText: result.stdout.toString(),
    stderrText: result.stderr.toString(),
  );
}

Future<void> _prepareFirstPartyExtensionPackages({
  required Directory sourceRoot,
  required List<String> packageDirs,
  required ExtensionCommandRunner commandRunner,
  required VerificationMessageSink stdoutSink,
}) async {
  for (final String packageDirName in packageDirs) {
    final Directory sourcePackage = Directory(
      '${sourceRoot.path}/$packageDirName',
    );
    final File packageJson = File('${sourcePackage.path}/package.json');
    if (!packageJson.existsSync()) {
      throw ExtensionVerificationException(
        message: 'Missing extension package metadata: $packageDirName',
      );
    }
    final Map<String, Object?> metadata = _jsonObject(
      jsonDecode(packageJson.readAsStringSync()),
    );
    final String packageName = _requiredString(metadata, 'name');
    final Directory workspaceRoot = sourceRoot.parent;
    stdoutSink('Verifying extension package: $packageDirName');
    await _runCheckedPackageCommand(
      packageDirName: packageDirName,
      workingDirectory: workspaceRoot,
      executable: _npmExecutable(),
      arguments: <String>['run', 'test', '--workspace', packageName],
      commandRunner: commandRunner,
    );
    await _runCheckedPackageCommand(
      packageDirName: packageDirName,
      workingDirectory: workspaceRoot,
      executable: _npmExecutable(),
      arguments: <String>['run', 'build', '--workspace', packageName],
      commandRunner: commandRunner,
    );
  }
}

Future<void> _runCheckedPackageCommand({
  required String packageDirName,
  required Directory workingDirectory,
  required String executable,
  required List<String> arguments,
  required ExtensionCommandRunner commandRunner,
}) async {
  final ExtensionCommandResult result = await commandRunner(
    executable,
    arguments,
    workingDirectory: workingDirectory.path,
  );
  if (result.exitCode == 0) {
    return;
  }
  throw ExtensionVerificationException(
    message:
        'Extension package $packageDirName failed command: '
        '$executable ${arguments.join(' ')} (exit ${result.exitCode}).',
  );
}

Future<void> _generateBundledExtensions({
  required Directory sourceRoot,
  required Directory destinationRoot,
  required List<String> packageDirs,
}) async {
  final List<Map<String, Object?>> indexEntries = <Map<String, Object?>>[];
  for (final String packageDirName in packageDirs) {
    final Directory sourcePackage = Directory(
      '${sourceRoot.path}/$packageDirName',
    );
    final File sourcePackageJson = File('${sourcePackage.path}/package.json');
    final Directory sourceWidgetRoot = Directory(
      '${sourcePackage.path}/dist/widget',
    );
    if (!sourcePackageJson.existsSync() || !sourceWidgetRoot.existsSync()) {
      throw ExtensionVerificationException(
        message: 'Missing extension package output: $packageDirName',
      );
    }
    final Map<String, Object?> packageJson = _jsonObject(
      jsonDecode(sourcePackageJson.readAsStringSync()),
    );
    final Map<String, Object?> moduNote = _jsonObject(packageJson['moduNote']);
    final Directory destinationPackage = Directory(
      '${destinationRoot.path}/$packageDirName',
    );
    await destinationPackage.create(recursive: true);
    await sourcePackageJson.copy('${destinationPackage.path}/package.json');
    await _copyDirectory(
      sourceWidgetRoot,
      Directory('${destinationPackage.path}/dist/widget'),
    );
    final List<String> widgetAssetPaths = await _relativeFilePaths(
      root: destinationPackage,
      directory: Directory('${destinationPackage.path}/dist/widget'),
    );
    indexEntries.add(<String, Object?>{
      'id': moduNote['id'],
      'packageName': packageJson['name'],
      'packageVersion': packageJson['version'],
      'packageAssetPath': 'assets/extensions/$packageDirName/package.json',
      'assetRootPath': 'assets/extensions/$packageDirName',
      'widgetAssetPaths': widgetAssetPaths,
    });
  }
  final File indexFile = File('${destinationRoot.path}/extensions.json');
  final String encodedIndex = const JsonEncoder.withIndent(
    '  ',
  ).convert(<String, Object?>{'extensions': indexEntries});
  await indexFile.writeAsString('$encodedIndex\n');
}

Future<void> _copyDirectory(Directory source, Directory destination) async {
  await destination.create(recursive: true);
  await for (final FileSystemEntity entity in source.list(recursive: true)) {
    final String relativePath = entity.path.substring(source.path.length + 1);
    final String destinationPath = '${destination.path}/$relativePath';
    if (entity is Directory) {
      await Directory(destinationPath).create(recursive: true);
      continue;
    }
    if (entity is File) {
      await Directory(_parentPath(destinationPath)).create(recursive: true);
      await entity.copy(destinationPath);
    }
  }
}

Future<List<String>> _relativeFilePaths({
  required Directory root,
  required Directory directory,
}) async {
  final List<String> paths = <String>[];
  await for (final FileSystemEntity entity in directory.list(recursive: true)) {
    if (entity is! File) {
      continue;
    }
    paths.add(entity.path.substring(root.path.length + 1));
  }
  paths.sort();
  return paths;
}

Future<List<String>> _directoryDifferences({
  required Directory expectedRoot,
  required Directory actualRoot,
}) async {
  if (!actualRoot.existsSync()) {
    return <String>['assets/extensions is missing'];
  }
  final Map<String, List<int>> expectedFiles = await _fileContentsByPath(
    expectedRoot,
  );
  final Map<String, List<int>> actualFiles = await _fileContentsByPath(
    actualRoot,
  );
  final Set<String> allPaths = <String>{
    ...expectedFiles.keys,
    ...actualFiles.keys,
  };
  final List<String> differences = <String>[];
  for (final String path in allPaths.toList()..sort()) {
    final List<int>? expected = expectedFiles[path];
    final List<int>? actual = actualFiles[path];
    if (expected == null) {
      differences.add('unexpected asset $path');
      continue;
    }
    if (actual == null) {
      differences.add('missing asset $path');
      continue;
    }
    if (!_listEquals(expected, actual)) {
      differences.add('changed asset $path');
    }
  }
  return differences;
}

Future<Map<String, List<int>>> _fileContentsByPath(Directory root) async {
  final Map<String, List<int>> contents = <String, List<int>>{};
  await for (final FileSystemEntity entity in root.list(recursive: true)) {
    if (entity is! File) {
      continue;
    }
    contents[entity.path.substring(root.path.length + 1)] = await entity
        .readAsBytes();
  }
  return contents;
}

Map<String, Object?> _jsonObject(Object? value) {
  if (value is! Map) {
    throw const FormatException('Expected a JSON object.');
  }
  return <String, Object?>{
    for (final MapEntry<dynamic, dynamic> entry in value.entries)
      if (entry.key is String) entry.key as String: entry.value,
  };
}

String _requiredString(Map<String, Object?> object, String key) {
  final Object? value = object[key];
  if (value is String && value.isNotEmpty) {
    return value;
  }
  throw FormatException('Expected a non-empty string for $key.');
}

String _npmExecutable() {
  return Platform.isWindows ? 'npm.cmd' : 'npm';
}

Directory _defaultFirstPartyExtensionSourceRoot(Directory projectRoot) {
  return Directory(
    '${projectRoot.parent.path}${Platform.pathSeparator}modu-note-extension'
    '${Platform.pathSeparator}examples',
  );
}

String _parentPath(String path) {
  final int index = path.lastIndexOf('/');
  return index <= 0 ? '.' : path.substring(0, index);
}

bool _listEquals(List<int> left, List<int> right) {
  if (left.length != right.length) {
    return false;
  }
  for (int index = 0; index < left.length; index += 1) {
    if (left[index] != right[index]) {
      return false;
    }
  }
  return true;
}

/// Error raised when bundled extension verification cannot continue.
class ExtensionVerificationException implements Exception {
  /// Creates a verification exception.
  const ExtensionVerificationException({
    required this.message,
    this.exitCode = 1,
  });

  /// Redacted error message for command-line output.
  final String message;

  /// Process-style exit code.
  final int exitCode;

  @override
  String toString() {
    return message;
  }
}
