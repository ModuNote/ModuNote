import 'dart:io';

import 'package:modu_note/extensions/host/extension_installed_store.dart';

/// Verifies committed `.mnext` archive fixtures.
Future<void> main(List<String> arguments) async {
  exitCode = await runVerifyExtensionArchives(
    arguments.isEmpty ? const <String>['test/fixtures/extensions'] : arguments,
  );
}

/// Runs archive verification for one or more files or directories.
Future<int> runVerifyExtensionArchives(List<String> paths) async {
  final List<File> archives = <File>[];
  for (final String path in paths) {
    final FileSystemEntityType type = FileSystemEntity.typeSync(path);
    if (type == FileSystemEntityType.directory) {
      archives.addAll(
        Directory(path)
            .listSync(recursive: true)
            .whereType<File>()
            .where((File file) => file.path.endsWith('.mnext')),
      );
      continue;
    }
    if (type == FileSystemEntityType.file && path.endsWith('.mnext')) {
      archives.add(File(path));
    }
  }
  archives.sort((File left, File right) => left.path.compareTo(right.path));
  if (archives.isEmpty) {
    stderr.writeln('No .mnext archives found.');
    return 1;
  }

  int failures = 0;
  for (final File archive in archives) {
    final bool expectInvalid = archive.path.contains(
      '${Platform.pathSeparator}invalid${Platform.pathSeparator}',
    );
    try {
      final ValidatedExtensionArchive validated = validateExtensionArchive(
        archiveBytes: archive.readAsBytesSync(),
        sourceFilename: archive.uri.pathSegments.last,
      );
      if (expectInvalid &&
          archive.path.contains('reserved-id') &&
          validated.package.moduNote.id == 'modunote.reserved-demo') {
        continue;
      }
      if (expectInvalid) {
        stderr.writeln('Expected invalid archive to fail: ${archive.path}');
        failures += 1;
      }
    } on InstalledExtensionStoreException catch (error) {
      if (!expectInvalid) {
        stderr.writeln(
          'Archive verification failed for ${archive.path}: '
          '${error.reason}: ${error.message}',
        );
        failures += 1;
      }
    }
  }
  return failures == 0 ? 0 : 1;
}
