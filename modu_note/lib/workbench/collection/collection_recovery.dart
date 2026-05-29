import 'dart:convert';
import 'dart:io';

import 'package:modu_note/workbench/collection/collection_codec.dart';
import 'package:modu_note/workbench/collection/collection_file_store.dart';
import 'package:modu_note/workbench/collection/collection_models.dart';

/// Recovers durable Collection files after interrupted or corrupt writes.
class CollectionDurableFileRecovery {
  /// Creates a durable file recovery helper.
  const CollectionDurableFileRecovery({
    CollectionCodec codec = const CollectionCodec(),
    CollectionAtomicWriter atomicWriter = const LocalCollectionAtomicWriter(),
  }) : _codec = codec,
       _atomicWriter = atomicWriter;

  final CollectionCodec _codec;
  final CollectionAtomicWriter _atomicWriter;

  /// Recovers a durable JSON file from target, temp siblings, or backup.
  Future<T?> recoverDurableFile<T>({
    required File target,
    required T Function(CollectionJsonMap json) decode,
  }) async {
    final String? recoveredText = await _atomicWriter.recoverText(
      target,
      isValid: (String contents) {
        return _tryDecode(contents, decode) != null;
      },
    );
    if (recoveredText == null) {
      return null;
    }
    return decode(_decodeJsonMap(recoveredText));
  }

  /// Recovers `index.json` or rebuilds it when no valid cache survives.
  Future<CollectionIndex> recoverIndexOrRebuild({
    required File target,
    required CollectionIndex Function() rebuild,
  }) async {
    final CollectionIndex? recoveredIndex =
        await recoverDurableFile<CollectionIndex>(
          target: target,
          decode: _codec.decodeIndex,
        );
    if (recoveredIndex != null) {
      return recoveredIndex;
    }

    final CollectionIndex rebuiltIndex = rebuild();
    await _atomicWriter.writeText(
      target,
      jsonEncode(_codec.encodeIndex(rebuiltIndex)),
      keepBackup: false,
    );
    return rebuiltIndex;
  }

  T? _tryDecode<T>(String contents, T Function(CollectionJsonMap json) decode) {
    try {
      return decode(_decodeJsonMap(contents));
    } on CollectionCodecException {
      return null;
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  CollectionJsonMap _decodeJsonMap(String contents) {
    final Object? decoded = jsonDecode(contents);
    if (decoded is Map<Object?, Object?>) {
      return Map<String, Object?>.from(decoded);
    }
    throw const FormatException('Expected a JSON object.');
  }
}
