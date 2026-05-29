import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

/// Result returned by a user extension archive import surface.
class ExtensionArchiveImportResult {
  /// Creates an import result.
  const ExtensionArchiveImportResult({required this.archiveFile});

  /// App-readable archive file copied or exposed by the picker plugin.
  final File archiveFile;
}

/// Error raised when a selected archive cannot be staged for validation.
class ExtensionArchiveImportException implements Exception {
  /// Creates an archive import exception.
  const ExtensionArchiveImportException({
    required this.reason,
    required this.message,
  });

  /// Stable reason used by UI diagnostics and tests.
  final String reason;

  /// Redacted user-facing message.
  final String message;

  @override
  String toString() {
    return '$reason: $message';
  }
}

/// Platform abstraction for selecting a user extension archive.
abstract interface class ExtensionArchiveImportService {
  /// Whether this platform can present an extension archive import surface.
  bool get isSupported;

  /// Lets the user choose a `.mnext` archive.
  Future<ExtensionArchiveImportResult?> pickArchive();
}

/// File picker based extension archive import service.
class FilePickerExtensionArchiveImportService
    implements ExtensionArchiveImportService {
  /// Creates a file picker archive import service.
  const FilePickerExtensionArchiveImportService();

  @override
  bool get isSupported {
    return !kIsWeb;
  }

  @override
  Future<ExtensionArchiveImportResult?> pickArchive() async {
    final FilePickerResult? result = await FilePicker.pickFiles(
      dialogTitle: 'Import ModuNote Extension',
      type: FileType.custom,
      allowedExtensions: const <String>['mnext'],
      allowMultiple: false,
      withData: true,
      withReadStream: false,
    );
    final PlatformFile? file = result?.files.singleOrNull;
    if (file == null) {
      return null;
    }
    final File stagedFile = await stageExtensionArchiveImport(
      sourceName: file.name,
      sourcePath: file.path,
      bytes: file.bytes,
      readStream: file.readStream,
    );
    return ExtensionArchiveImportResult(archiveFile: stagedFile);
  }
}

/// Copies a picker result into app-owned temporary staging before validation.
Future<File> stageExtensionArchiveImport({
  required String sourceName,
  String? sourcePath,
  Uint8List? bytes,
  Stream<List<int>>? readStream,
  Directory? temporaryDirectory,
}) async {
  if (!sourceName.toLowerCase().endsWith('.mnext')) {
    throw const ExtensionArchiveImportException(
      reason: 'unsupported-extension-archive-type',
      message: 'Selected file is not a ModuNote extension archive.',
    );
  }
  if (readStream == null && bytes == null && sourcePath == null) {
    throw const ExtensionArchiveImportException(
      reason: 'extension-archive-unreadable',
      message: 'Selected extension archive could not be read by this app.',
    );
  }
  final Directory effectiveTemporaryDirectory =
      temporaryDirectory ?? await getTemporaryDirectory();
  final Directory stagingDirectory = Directory(
    path.join(
      effectiveTemporaryDirectory.path,
      'modu_note_extension_imports',
      DateTime.now().microsecondsSinceEpoch.toRadixString(36),
    ),
  );
  try {
    await stagingDirectory.create(recursive: true);
    final File stagedFile = File(
      path.join(stagingDirectory.path, path.basename(sourceName)),
    );
    if (readStream != null) {
      final IOSink sink = stagedFile.openWrite();
      try {
        await readStream.pipe(sink);
      } on Object {
        await sink.close();
        rethrow;
      }
      return stagedFile;
    }
    if (bytes != null) {
      await stagedFile.writeAsBytes(bytes);
      return stagedFile;
    }
    if (sourcePath != null) {
      return File(sourcePath).copy(stagedFile.path);
    }
  } on ExtensionArchiveImportException {
    rethrow;
  } on Object {
    if (await stagingDirectory.exists()) {
      await stagingDirectory.delete(recursive: true);
    }
    throw const ExtensionArchiveImportException(
      reason: 'extension-archive-copy-failed',
      message: 'Selected extension archive could not be copied.',
    );
  }
  throw const ExtensionArchiveImportException(
    reason: 'extension-archive-unreadable',
    message: 'Selected extension archive could not be read by this app.',
  );
}
