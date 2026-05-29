import 'dart:io';

import 'package:modu_note/extensions/host/extension_installed_store.dart';

/// Creates deterministic `.mnext` extension archives from built packages.
Future<void> main(List<String> arguments) async {
  exitCode = await runPackageExtensionArchive(arguments);
}

/// Runs the extension archive packaging command.
Future<int> runPackageExtensionArchive(List<String> arguments) async {
  if (arguments.length != 2) {
    stderr.writeln(
      'Usage: dart run tool/package_extension_archive.dart '
      '<package-root> <output.mnext>',
    );
    return 64;
  }
  final Directory packageRoot = Directory(arguments[0]);
  final File outputFile = File(arguments[1]);
  if (!packageRoot.existsSync()) {
    stderr.writeln('Extension package root does not exist.');
    return 66;
  }
  try {
    final List<int> archiveBytes = createExtensionArchiveBytes(packageRoot);
    validateExtensionArchive(
      archiveBytes: archiveBytes,
      sourceFilename: outputFile.uri.pathSegments.last,
    );
    await outputFile.parent.create(recursive: true);
    await outputFile.writeAsBytes(archiveBytes);
    return 0;
  } on InstalledExtensionStoreException catch (error) {
    stderr.writeln('${error.reason}: ${error.message}');
    return 1;
  } on Object catch (error) {
    stderr.writeln('Extension archive packaging failed: $error');
    return 1;
  }
}
