/// JSON-shaped map used by Collection storage contracts.
typedef CollectionJsonMap = Map<String, Object?>;

/// Platform-specific category for a stored Collection location reference.
enum CollectionLocationKind {
  /// A regular local filesystem path, primarily for desktop platforms.
  localFileSystem,

  /// A persisted document-tree grant, primarily for Android shared storage.
  documentTree,

  /// An app-managed document root, primarily for mobile sandboxed platforms.
  appManaged,
}

/// Severity exposed by redacted Collection diagnostics.
enum CollectionDiagnosticSeverity {
  /// Informational diagnostic.
  info,

  /// Recoverable warning diagnostic.
  warning,

  /// Error diagnostic that should be user visible.
  error,
}

/// Opaque reference to a Collection root location.
class CollectionLocationRef {
  /// Creates an opaque Collection location reference.
  const CollectionLocationRef({required this.kind, required this.value});

  /// Platform-specific location category.
  final CollectionLocationKind kind;

  /// Opaque value interpreted only by the matching location implementation.
  final String value;

  @override
  bool operator ==(Object other) {
    return other is CollectionLocationRef &&
        other.kind == kind &&
        other.value == value;
  }

  @override
  int get hashCode {
    return Object.hash(kind, value);
  }
}

/// Collection-level metadata stored in `.modu_note/collection.json`.
class CollectionRootMetadata {
  /// Creates Collection root metadata.
  const CollectionRootMetadata({
    required this.collectionId,
    required this.displayName,
    required this.createdAt,
    required this.updatedAt,
    this.formatVersion = 1,
  });

  /// Stable Collection identifier.
  final String collectionId;

  /// User-visible Collection name.
  final String displayName;

  /// Storage format version for the Collection root.
  final int formatVersion;

  /// Creation timestamp.
  final DateTime createdAt;

  /// Latest metadata update timestamp.
  final DateTime updatedAt;

  @override
  bool operator ==(Object other) {
    return other is CollectionRootMetadata &&
        other.collectionId == collectionId &&
        other.displayName == displayName &&
        other.formatVersion == formatVersion &&
        other.createdAt == createdAt &&
        other.updatedAt == updatedAt;
  }

  @override
  int get hashCode {
    return Object.hash(
      collectionId,
      displayName,
      formatVersion,
      createdAt,
      updatedAt,
    );
  }
}

/// Durable folder hint stored in `.modu_note/manifest.json`.
class CollectionManifestFolderRecord {
  /// Creates a manifest folder record.
  const CollectionManifestFolderRecord({
    required this.folderId,
    required this.relativePath,
    required this.title,
    required this.accentColorValue,
    required this.createdAt,
    required this.updatedAt,
    required this.isFavorite,
  });

  /// App-managed folder identifier.
  final String folderId;

  /// Collection-relative folder path.
  final String relativePath;

  /// User-visible folder title.
  final String title;

  /// Presentation accent persisted for stable library rendering.
  final int accentColorValue;

  /// Folder creation timestamp.
  final DateTime createdAt;

  /// Latest manifest update timestamp for the folder hint.
  final DateTime updatedAt;

  /// Whether the folder is included in Favorites.
  final bool isFavorite;
}

/// Durable note hint stored in `.modu_note/manifest.json`.
class CollectionManifestNoteRecord {
  /// Creates a manifest note record.
  const CollectionManifestNoteRecord({
    required this.noteId,
    required this.relativePath,
    required this.updatedAt,
  });

  /// Stable note identifier.
  final String noteId;

  /// Collection-relative note file path.
  final String relativePath;

  /// Latest manifest update timestamp for the note hint.
  final DateTime updatedAt;
}

/// Durable manifest state that is not treated as rebuildable cache.
class CollectionManifest {
  /// Creates Collection manifest state.
  CollectionManifest({
    required this.writeEpoch,
    required List<CollectionManifestFolderRecord> folderRecords,
    required List<CollectionManifestNoteRecord> noteRecords,
  }) : folderRecords = List<CollectionManifestFolderRecord>.unmodifiable(
         folderRecords,
       ),
       noteRecords = List<CollectionManifestNoteRecord>.unmodifiable(
         noteRecords,
       );

  /// Monotonic write epoch used to reject stale work.
  final int writeEpoch;

  /// App-owned folder identity hints.
  final List<CollectionManifestFolderRecord> folderRecords;

