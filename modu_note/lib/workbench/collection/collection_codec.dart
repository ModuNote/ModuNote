import 'package:modu_note/workbench/collection/collection_models.dart';

/// Error raised when a Collection durable file cannot be decoded safely.
class CollectionCodecException implements Exception {
  /// Creates a Collection codec exception.
  const CollectionCodecException({
    required this.code,
    required this.message,
    this.kind,
    this.schemaVersion,
  });

  /// Stable error code suitable for diagnostics.
  final String code;

  /// Human-readable developer message.
  final String message;

  /// Durable file kind, when available.
  final String? kind;

  /// Durable file schema version, when available.
  final int? schemaVersion;

  @override
  String toString() {
    return 'CollectionCodecException($code, $message)';
  }
}

/// Encodes and decodes versioned Collection durable JSON envelopes.
class CollectionCodec {
  /// Creates a Collection codec.
  const CollectionCodec();

  /// Current supported durable envelope schema version.
  static const int supportedSchemaVersion = 1;

  /// Durable kind for `.modu_note/collection.json`.
  static const String collectionKind = 'modu_note.collection';

  /// Durable kind for `.modu_note/manifest.json`.
  static const String manifestKind = 'modu_note.manifest';

  /// Durable kind for `.mnote` files.
  static const String noteKind = 'modu_note.note';

  /// Durable kind for `.modu_note/settings.json`.
  static const String settingsKind = 'modu_note.settings';

  /// Durable kind for `.modu_note/index.json`.
  static const String indexKind = 'modu_note.index';

  /// Durable kind for `.modu_note/trash.json`.
  static const String trashKind = 'modu_note.trash';

  /// Durable kind for provider sync-state files.
  static const String providerSyncStateKind = 'modu_note.provider_sync_state';

  /// Encodes Collection root metadata into a durable envelope.
  CollectionJsonMap encodeRootMetadata(CollectionRootMetadata metadata) {
    return _encodeEnvelope(
      kind: collectionKind,
      payload: <String, Object?>{
        'collectionId': metadata.collectionId,
        'displayName': metadata.displayName,
        'formatVersion': metadata.formatVersion,
        'createdAt': _dateToJson(metadata.createdAt),
        'updatedAt': _dateToJson(metadata.updatedAt),
      },
    );
  }

  /// Decodes Collection root metadata from a durable envelope.
  CollectionRootMetadata decodeRootMetadata(CollectionJsonMap json) {
    final CollectionJsonMap payload = _decodeEnvelope(
      json,
      expectedKind: collectionKind,
    );
    return CollectionRootMetadata(
      collectionId: _requiredString(payload, 'collectionId'),
      displayName: _requiredString(payload, 'displayName'),
      formatVersion: _requiredInt(payload, 'formatVersion'),
      createdAt: _requiredDate(payload, 'createdAt'),
      updatedAt: _requiredDate(payload, 'updatedAt'),
    );
  }

  /// Encodes durable manifest state.
  CollectionJsonMap encodeManifest(CollectionManifest manifest) {
    return _encodeEnvelope(
      kind: manifestKind,
      payload: <String, Object?>{
        'writeEpoch': manifest.writeEpoch,
        'folders': manifest.folderRecords
            .map(_encodeManifestFolderRecord)
            .toList(growable: false),
        'notes': manifest.noteRecords
            .map(_encodeManifestNoteRecord)
            .toList(growable: false),
      },
    );
  }

  /// Decodes durable manifest state.
  CollectionManifest decodeManifest(CollectionJsonMap json) {
    final CollectionJsonMap payload = _decodeEnvelope(
      json,
      expectedKind: manifestKind,
    );
    return CollectionManifest(
      writeEpoch: _requiredInt(payload, 'writeEpoch'),
      folderRecords: _requiredList(
        payload,
        'folders',
      ).map(_decodeManifestFolderRecord).toList(growable: false),
      noteRecords: _requiredList(
        payload,
        'notes',
      ).map(_decodeManifestNoteRecord).toList(growable: false),
    );
  }

  /// Encodes a complete `.mnote` file.
  CollectionJsonMap encodeNoteFile(CollectionNoteFile noteFile) {
    return _encodeEnvelope(
      kind: noteKind,
      payload: <String, Object?>{
        'metadata': _encodeNoteMetadata(noteFile.metadata),
        'assets': noteFile.assetReferences
            .map(_encodeAttachmentReference)
            .toList(growable: false),
        'document': noteFile.documentPayload,
        'restore': noteFile.restorePayload,
      },
    );
  }

