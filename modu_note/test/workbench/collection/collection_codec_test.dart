import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/workbench/collection/collection_codec.dart';
import 'package:modu_note/workbench/collection/collection_models.dart';

void main() {
  group('CollectionCodec', () {
    const CollectionCodec codec = CollectionCodec();

    test('round trips Collection root metadata', () {
      final CollectionRootMetadata metadata = CollectionRootMetadata(
        collectionId: 'collection-1',
        displayName: 'Study',
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026, 2),
      );

      final CollectionRootMetadata decoded = codec.decodeRootMetadata(
        codec.encodeRootMetadata(metadata),
      );

      expect(decoded, metadata);
    });

    test(
      'decodes note metadata without hydrating malformed document payload',
      () {
        final CollectionJsonMap noteJson = codec.encodeNoteFile(
          CollectionNoteFile(
            metadata: CollectionNoteMetadata(
              noteId: 'note-1',
              title: 'Algorithms',
              createdAt: DateTime.utc(2026),
              updatedAt: DateTime.utc(2026, 1, 2),
              lastOpenedAt: DateTime.utc(2026, 1, 3),
              template: 'grid',
              cover: 'dusk',
              previewText: 'Graph traversal',
              fingerprint: 'hash-1',
            ),
            assetReferences: <CollectionAttachmentReference>[
              const CollectionAttachmentReference(
                assetId: 'asset-1',
                relativePath: '_attachments/pdf/lecture.pdf',
                mimeType: 'application/pdf',
                byteSize: 42,
              ),
            ],
            documentPayload: <String, Object?>{'id': 'doc-1'},
            restorePayload: <String, Object?>{
              'selectedTool': 'pen',
              'selectedBrushStyle': <String, Object?>{},
              'selectedEraserMode': 'segment',
            },
          ),
        );
        final CollectionJsonMap payload =
            noteJson['payload']! as CollectionJsonMap;
        payload['document'] = 'malformed-document';

        final CollectionNoteMetadata metadata = codec.decodeNoteMetadataOnly(
          noteJson,
        );

        expect(metadata.noteId, 'note-1');
        expect(metadata.title, 'Algorithms');
        expect(
          () => codec.decodeNoteFile(noteJson),
          throwsA(
            isA<CollectionCodecException>().having(
              (CollectionCodecException error) => error.code,
              'code',
              'malformed-field',
            ),
          ),
        );
      },
    );

    test('rejects unsupported schema versions', () {
      final CollectionJsonMap json = codec.encodeSettings(
        const CollectionSettings(
          themePreference: 'system',
          defaultTemplate: 'ruled',
          defaultBrushColorValue: 0xFF000000,
          defaultBrushSize: 3.0,
          defaultEraserMode: 'segment',
        ),
      );
      json['schemaVersion'] = CollectionCodec.supportedSchemaVersion + 1;

      expect(
        () => codec.decodeSettings(json),
        throwsA(
          isA<CollectionCodecException>().having(
            (CollectionCodecException error) => error.code,
            'code',
            'unsupported-schema-version',
          ),
        ),
      );
    });

    test('rejects missing required fields', () {
      final CollectionJsonMap json = codec.encodeRootMetadata(
        CollectionRootMetadata(
          collectionId: 'collection-1',
          displayName: 'Study',
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ),
      );
      final CollectionJsonMap payload = json['payload']! as CollectionJsonMap;
      payload.remove('collectionId');

      expect(
        () => codec.decodeRootMetadata(json),
        throwsA(
          isA<CollectionCodecException>().having(
            (CollectionCodecException error) => error.code,
            'code',
            'missing-required-field',
          ),
        ),
      );
    });

    test('round trips provider sync state with unknown fields ignored', () {
      final CollectionJsonMap json = codec.encodeProviderSyncState(
        CollectionProviderSyncState(
          providerId: 'google_drive',
          remoteRootId: 'remote-root',
          changeCursor: 'cursor',
          lastSyncedAt: DateTime.utc(2026, 3),
          remoteFiles: <CollectionRemoteFileRecord>[
            const CollectionRemoteFileRecord(
              localId: 'note-1',
              relativePath: 'Algorithms.mnote',
              remoteFileId: 'remote-1',
              revision: 'rev-1',
              fingerprint: 'hash-1',
            ),
          ],
          pendingOperationIds: <String>['op-1'],
          lastRunSummary: '1 uploaded',
        ),
      );
      final CollectionJsonMap payload = json['payload']! as CollectionJsonMap;
      payload['futureCompatibleField'] = 'ignored';

      final CollectionProviderSyncState decoded = codec.decodeProviderSyncState(
        json,
      );

      expect(decoded.providerId, 'google_drive');
      expect(decoded.remoteFiles.single.remoteFileId, 'remote-1');
      expect(decoded.pendingOperationIds, <String>['op-1']);
      expect(decoded.lastRunSummary, '1 uploaded');
    });
  });
}
