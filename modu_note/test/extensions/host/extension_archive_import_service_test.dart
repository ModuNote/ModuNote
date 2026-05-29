import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/extensions/host/extension_archive_import_service.dart';

/// Verifies staging behavior for selected extension archive inputs.
void main() {
  test('stages archive bytes into app-owned temporary storage', () async {
    final Directory temporaryRoot = await Directory.systemTemp.createTemp(
      'modunote-import-bytes-',
    );
    addTearDown(() {
      if (temporaryRoot.existsSync()) {
        temporaryRoot.deleteSync(recursive: true);
      }
    });
    final Uint8List bytes = Uint8List.fromList(utf8.encode('archive'));

    final File staged = await stageExtensionArchiveImport(
      sourceName: 'demo.mnext',
      bytes: bytes,
      temporaryDirectory: temporaryRoot,
    );

    expect(staged.path.startsWith(temporaryRoot.path), isTrue);
    expect(staged.readAsBytesSync(), bytes);
  });

  test('stages archive streams when no direct path is available', () async {
    final Directory temporaryRoot = await Directory.systemTemp.createTemp(
      'modunote-import-stream-',
    );
    addTearDown(() {
      if (temporaryRoot.existsSync()) {
        temporaryRoot.deleteSync(recursive: true);
      }
    });
    final Stream<List<int>> stream = Stream<List<int>>.fromIterable(<List<int>>[
      utf8.encode('chunk-1-'),
      utf8.encode('chunk-2'),
    ]);

    final File staged = await stageExtensionArchiveImport(
      sourceName: 'demo.mnext',
      readStream: stream,
      temporaryDirectory: temporaryRoot,
    );

    expect(staged.path.startsWith(temporaryRoot.path), isTrue);
    expect(staged.readAsStringSync(), 'chunk-1-chunk-2');
  });

  test('reports an unreadable archive when no staging input is available', () {
    expect(
      () => stageExtensionArchiveImport(sourceName: 'demo.mnext'),
      throwsA(
        isA<ExtensionArchiveImportException>().having(
          (ExtensionArchiveImportException error) => error.reason,
          'reason',
          'extension-archive-unreadable',
        ),
      ),
    );
  });

  test('rejects unsupported archive filenames before staging', () {
    expect(
      () => stageExtensionArchiveImport(
        sourceName: 'demo.zip',
        bytes: Uint8List(0),
      ),
      throwsA(
        isA<ExtensionArchiveImportException>().having(
          (ExtensionArchiveImportException error) => error.reason,
          'reason',
          'unsupported-extension-archive-type',
        ),
      ),
    );
  });
}