  /// Decodes a complete `.mnote` file.
  CollectionNoteFile decodeNoteFile(CollectionJsonMap json) {
    final CollectionJsonMap payload = _decodeEnvelope(
      json,
      expectedKind: noteKind,
    );
    return CollectionNoteFile(
      metadata: _decodeNoteMetadata(_requiredMap(payload, 'metadata')),
      assetReferences: _requiredList(
        payload,
        'assets',
      ).map(_decodeAttachmentReference).toList(growable: false),
      documentPayload: _requiredMap(payload, 'document'),
      restorePayload: _requiredMap(payload, 'restore'),
    );
  }

  /// Decodes only `.mnote` metadata without constructing editor document state.
  CollectionNoteMetadata decodeNoteMetadataOnly(CollectionJsonMap json) {
    final CollectionJsonMap payload = _decodeEnvelope(
      json,
      expectedKind: noteKind,
    );
    return _decodeNoteMetadata(_requiredMap(payload, 'metadata'));
  }

  /// Encodes Collection settings.
  CollectionJsonMap encodeSettings(CollectionSettings settings) {
    return _encodeEnvelope(
      kind: settingsKind,
      payload: <String, Object?>{
        'themePreference': settings.themePreference,
        'defaultTemplate': settings.defaultTemplate,
        'defaultBrushColorValue': settings.defaultBrushColorValue,
        'defaultBrushSize': settings.defaultBrushSize,
        'defaultEraserMode': settings.defaultEraserMode,
      },
    );
  }

  /// Decodes Collection settings.
  CollectionSettings decodeSettings(CollectionJsonMap json) {
    final CollectionJsonMap payload = _decodeEnvelope(
      json,
      expectedKind: settingsKind,
    );
    return CollectionSettings(
      themePreference: _requiredString(payload, 'themePreference'),
      defaultTemplate: _requiredString(payload, 'defaultTemplate'),
      defaultBrushColorValue: _requiredInt(payload, 'defaultBrushColorValue'),
      defaultBrushSize: _requiredDouble(payload, 'defaultBrushSize'),
      defaultEraserMode: _requiredString(payload, 'defaultEraserMode'),
    );
  }

  /// Encodes rebuildable index state.
  CollectionJsonMap encodeIndex(CollectionIndex index) {
    return _encodeEnvelope(
      kind: indexKind,
      payload: <String, Object?>{
        'revision': index.revision,
        'notePaths': index.notePaths,
        'folderPaths': index.folderPaths,
        'updatedAt': _dateToJson(index.updatedAt),
      },
    );
  }

  /// Decodes rebuildable index state.
  CollectionIndex decodeIndex(CollectionJsonMap json) {
    final CollectionJsonMap payload = _decodeEnvelope(
      json,
      expectedKind: indexKind,
    );
    return CollectionIndex(
      revision: _requiredInt(payload, 'revision'),
      notePaths: _requiredStringList(payload, 'notePaths'),
      folderPaths: _requiredStringList(payload, 'folderPaths'),
      updatedAt: _requiredDate(payload, 'updatedAt'),
    );
  }

  /// Encodes trash metadata.
  CollectionJsonMap encodeTrash(CollectionTrash trash) {
    return _encodeEnvelope(
      kind: trashKind,
      payload: <String, Object?>{
        'entries': trash.entries.map(_encodeTrashEntry).toList(growable: false),
        'tombstones': trash.tombstones
            .map(_encodeTombstone)
            .toList(growable: false),
      },
    );
  }

  /// Decodes trash metadata.
  CollectionTrash decodeTrash(CollectionJsonMap json) {
    final CollectionJsonMap payload = _decodeEnvelope(
      json,
      expectedKind: trashKind,
    );
    return CollectionTrash(
      entries: _requiredList(
        payload,
        'entries',
      ).map(_decodeTrashEntry).toList(growable: false),
      tombstones: _requiredList(
        payload,
        'tombstones',
      ).map(_decodeTombstone).toList(growable: false),
    );
  }

