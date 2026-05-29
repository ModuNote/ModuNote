import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/workbench/collection/collection_location_service.dart';
import 'package:modu_note/workbench/collection/collection_models.dart';

/// Verifies platform Collection location decisions and recoverable failures.
void main() {
  group('LocalCollectionLocationService', () {
    late Directory root;

    setUp(() {
      root = Directory.systemTemp.createTempSync('modu_note_location_test_');
    });

    tearDown(() {
      if (root.existsSync()) {
        root.deleteSync(recursive: true);
      }
    });

    test('creates and opens user-selected desktop folders', () async {
      final LocalCollectionLocationService service =
          LocalCollectionLocationService(
            root: root,
            platform: CollectionPlatformFamily.macos,
          );
      final Directory selectedRoot = Directory('${root.path}/Selected');

      final CollectionLocationRef created = await service
          .createCollectionAtDirectory(selectedRoot);
      final CollectionLocationRef opened = await service
          .openCollectionAtDirectory(selectedRoot);

      expect(created.kind, CollectionLocationKind.localFileSystem);
      expect(opened, created);
      expect(selectedRoot.existsSync(), isTrue);
      expect(service.locationDecision().supportsDesktopFolderSelection, isTrue);
    });

    test('uses app-managed defaults on sandboxed mobile platforms', () async {
      final LocalCollectionLocationService service =
          LocalCollectionLocationService(
            root: root,
            platform: CollectionPlatformFamily.ios,
          );

      final CollectionLocationRef location = await service
          .defaultLocalCollectionLocation();
      final CollectionLocationDecision decision = service.locationDecision();

      expect(location.kind, CollectionLocationKind.appManaged);
      expect(decision.supportsDesktopFolderSelection, isFalse);
      expect(decision.supportsAndroidSharedStorage, isFalse);
    });

    test('feature-gates Android document-tree shared storage', () async {
      final LocalCollectionLocationService disabledService =
          LocalCollectionLocationService(
            root: root,
            platform: CollectionPlatformFamily.android,
          );

      expect(
        () => disabledService.openAndroidDocumentTree(
          persistedTreeUri: 'content://tree/primary%3AModuNote',
        ),
        throwsA(
          isA<CollectionLocationException>().having(
            (CollectionLocationException error) => error.code,
            'code',
            'shared-storage-feature-gated',
          ),
        ),
      );
      expect(
        disabledService.locationDecision().requiresGrantPersistenceVerification,
        isTrue,
      );

      final LocalCollectionLocationService enabledService =
          LocalCollectionLocationService(
            root: root,
            platform: CollectionPlatformFamily.android,
            androidSharedStorageEnabled: true,
          );
      final CollectionLocationRef location = await enabledService
          .openAndroidDocumentTree(
            persistedTreeUri: 'content://tree/primary%3AModuNote',
          );

      expect(location.kind, CollectionLocationKind.documentTree);
      expect(
        enabledService.locationDecision().sharedStorageFeatureReady,
        isTrue,
      );
    });
  });
}
