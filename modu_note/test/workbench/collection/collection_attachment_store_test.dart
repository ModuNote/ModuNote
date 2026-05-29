import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/workbench/collection/collection_attachment_store.dart';
import 'package:modu_note/workbench/collection/collection_models.dart';

void main() {
  group('LocalCollectionAttachmentStore', () {
    late Directory root;

    setUp(() {
      root = Directory.systemTemp.createTempSync('modu_note_attachment_test_');
    });

    tearDown(() {
      if (root.existsSync()) {
        root.deleteSync(recursive: true);
      }
    });

    test('imports bytes under a Collection-relative attachment tree', () async {
      final LocalCollectionAttachmentStore store =
          LocalCollectionAttachmentStore(
            root: root,
            assetIdGenerator: () => 'asset-1',
          );

      final CollectionAttachmentReference reference = await store.importBytes(
        bytes: Uint8List.fromList(<int>[1, 2, 3]),
        originalFilename: 'Lecture.PDF',
        mimeType: 'application/pdf',
      );

      expect(reference.assetId, 'asset-1');
      expect(reference.relativePath, '_attachments/application/asset-1.pdf');
      expect(reference.byteSize, 3);
      expect(
        File('${root.path}/_attachments/application/asset-1.pdf').existsSync(),
        isTrue,
      );
    });

    test('rejects attachments over the configured size limit', () async {
      final LocalCollectionAttachmentStore store =
          LocalCollectionAttachmentStore(
            root: root,
            maxAttachmentBytes: 2,
            assetIdGenerator: () => 'asset-1',
          );

      expect(
        () => store.importBytes(
          bytes: Uint8List.fromList(<int>[1, 2, 3]),
          originalFilename: 'large.bin',
          mimeType: 'application/octet-stream',
        ),
        throwsA(
          isA<CollectionAttachmentException>().having(
            (CollectionAttachmentException error) => error.code,
            'code',
            'attachment-too-large',
          ),
        ),
      );
    });

    test(
      'cleans up unreferenced assets without deleting referenced ones',
      () async {
        int counter = 0;
        final LocalCollectionAttachmentStore store =
            LocalCollectionAttachmentStore(
              root: root,
              assetIdGenerator: () {
                counter += 1;
                return 'asset-$counter';
              },
            );
        await store.importBytes(
          bytes: Uint8List.fromList(<int>[1]),
          originalFilename: 'keep.pdf',
          mimeType: 'application/pdf',
        );
        await store.importBytes(
          bytes: Uint8List.fromList(<int>[2]),
          originalFilename: 'drop.pdf',
          mimeType: 'application/pdf',
        );

        final List<String> deletedAssetIds = await store
            .cleanupUnreferencedAssets(referencedAssetIds: <String>{'asset-1'});

        expect(deletedAssetIds, <String>['asset-2']);
        expect(
          File(
            '${root.path}/_attachments/application/asset-1.pdf',
          ).existsSync(),
          isTrue,
        );
        expect(
          File(
            '${root.path}/_attachments/application/asset-2.pdf',
          ).existsSync(),
          isFalse,
        );
      },
    );
  });
}