  /// Encodes provider sync state.
  CollectionJsonMap encodeProviderSyncState(CollectionProviderSyncState state) {
    final CollectionJsonMap payload = <String, Object?>{
      'providerId': state.providerId,
      'remoteFiles': state.remoteFiles
          .map(_encodeRemoteFileRecord)
          .toList(growable: false),
      'pendingOperationIds': state.pendingOperationIds,
    };
    _putIfNotNull(payload, 'remoteRootId', state.remoteRootId);
    _putIfNotNull(payload, 'changeCursor', state.changeCursor);
    _putIfNotNull(
      payload,
      'lastSyncedAt',
      _optionalDateToJson(state.lastSyncedAt),
    );
    _putIfNotNull(payload, 'lastRunSummary', state.lastRunSummary);
    return _encodeEnvelope(kind: providerSyncStateKind, payload: payload);
  }

  /// Decodes provider sync state.
  CollectionProviderSyncState decodeProviderSyncState(CollectionJsonMap json) {
    final CollectionJsonMap payload = _decodeEnvelope(
      json,
      expectedKind: providerSyncStateKind,
    );
    return CollectionProviderSyncState(
      providerId: _requiredString(payload, 'providerId'),
      remoteRootId: _optionalString(payload, 'remoteRootId'),
      changeCursor: _optionalString(payload, 'changeCursor'),
      lastSyncedAt: _optionalDate(payload, 'lastSyncedAt'),
      remoteFiles: _requiredList(
        payload,
        'remoteFiles',
      ).map(_decodeRemoteFileRecord).toList(growable: false),
      pendingOperationIds: _requiredStringList(payload, 'pendingOperationIds'),
      lastRunSummary: _optionalString(payload, 'lastRunSummary'),
    );
  }

  CollectionJsonMap _encodeEnvelope({
    required String kind,
    required CollectionJsonMap payload,
  }) {
    return <String, Object?>{
      'kind': kind,
      'schemaVersion': supportedSchemaVersion,
      'createdBy': 'ModuNote',
      'payload': payload,
    };
  }

  CollectionJsonMap _decodeEnvelope(
    CollectionJsonMap json, {
    required String expectedKind,
  }) {
    final String kind = _requiredString(json, 'kind');
    final int schemaVersion = _requiredInt(json, 'schemaVersion');
    if (kind != expectedKind) {
      throw CollectionCodecException(
        code: 'unexpected-kind',
        message: 'Expected $expectedKind but found $kind.',
        kind: kind,
        schemaVersion: schemaVersion,
      );
    }
    if (schemaVersion != supportedSchemaVersion) {
      throw CollectionCodecException(
        code: 'unsupported-schema-version',
        message: 'Unsupported schema version $schemaVersion for $kind.',
        kind: kind,
        schemaVersion: schemaVersion,
      );
    }
    return _requiredMap(json, 'payload');
  }
}

CollectionJsonMap _encodeManifestFolderRecord(
  CollectionManifestFolderRecord record,
) {
  return <String, Object?>{
    'folderId': record.folderId,
    'relativePath': record.relativePath,
    'title': record.title,
    'accentColorValue': record.accentColorValue,
    'createdAt': _dateToJson(record.createdAt),
    'updatedAt': _dateToJson(record.updatedAt),
    'isFavorite': record.isFavorite,
  };
}

CollectionManifestFolderRecord _decodeManifestFolderRecord(Object? value) {
  final CollectionJsonMap json = _asMap(value);
  return CollectionManifestFolderRecord(
    folderId: _requiredString(json, 'folderId'),
    relativePath: _requiredString(json, 'relativePath'),
    title:
        _optionalString(json, 'title') ??
        _titleFromPath(_requiredString(json, 'relativePath')),
    accentColorValue: _optionalInt(json, 'accentColorValue') ?? 0xFF2F6B5F,
    createdAt:
        _optionalDate(json, 'createdAt') ?? _requiredDate(json, 'updatedAt'),
    updatedAt: _requiredDate(json, 'updatedAt'),
    isFavorite: _optionalBool(json, 'isFavorite') ?? false,
  );
}

CollectionJsonMap _encodeManifestNoteRecord(
  CollectionManifestNoteRecord record,
) {
  return <String, Object?>{
    'noteId': record.noteId,
    'relativePath': record.relativePath,
    'updatedAt': _dateToJson(record.updatedAt),
  };
}

CollectionManifestNoteRecord _decodeManifestNoteRecord(Object? value) {
  final CollectionJsonMap json = _asMap(value);
  return CollectionManifestNoteRecord(
    noteId: _requiredString(json, 'noteId'),
    relativePath: _requiredString(json, 'relativePath'),
    updatedAt: _requiredDate(json, 'updatedAt'),
  );
}

