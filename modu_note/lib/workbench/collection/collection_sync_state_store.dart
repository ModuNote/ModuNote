import 'dart:convert';
import 'dart:io';

import 'package:modu_note/workbench/collection/collection_codec.dart';
import 'package:modu_note/workbench/collection/collection_file_store.dart';
import 'package:modu_note/workbench/collection/collection_models.dart';
import 'package:modu_note/workbench/collection/collection_path_policy.dart';

/// Stores provider sync state without credentials.
abstract class CollectionProviderSyncStateStore {
  /// Loads provider state, returning `null` when no state exists.
  Future<CollectionProviderSyncState?> loadProviderState(String providerId);

  /// Saves provider state under the provider-scoped metadata path.
  Future<void> saveProviderState(CollectionProviderSyncState state);

  /// Removes provider state without deleting local Collection files.
  Future<void> resetProviderState(String providerId);
}

/// Local metadata implementation for provider sync state.
class LocalCollectionProviderSyncStateStore
    implements CollectionProviderSyncStateStore {
  /// Creates a local provider-state store.
  const LocalCollectionProviderSyncStateStore({
    required Directory root,
    CollectionCodec codec = const CollectionCodec(),
    CollectionAtomicWriter atomicWriter = const LocalCollectionAtomicWriter(),
  }) : _root = root,
       _codec = codec,
       _atomicWriter = atomicWriter;

  final Directory _root;
  final CollectionCodec _codec;
  final CollectionAtomicWriter _atomicWriter;

  @override
  Future<CollectionProviderSyncState?> loadProviderState(
    String providerId,
  ) async {
    final File file = _providerStateFile(providerId);
    if (!await file.exists()) {
      return null;
    }
    return _codec.decodeProviderSyncState(
      Map<String, Object?>.from(
        jsonDecode(await file.readAsString()) as Map<Object?, Object?>,
      ),
    );
  }

  @override
  Future<void> saveProviderState(CollectionProviderSyncState state) async {
    final File file = _providerStateFile(state.providerId);
    await _atomicWriter.writeText(
      file,
      jsonEncode(_codec.encodeProviderSyncState(state)),
      keepBackup: true,
    );
  }

  @override
  Future<void> resetProviderState(String providerId) async {
    final File file = _providerStateFile(providerId);
    if (await file.exists()) {
      await file.delete();
    }
  }

  File _providerStateFile(String providerId) {
    return File(
      <String>[
        _root.path,
        CollectionPathPolicy.metadataDirectoryName,
        'sync',
        'providers',
        '$providerId.json',
      ].join(Platform.pathSeparator),
    );
  }
}
