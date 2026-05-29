import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/workbench/collection/collection_models.dart';
import 'package:modu_note/workbench/collection/collection_sync.dart';
import 'package:modu_note/workbench/collection/collection_sync_state_store.dart';

/// Verifies provider-neutral sync foundation behavior.
void main() {
  group('CollectionSyncCoordinator', () {
    test('runs one sync at a time and coalesces a follow-up run', () async {
      final _FakeSyncAdapter adapter = _FakeSyncAdapter();
      final CollectionSyncCoordinator coordinator = CollectionSyncCoordinator(
        adapters: <CollectionSyncAdapter>[adapter],
        automaticTriggerDelay: Duration.zero,
      );
      addTearDown(coordinator.dispose);

      final Future<CollectionSyncRunSummary> first = coordinator.requestSync(
        collectionId: 'collection-1',
        providerId: 'fake',
        trigger: CollectionSyncTrigger.manual,
      );
      await adapter.waitForActiveRunCount(1);
      final Future<CollectionSyncRunSummary> second = coordinator.requestSync(
        collectionId: 'collection-1',
        providerId: 'fake',
        trigger: CollectionSyncTrigger.repositorySave,
      );

      adapter.completeNextRun();
      final CollectionSyncRunSummary firstSummary = await first;
      await adapter.waitForActiveRunCount(2);
      adapter.completeNextRun();
      final CollectionSyncRunSummary secondSummary = await second;

      expect(adapter.requests, hasLength(2));
      expect(firstSummary.runId, 'run-1');
      expect(secondSummary.runId, 'run-2');
      expect(
        adapter.requests.last.trigger,
        CollectionSyncTrigger.repositorySave,
      );
    });

    test('debounces bursty automatic triggers', () async {
      final _FakeSyncAdapter adapter = _FakeSyncAdapter();
      final CollectionSyncCoordinator coordinator = CollectionSyncCoordinator(
        adapters: <CollectionSyncAdapter>[adapter],
        automaticTriggerDelay: const Duration(milliseconds: 20),
      );
      addTearDown(coordinator.dispose);

      final Future<CollectionSyncRunSummary> first = coordinator.requestSync(
        collectionId: 'collection-1',
        providerId: 'fake',
        trigger: CollectionSyncTrigger.repositorySave,
      );
      final Future<CollectionSyncRunSummary> second = coordinator.requestSync(
        collectionId: 'collection-1',
        providerId: 'fake',
        trigger: CollectionSyncTrigger.filesystemEvent,
      );

      expect(identical(first, second), isTrue);
      await adapter.waitForActiveRunCount(1);
      adapter.completeNextRun();
      final CollectionSyncRunSummary summary = await first;

      expect(summary.runId, 'run-1');
      expect(adapter.requests, hasLength(1));
    });
  });

  group('LocalCollectionProviderSyncStateStore', () {
    late Directory root;

    setUp(() {
      root = Directory.systemTemp.createTempSync('modu_note_sync_state_test_');
    });

    tearDown(() {
      if (root.existsSync()) {
        root.deleteSync(recursive: true);
      }
    });

    test('persists provider state under provider-scoped metadata', () async {
      final LocalCollectionProviderSyncStateStore store =
          LocalCollectionProviderSyncStateStore(root: root);
      final CollectionProviderSyncState state = CollectionProviderSyncState(
        providerId: 'google_drive',
        remoteFiles: const <CollectionRemoteFileRecord>[
          CollectionRemoteFileRecord(
            localId: 'note-1',
            relativePath: 'Notes/Intro.mnote',
            remoteFileId: 'remote-1',
            revision: 'rev-1',
          ),
        ],
        pendingOperationIds: const <String>['op-1'],
        changeCursor: 'cursor-1',
        lastSyncedAt: DateTime.utc(2026, 5, 28),
        lastRunSummary: '1 uploaded',
      );

      await store.saveProviderState(state);
      final CollectionProviderSyncState? loaded = await store.loadProviderState(
        'google_drive',
      );

      expect(loaded, isNotNull);
      expect(loaded!.providerId, 'google_drive');
      expect(loaded.remoteFiles.single.remoteFileId, 'remote-1');
      expect(
        File(
          '${root.path}/.modu_note/sync/providers/google_drive.json',
        ).existsSync(),
        isTrue,
      );

      await store.resetProviderState('google_drive');
      expect(await store.loadProviderState('google_drive'), isNull);
    });
  });
}

class _FakeSyncAdapter implements CollectionSyncAdapter {
  final List<CollectionSyncRequest> requests = <CollectionSyncRequest>[];
  final List<Completer<CollectionSyncRunSummary>> _completers =
      <Completer<CollectionSyncRunSummary>>[];

  @override
  CollectionSyncProviderRecord get provider {
    return const CollectionSyncProviderRecord(
      providerId: 'fake',
      displayName: 'Fake',
      capabilities: CollectionSyncProviderCapabilities(
        supportsUpload: true,
        supportsDownload: true,
        supportsMove: true,
        supportsDelete: true,
        supportsChangeCursor: true,
      ),
    );
  }

  @override
  Future<CollectionSyncRunSummary> synchronize(CollectionSyncRequest request) {
    requests.add(request);
    final Completer<CollectionSyncRunSummary> completer =
        Completer<CollectionSyncRunSummary>();
    _completers.add(completer);
    return completer.future;
  }

  Future<void> waitForActiveRunCount(int count) async {
    for (int attempt = 0; attempt < 50; attempt += 1) {
      if (_completers.length >= count) {
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    fail('Timed out waiting for fake sync run.');
  }

  void completeNextRun() {
    final int index = _completers.indexWhere((
      Completer<CollectionSyncRunSummary> completer,
    ) {
      return !completer.isCompleted;
    });
    if (index < 0) {
      fail('No pending fake sync run to complete.');
    }
    final DateTime timestamp = DateTime.utc(2026, 5, 28, 12, index);
    _completers[index].complete(
      CollectionSyncRunSummary(
        runId: 'run-${index + 1}',
        collectionId: requests[index].collectionId,
        providerId: requests[index].providerId,
        startedAt: timestamp,
        finishedAt: timestamp,
      ),
    );
  }
}