CollectionJsonMap _encodeNoteMetadata(CollectionNoteMetadata metadata) {
  final CollectionJsonMap json = <String, Object?>{
    'noteId': metadata.noteId,
    'title': metadata.title,
    'createdAt': _dateToJson(metadata.createdAt),
    'updatedAt': _dateToJson(metadata.updatedAt),
    'template': metadata.template,
    'cover': metadata.cover,
    'previewText': metadata.previewText,
    'isPinned': metadata.isPinned,
  };
  _putIfNotNull(
    json,
    'lastOpenedAt',
    _optionalDateToJson(metadata.lastOpenedAt),
  );
  _putIfNotNull(json, 'fingerprint', metadata.fingerprint);
  return json;
}

CollectionNoteMetadata _decodeNoteMetadata(CollectionJsonMap json) {
  return CollectionNoteMetadata(
    noteId: _requiredString(json, 'noteId'),
    title: _requiredString(json, 'title'),
    createdAt: _requiredDate(json, 'createdAt'),
    updatedAt: _requiredDate(json, 'updatedAt'),
    lastOpenedAt: _optionalDate(json, 'lastOpenedAt'),
    isPinned: _optionalBool(json, 'isPinned') ?? false,
    template: _requiredString(json, 'template'),
    cover: _requiredString(json, 'cover'),
    previewText: _requiredString(json, 'previewText'),
    fingerprint: _optionalString(json, 'fingerprint'),
  );
}

CollectionJsonMap _encodeAttachmentReference(
  CollectionAttachmentReference reference,
) {
  final CollectionJsonMap json = <String, Object?>{
    'assetId': reference.assetId,
    'relativePath': reference.relativePath,
    'mimeType': reference.mimeType,
  };
  _putIfNotNull(json, 'byteSize', reference.byteSize);
  return json;
}

CollectionAttachmentReference _decodeAttachmentReference(Object? value) {
  final CollectionJsonMap json = _asMap(value);
  return CollectionAttachmentReference(
    assetId: _requiredString(json, 'assetId'),
    relativePath: _requiredString(json, 'relativePath'),
    mimeType: _requiredString(json, 'mimeType'),
    byteSize: _optionalInt(json, 'byteSize'),
  );
}

CollectionJsonMap _encodeTrashEntry(CollectionTrashEntry entry) {
  return <String, Object?>{
    'itemId': entry.itemId,
    'itemKind': entry.itemKind,
    'title': entry.title,
    'originalPath': entry.originalPath,
    'deletedAt': _dateToJson(entry.deletedAt),
    'attachmentIds': entry.attachmentIds,
  };
}

CollectionTrashEntry _decodeTrashEntry(Object? value) {
  final CollectionJsonMap json = _asMap(value);
  return CollectionTrashEntry(
    itemId: _requiredString(json, 'itemId'),
    itemKind: _requiredString(json, 'itemKind'),
    title: _requiredString(json, 'title'),
    originalPath: _requiredString(json, 'originalPath'),
    deletedAt: _requiredDate(json, 'deletedAt'),
    attachmentIds: _requiredStringList(json, 'attachmentIds'),
  );
}

CollectionJsonMap _encodeTombstone(CollectionTombstone tombstone) {
  return <String, Object?>{
    'itemId': tombstone.itemId,
    'itemKind': tombstone.itemKind,
    'originalPath': tombstone.originalPath,
    'deletedAt': _dateToJson(tombstone.deletedAt),
  };
}

CollectionTombstone _decodeTombstone(Object? value) {
  final CollectionJsonMap json = _asMap(value);
  return CollectionTombstone(
    itemId: _requiredString(json, 'itemId'),
    itemKind: _requiredString(json, 'itemKind'),
    originalPath: _requiredString(json, 'originalPath'),
    deletedAt: _requiredDate(json, 'deletedAt'),
  );
}

CollectionJsonMap _encodeRemoteFileRecord(CollectionRemoteFileRecord record) {
  final CollectionJsonMap json = <String, Object?>{
    'localId': record.localId,
    'relativePath': record.relativePath,
    'remoteFileId': record.remoteFileId,
    'revision': record.revision,
  };
  _putIfNotNull(json, 'fingerprint', record.fingerprint);
  return json;
}

