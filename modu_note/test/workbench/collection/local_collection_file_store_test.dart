import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/workbench/collection/collection_file_store.dart';
import 'package:modu_note/workbench/collection/collection_path_policy.dart';

void main() {
  group('LocalCollectionFileStore', () {
    late Directory root;
    late CollectionPathPolicy pathPolicy;
    late LocalCollectionFileStore fileStore;

    setUp(() {
      root = Directory.systemTemp.createTempSync('modu_note_collection_test_');
      pathPolicy = const CollectionPathPolicy();
      fileStore = LocalCollectionFileStore(root: root, pathPolicy: pathPolicy);
    });

    tearDown(() {
      if (root.existsSync()) {
        root.deleteSync(recursive: true);
      }
    });

    test('writes and reads text through the atomic writer', () async {
      final CollectionRelativePath path = pathPolicy.validateRelativePath(
        'Courses/Algorithms.mnote',
      );

      await fileStore.writeTextAtomic(path, 'v1');

      expect(await fileStore.exists(path), isTrue);
      expect(await fileStore.readText(path), 'v1');
    });

    test('keeps a backup and recovers from an invalid target', () async {
      final LocalCollectionAtomicWriter writer =
          const LocalCollectionAtomicWriter();
      final File target = File('${root.path}/manifest.json');

      await writer.writeText(target, '{"valid":true}', keepBackup: true);
      await writer.writeText(target, '{"valid":false}', keepBackup: true);
      await target.writeAsString('not-json');

      final String? recovered = await writer.recoverText(
        target,
        isValid: (String contents) => contents.contains('"valid":true'),
      );

      expect(recovered, '{"valid":true}');
      expect(await target.readAsString(), '{"valid":true}');
    });

    test('recovers the newest valid interrupted temp sibling', () async {
      final LocalCollectionAtomicWriter writer =
          const LocalCollectionAtomicWriter();
      final File target = File('${root.path}/manifest.json');

      await writer.writeText(target, '{"version":"old"}', keepBackup: true);
      await target.writeAsString('not-json');
      final File temp = File('${target.path}.tmp.999');
      await temp.writeAsString('{"version":"temp"}');

      final String? recovered = await writer.recoverText(
        target,
        isValid: (String contents) => contents.startsWith('{"version"'),
      );

      expect(recovered, '{"version":"temp"}');
      expect(await target.readAsString(), '{"version":"temp"}');
    });

    test('lists files without following symlinks', () async {
      final CollectionRelativePath folder = pathPolicy.validateRelativePath(
        'Courses',
      );
      final CollectionRelativePath file = pathPolicy.validateRelativePath(
        'Courses/Algorithms.mnote',
      );
      await fileStore.createDirectory(folder);
      await fileStore.writeTextAtomic(file, 'note');

      final Link link = Link('${root.path}/Courses/link.mnote');
      bool symlinkCreated = false;
      try {
        link.createSync('${root.path}/${file.value}');
        symlinkCreated = true;
      } on FileSystemException {
        symlinkCreated = false;
      } on UnsupportedError {
        symlinkCreated = false;
      }

      final List<CollectionFileStoreEntry> entries = await fileStore.list(
        folder,
      );
      final List<String> paths = entries
          .map((CollectionFileStoreEntry entry) => entry.relativePath.value)
          .toList(growable: false);

      expect(paths, contains('Courses/Algorithms.mnote'));
      if (symlinkCreated) {
        final CollectionFileStoreEntry linkEntry = entries.singleWhere((
          CollectionFileStoreEntry entry,
        ) {
          return entry.relativePath.value == 'Courses/link.mnote';
        });
        expect(linkEntry.type, CollectionFileStoreEntryType.symlink);
      }
    });
  });
}