  /// App-owned note identity and path hints.
  final List<CollectionManifestNoteRecord> noteRecords;
}

/// Metadata section stored in one `.mnote` file.
class CollectionNoteMetadata {
  /// Creates note metadata for a `.mnote` file.
  const CollectionNoteMetadata({
    required this.noteId,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
    required this.template,
    required this.cover,
    required this.previewText,
    this.isPinned = false,
    this.lastOpenedAt,
    this.fingerprint,
  });

  /// Stable note identifier.
  final String noteId;

  /// User-visible note title.
  final String title;

  /// Creation timestamp.
  final DateTime createdAt;

  /// Latest persisted document update timestamp.
  final DateTime updatedAt;

  /// Latest open timestamp used for recents.
  final DateTime? lastOpenedAt;

  /// Whether the note is included in Favorites or Quick Access pins.
  final bool isPinned;

  /// Persisted first-page template identifier.
  final String template;

  /// Persisted cover identifier.
  final String cover;

  /// Metadata-first preview text for library surfaces.
  final String previewText;

  /// Optional content fingerprint for sync and cache validation.
  final String? fingerprint;
}

/// Attachment reference stored inside a `.mnote` file.
class CollectionAttachmentReference {
  /// Creates a Collection attachment reference.
  const CollectionAttachmentReference({
    required this.assetId,
    required this.relativePath,
    required this.mimeType,
    this.byteSize,
  });

  /// Stable asset identifier independent of path and filename.
  final String assetId;

  /// Collection-relative attachment path.
  final String relativePath;

  /// MIME type for the attachment payload.
  final String mimeType;

  /// Optional byte size captured during import or scan.
  final int? byteSize;
}

/// Complete `.mnote` payload split into metadata, assets, and document JSON.
class CollectionNoteFile {
  /// Creates a complete `.mnote` file payload.
  CollectionNoteFile({
    required this.metadata,
    required CollectionJsonMap documentPayload,
    required CollectionJsonMap restorePayload,
    required List<CollectionAttachmentReference> assetReferences,
  }) : documentPayload = Map<String, Object?>.unmodifiable(documentPayload),
       restorePayload = Map<String, Object?>.unmodifiable(restorePayload),
       assetReferences = List<CollectionAttachmentReference>.unmodifiable(
         assetReferences,
       );

  /// Metadata decoded without hydrating the full editor document model.
  final CollectionNoteMetadata metadata;

  /// Raw editor document JSON payload.
  final CollectionJsonMap documentPayload;

  /// Raw workspace restore JSON payload.
  final CollectionJsonMap restorePayload;

  /// Attachment references used by the note.
  final List<CollectionAttachmentReference> assetReferences;
}

/// Collection-scoped settings stored in `.modu_note/settings.json`.
class CollectionSettings {
  /// Creates Collection settings.
  const CollectionSettings({
    required this.themePreference,
    required this.defaultTemplate,
    required this.defaultBrushColorValue,
    required this.defaultBrushSize,
    required this.defaultEraserMode,
  });

  /// Theme preference identifier.
  final String themePreference;

  /// Default template identifier for new notes.
  final String defaultTemplate;

  /// Default brush color encoded as an ARGB integer.
  final int defaultBrushColorValue;

  /// Default brush size.
  final double defaultBrushSize;

  /// Default eraser mode identifier.
  final String defaultEraserMode;
}

/// Rebuildable scan index stored in `.modu_note/index.json`.
class CollectionIndex {
  /// Creates a rebuildable Collection index.
  CollectionIndex({
    required this.revision,
    required List<String> notePaths,
    required List<String> folderPaths,
    required this.updatedAt,
  }) : notePaths = List<String>.unmodifiable(notePaths),
       folderPaths = List<String>.unmodifiable(folderPaths);

  /// Index revision.
  final int revision;

  /// Collection-relative `.mnote` paths.
  final List<String> notePaths;

  /// Collection-relative visible folder paths.
  final List<String> folderPaths;

  /// Latest index rebuild timestamp.
  final DateTime updatedAt;
}

/// Recoverable trash entry stored in `.modu_note/trash.json`.
class CollectionTrashEntry {
  /// Creates one recoverable trash entry.
  CollectionTrashEntry({
    required this.itemId,
    required this.itemKind,
    required this.title,
    required this.originalPath,
    required this.deletedAt,
    required List<String> attachmentIds,
  }) : attachmentIds = List<String>.unmodifiable(attachmentIds);