CollectionRemoteFileRecord _decodeRemoteFileRecord(Object? value) {
  final CollectionJsonMap json = _asMap(value);
  return CollectionRemoteFileRecord(
    localId: _requiredString(json, 'localId'),
    relativePath: _requiredString(json, 'relativePath'),
    remoteFileId: _requiredString(json, 'remoteFileId'),
    revision: _requiredString(json, 'revision'),
    fingerprint: _optionalString(json, 'fingerprint'),
  );
}

void _putIfNotNull(CollectionJsonMap json, String key, Object? value) {
  if (value != null) {
    json[key] = value;
  }
}

String _dateToJson(DateTime value) {
  return value.toUtc().toIso8601String();
}

String? _optionalDateToJson(DateTime? value) {
  if (value == null) {
    return null;
  }
  return _dateToJson(value);
}

CollectionJsonMap _requiredMap(CollectionJsonMap json, String key) {
  return _asMap(_requiredValue(json, key));
}

CollectionJsonMap _asMap(Object? value) {
  if (value is Map<Object?, Object?>) {
    return Map<String, Object?>.from(value);
  }
  throw CollectionCodecException(
    code: 'malformed-field',
    message: 'Expected a JSON object.',
  );
}

List<Object?> _requiredList(CollectionJsonMap json, String key) {
  final Object? value = _requiredValue(json, key);
  if (value is List<Object?>) {
    return value;
  }
  if (value is List<dynamic>) {
    return List<Object?>.from(value);
  }
  throw CollectionCodecException(
    code: 'malformed-field',
    message: 'Expected list field $key.',
  );
}

List<String> _requiredStringList(CollectionJsonMap json, String key) {
  return _requiredList(json, key)
      .map((Object? value) {
        if (value is String) {
          return value;
        }
        throw CollectionCodecException(
          code: 'malformed-field',
          message: 'Expected string item in $key.',
        );
      })
      .toList(growable: false);
}

Object? _requiredValue(CollectionJsonMap json, String key) {
  if (!json.containsKey(key) || json[key] == null) {
    throw CollectionCodecException(
      code: 'missing-required-field',
      message: 'Missing required field $key.',
    );
  }
  return json[key];
}

String _requiredString(CollectionJsonMap json, String key) {
  final Object? value = _requiredValue(json, key);
  if (value is String) {
    return value;
  }
  throw CollectionCodecException(
    code: 'malformed-field',
    message: 'Expected string field $key.',
  );
}

String? _optionalString(CollectionJsonMap json, String key) {
  final Object? value = json[key];
  if (value == null) {
    return null;
  }
  if (value is String) {
    return value;
  }
  throw CollectionCodecException(
    code: 'malformed-field',
    message: 'Expected optional string field $key.',
  );
}

int _requiredInt(CollectionJsonMap json, String key) {
  final Object? value = _requiredValue(json, key);
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  throw CollectionCodecException(
    code: 'malformed-field',
    message: 'Expected integer field $key.',
  );
}

int? _optionalInt(CollectionJsonMap json, String key) {
  final Object? value = json[key];
  if (value == null) {
    return null;
  }
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  throw CollectionCodecException(
    code: 'malformed-field',
    message: 'Expected optional integer field $key.',
  );
}

bool? _optionalBool(CollectionJsonMap json, String key) {
  final Object? value = json[key];
  if (value == null) {
    return null;
  }
  if (value is bool) {
    return value;
  }
  throw CollectionCodecException(
    code: 'malformed-field',
    message: 'Expected optional boolean field $key.',
  );
}

double _requiredDouble(CollectionJsonMap json, String key) {
  final Object? value = _requiredValue(json, key);
  if (value is num) {
    return value.toDouble();
  }
  throw CollectionCodecException(
    code: 'malformed-field',
    message: 'Expected double field $key.',
  );
}

String _titleFromPath(String relativePath) {
  return relativePath.split('/').last;
}

DateTime _requiredDate(CollectionJsonMap json, String key) {
  return _parseDate(_requiredString(json, key), key);
}

DateTime? _optionalDate(CollectionJsonMap json, String key) {
  final String? value = _optionalString(json, key);
  if (value == null) {
    return null;
  }
  return _parseDate(value, key);
}

DateTime _parseDate(String value, String key) {
  try {
    return DateTime.parse(value).toUtc();
  } on FormatException {
    throw CollectionCodecException(
      code: 'malformed-field',
      message: 'Expected ISO-8601 timestamp field $key.',
    );
  }
}
