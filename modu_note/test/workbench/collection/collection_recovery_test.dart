import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/workbench/collection/collection_codec.dart';
import 'package:modu_note/workbench/collection/collection_file_store.dart';
import 'package:modu_note/workbench/collection/collection_models.dart';
import 'package:modu_note/workbench/collection/collection_recovery.dart';

void main() {
  group('CollectionDurableFileRecovery', () {
    late Directory root;
    late CollectionCodec codec;
    late CollectionDurableFileRecovery recovery;
    late LocalCollectionAtomicWriter writer;

    setUp(() {
      root = Directory.systemTemp.createTempSync('modu_note_recovery_test_');
      codec = const CollectionCodec();
      writer = const LocalCollectionAtomicWriter();
      recovery = CollectionDurableFileRecovery(
        codec: codec,
        atomicWriter: writer,
      );
    });

    tearDown(() {
      if (root.existsSync()) {
        root.deleteSync(recursive: true);
      }
    });

    test(
      'recovers metadata from a valid backup after target corruption',
      () async {
        final File target = File('${root.path}/manifest.json');
        final CollectionManifest oldManifest = CollectionManifest(
          writeEpoch: 1,
          folderRecords: const <CollectionManifestFolderRecord>[],
          noteRecords: const <CollectionManifestNoteRecord>[],
        );
        final CollectionManifest newManifest = CollectionManifest(
          writeEpoch: 2,
          folderRecords: const <CollectionManifestFolderRecord>[],
          noteRecords: const <CollectionManifestNoteRecord>[],
        );

        await writer.writeText(
          target,
          jsonEncode(codec.encodeManifest(oldManifest)),
          keepBackup: true,
        );
        await writer.writeText(
          target,
          jsonEncode(codec.encodeManifest(newManifest)),
          keepBackup: true,
        );
        await target.writeAsString('corrupt-manifest');

        final CollectionManifest? recovered = await recovery
            .recoverDurableFile<CollectionManifest>(
              target: target,
              decode: codec.decodeManifest,
            );

        expect(recovered, isNotNull);
        expect(recovered!.writeEpoch, 1);
        expect(
          codec
              .decodeManifest(_jsonMap(await target.readAsString()))
              .writeEpoch,
          1,
        );
      },
    );

    test('recovers a note file from an interrupted temp sibling', () async {
      final File target = File('${root.path}/Algorithms.mnote');
      final CollectionNoteFile noteFile = CollectionNoteFile(
        metadata: CollectionNoteMetadata(
          noteId: 'note-1',
          title: 'Algorithms',
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026, 1, 2),
          template: 'grid',
          cover: 'dusk',
          previewText: 'Graph traversal',
        ),
        documentPayload: <String, Object?>{'id': 'doc-1'},
        restorePayload: <String, Object?>{
          'selectedTool': 'pen',
          'selectedBrushStyle': <String, Object?>{
            'tool': 'pen',
            'colorValue': 0xFF000000,
            'size': 3.0,
            'opacity': 1.0,
          },
          'selectedEraserMode': 'segment',
        },
        assetReferences: const <CollectionAttachmentReference>[],
      );
      await target.writeAsString('corrupt-note');
      final File temp = File('${target.path}.tmp.1000');
      await temp.writeAsString(jsonEncode(codec.encodeNoteFile(noteFile)));

      final CollectionNoteFile? recovered = await recovery
          .recoverDurableFile<CollectionNoteFile>(
            target: target,
            decode: codec.decodeNoteFile,
          );

      expect(recovered, isNotNull);
      expect(recovered!.metadata.noteId, 'note-1');
      expect(
        codec
            .decodeNoteFile(_jsonMap(await target.readAsString()))
            .metadata
            .noteId,
        'note-1',
      );
    });

    test(
      'rebuilds invalid index cache when no valid recovery candidate exists',
      () async {
        final File target = File('${root.path}/index.json');
        await target.writeAsString('corrupt-index');
        final CollectionIndex rebuiltIndex = CollectionIndex(
          revision: 1,
          notePaths: const <String>['Algorithms.mnote'],
          folderPaths: const <String>['Courses'],
          updatedAt: DateTime.utc(2026),
        );

        final CollectionIndex recovered = await recovery.recoverIndexOrRebuild(
          target: target,
          rebuild: () => rebuiltIndex,
        );

        expect(recovered.revision, 1);
        final CollectionIndex persisted = codec.decodeIndex(
          _jsonMap(await target.readAsString()),
        );
        expect(persisted.notePaths, <String>['Algorithms.mnote']);
      },
    );
  });
}

CollectionJsonMap _jsonMap(String contents) {
  return Map<String, Object?>.from(
    jsonDecode(contents) as Map<Object?, Object?>,
  );
}