  /// Stable item identifier.
  final String itemId;

  /// Item kind, such as `note` or `folder`.
  final String itemKind;

  /// User-visible item title.
  final String title;

  /// Original Collection-relative path.
  final String originalPath;

  /// Deletion timestamp.
  final DateTime deletedAt;

  /// Attachment IDs retained for recovery or cleanup policy.
  final List<String> attachmentIds;
}

/// Durable tombstone used for delete propagation and resurrection prevention.
class CollectionTombstone {
  /// Creates one durable tombstone.
  const CollectionTombstone({
    required this.itemId,
    required this.itemKind,
    required this.originalPath,
    required this.deletedAt,
  });

  /// Stable item identifier.
  final String itemId;

  /// Item kind, such as `note` or `folder`.
  final String itemKind;

  /// Original Collection-relative path.
  final String originalPath;

  /// Deletion timestamp.
  final DateTime deletedAt;
}

/// Trash metadata stored in `.modu_note/trash.json`.
class CollectionTrash {
  /// Creates trash metadata.
  CollectionTrash({
    required List<CollectionTrashEntry> entries,
    required List<CollectionTombstone> tombstones,
  }) : entries = List<CollectionTrashEntry>.unmodifiable(entries),
       tombstones = List<CollectionTombstone>.unmodifiable(tombstones);

  /// Recoverable trash entries.
  final List<CollectionTrashEntry> entries;

  /// Durable tombstones retained for sync and conflict prevention.
  final List<CollectionTombstone> tombstones;
}

/// Remote mapping record stored in provider sync state.
class CollectionRemoteFileRecord {
  /// Creates one provider remote file mapping.
  const CollectionRemoteFileRecord({
    required this.localId,
    required this.relativePath,
    required this.remoteFileId,
    required this.revision,
    this.fingerprint,
  });

  /// Local note, folder, or metadata identifier.
  final String localId;

  /// Collection-relative path mapped to the remote file.
  final String relativePath;

  /// Provider-specific remote file identifier.
  final String remoteFileId;

  /// Provider-specific revision marker.
  final String revision;

  /// Optional content fingerprint.
  final String? fingerprint;
}

/// Provider-specific state stored under `.modu_note/sync/providers/`.
class CollectionProviderSyncState {
  /// Creates provider sync state.
  CollectionProviderSyncState({
    required this.providerId,
    required List<CollectionRemoteFileRecord> remoteFiles,
    required List<String> pendingOperationIds,
    this.remoteRootId,
    this.changeCursor,
    this.lastSyncedAt,
    this.lastRunSummary,
  }) : remoteFiles = List<CollectionRemoteFileRecord>.unmodifiable(remoteFiles),
       pendingOperationIds = List<String>.unmodifiable(pendingOperationIds);

  /// Stable provider identifier.
  final String providerId;

  /// Optional provider root folder identifier.
  final String? remoteRootId;

  /// Optional incremental change cursor.
  final String? changeCursor;

  /// Latest successful sync timestamp.
  final DateTime? lastSyncedAt;

  /// Remote file mappings known by the provider.
  final List<CollectionRemoteFileRecord> remoteFiles;

  /// Pending idempotent operation identifiers.
  final List<String> pendingOperationIds;

  /// Redacted last-run summary.
  final String? lastRunSummary;
}

/// Redacted diagnostic emitted by Collection storage and sync components.
class CollectionDiagnostic {
  /// Creates one Collection diagnostic.
  const CollectionDiagnostic({
    required this.id,
    required this.collectionId,
    required this.operation,
    required this.component,
    required this.severity,
    required this.code,
    required this.timestamp,
    this.relativePath,
    this.noteId,
    this.schemaVersion,
    this.recoveryAction,
  });

  /// Diagnostic identifier.
  final String id;

  /// Collection identifier.
  final String collectionId;

  /// Operation that emitted the diagnostic.
  final String operation;

  /// Component that emitted the diagnostic.
  final String component;

  /// Diagnostic severity.
  final CollectionDiagnosticSeverity severity;

  /// Stable diagnostic code.
  final String code;

  /// Optional Collection-relative path.
  final String? relativePath;

  /// Optional note identifier when safely decoded.
  final String? noteId;

  /// Optional schema version related to the diagnostic.
  final int? schemaVersion;

  /// Optional recovery action description.
  final String? recoveryAction;

  /// Diagnostic timestamp.
  final DateTime timestamp;
}
