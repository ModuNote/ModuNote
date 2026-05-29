import 'dart:convert';
import 'dart:io';

import 'package:modu_note/editor_core/domain/entities/ink_brush_style.dart';
import 'package:modu_note/editor_core/domain/entities/ink_eraser_mode.dart';
import 'package:modu_note/editor_core/domain/entities/ink_note_document.dart';
import 'package:modu_note/editor_core/domain/entities/ink_tool.dart';
import 'package:modu_note/editor_core/infrastructure/persistence/ink_json.dart';
import 'package:modu_note/workbench/collection/collection_codec.dart';
import 'package:modu_note/workbench/collection/collection_file_store.dart';
import 'package:modu_note/workbench/collection/collection_models.dart';
import 'package:modu_note/workbench/collection/collection_path_policy.dart';
import 'package:modu_note/workbench/collection/collection_recovery.dart';
import 'package:modu_note/workbench/collection/collection_repository.dart';
import 'package:modu_note/workbench/collection/collection_save_coalescer.dart';
import 'package:modu_note/workbench/library/library_models.dart';
import 'package:modu_note/workbench/library/library_state.dart';

/// Local filesystem-backed Collection repository.
class LocalCollectionRepository implements CollectionRepository {
  /// Creates a repository rooted at a user-visible Collection directory.
  LocalCollectionRepository({
    required Directory root,
    CollectionCodec codec = const CollectionCodec(),
    CollectionPathPolicy pathPolicy = const CollectionPathPolicy(),
    CollectionAtomicWriter atomicWriter = const LocalCollectionAtomicWriter(),
    DateTime Function()? now,
  }) : _root = root.absolute,
       _codec = codec,
       _pathPolicy = pathPolicy,
       _atomicWriter = atomicWriter,
       _now = now ?? DateTime.now {
    _recovery = CollectionDurableFileRecovery(
      codec: _codec,
      atomicWriter: _atomicWriter,
    );
    _scanner = LocalCollectionScanner(
      root: _root,
      codec: _codec,
      pathPolicy: _pathPolicy,
      now: _now,
    );
    _saveCoalescer = CollectionSaveCoalescer<LibraryState>(
      commit: _commitLibraryState,
    );
  }

  final Directory _root;
  final CollectionCodec _codec;
  final CollectionPathPolicy _pathPolicy;
  final CollectionAtomicWriter _atomicWriter;
  final DateTime Function() _now;
  late final CollectionDurableFileRecovery _recovery;
  late final LocalCollectionScanner _scanner;
  late final CollectionSaveCoalescer<LibraryState> _saveCoalescer;

  @override
  Future<CollectionSnapshot> loadSnapshot() async {
    await _root.create(recursive: true);
    await _metadataDirectory.create(recursive: true);

    final CollectionRootMetadata rootMetadata = await _readRootMetadata();
    final CollectionManifest manifest = await _readManifest();
    final CollectionSettings settings = await _readSettings();
    final CollectionTrash trash = await _readTrash();
    final CollectionScanResult scanResult = await _scanner.scan(
      collectionId: rootMetadata.collectionId,
      manifest: manifest,
      trash: trash,
    );

    await _writeDurableJson(
      _metadataFile('index.json'),
      _codec.encodeIndex(scanResult.index),
      keepBackup: false,
    );

    return CollectionSnapshot(
      collectionId: rootMetadata.collectionId,
      revision: manifest.writeEpoch,
      foldersById: scanResult.foldersById,
      notesById: scanResult.notesById,
      trashedFolderIds: _trashedIds(trash, itemKind: _folderKind),
      trashedNoteIds: _trashedIds(trash, itemKind: _noteKind),
      settings: _librarySettingsFrom(settings),
      diagnostics: scanResult.diagnostics,
    );
  }

  @override
  Future<CollectionMutationResult> saveLibraryState(LibraryState state) async {
    await _saveCoalescer.schedule(state);
    return CollectionMutationResult(snapshot: await loadSnapshot());
  }

  Future<void> _commitLibraryState(LibraryState state) async {
    await _root.create(recursive: true);
    await _metadataDirectory.create(recursive: true);

    final DateTime timestamp = _now();
    final CollectionRootMetadata rootMetadata = await _readRootMetadata();
    final CollectionManifest existingManifest = await _readManifest();
    final CollectionTrash existingTrash = await _readTrash();
    if (state.collectionId == rootMetadata.collectionId &&
        state.collectionRevision < existingManifest.writeEpoch) {
      throw const CollectionRepositoryException(
        code: 'stale-snapshot',
        message: 'Collection snapshot is older than the latest durable epoch.',
      );
    }

    final _PathPlan pathPlan = _PathPlan.build(
      state: state,
      manifest: existingManifest,
      pathPolicy: _pathPolicy,
    );

    for (final String folderPath in pathPlan.folderPathsById.values) {
      await _directoryForRelativePath(folderPath).create(recursive: true);
    }

    for (final LibraryNoteEntry note in state.notesById.values) {
      final String notePath = pathPlan.notePathsById[note.id]!;
      final CollectionNoteFile noteFile = _noteFileFromEntry(note);
      await _writeDurableJson(
        _fileForRelativePath(notePath),
        _codec.encodeNoteFile(noteFile),
        keepBackup: true,
      );
    }

    final Set<String> staleNoteIds = existingManifest.noteRecords
        .where((CollectionManifestNoteRecord record) {
          return !state.notesById.containsKey(record.noteId);
        })
        .map((CollectionManifestNoteRecord record) => record.noteId)
        .toSet();
    final Set<String> staleNotePaths = existingManifest.noteRecords
        .where((CollectionManifestNoteRecord record) {
          return !state.notesById.containsKey(record.noteId);
        })
        .map((CollectionManifestNoteRecord record) => record.relativePath)
        .toSet();
    final Set<String> staleFolderPaths = existingManifest.folderRecords
        .where((CollectionManifestFolderRecord record) {
          return !state.foldersById.containsKey(record.folderId);
        })
        .map((CollectionManifestFolderRecord record) => record.relativePath)
        .toSet();

    await _deleteStaleNoteFiles(
      staleNoteIds: staleNoteIds,
      staleNotePaths: staleNotePaths,
    );
    await _deleteStaleDirectories(staleFolderPaths);

    final CollectionManifest nextManifest = CollectionManifest(
      writeEpoch: existingManifest.writeEpoch + 1,
      folderRecords: pathPlan.folderRecords,
      noteRecords: pathPlan.noteRecords,
    );
    final CollectionTrash nextTrash = _trashFromState(
      state: state,
      existingManifest: existingManifest,
      existingTrash: existingTrash,
      pathPlan: pathPlan,
      now: timestamp,
    );
    final CollectionIndex index = CollectionIndex(
      revision: nextManifest.writeEpoch,
      notePaths: pathPlan.noteRecords
          .map((CollectionManifestNoteRecord record) => record.relativePath)
          .toList(growable: false),
      folderPaths: pathPlan.folderRecords
          .map((CollectionManifestFolderRecord record) => record.relativePath)
          .toList(growable: false),
      updatedAt: timestamp,
    );

    await _writeDurableJson(
      _metadataFile('collection.json'),
      _codec.encodeRootMetadata(
        CollectionRootMetadata(
          collectionId: rootMetadata.collectionId,
          displayName: rootMetadata.displayName,
          formatVersion: rootMetadata.formatVersion,
          createdAt: rootMetadata.createdAt,
          updatedAt: timestamp,
        ),
      ),
      keepBackup: true,
    );
    await _writeDurableJson(
      _metadataFile('manifest.json'),
      _codec.encodeManifest(nextManifest),
      keepBackup: true,
    );
    await _writeDurableJson(
      _metadataFile('settings.json'),
      _codec.encodeSettings(_collectionSettingsFrom(state.settings)),
      keepBackup: true,
    );
    await _writeDurableJson(
      _metadataFile('trash.json'),
      _codec.encodeTrash(nextTrash),
      keepBackup: true,
    );
    await _writeDurableJson(
      _metadataFile('index.json'),
      _codec.encodeIndex(index),
      keepBackup: false,
    );
  }

  Future<CollectionRootMetadata> _readRootMetadata() async {
    return _readDurableOrCreate<CollectionRootMetadata>(
      target: _metadataFile('collection.json'),
      decode: _codec.decodeRootMetadata,
      createDefault: () {
        final DateTime timestamp = _now();
        return CollectionRootMetadata(
          collectionId: _stableId('collection', _root.path),
          displayName: _basename(_root.path),
          createdAt: timestamp,
          updatedAt: timestamp,
        );
      },
      encode: _codec.encodeRootMetadata,
    );
  }

  Future<CollectionManifest> _readManifest() async {
    return _readDurableOrCreate<CollectionManifest>(
      target: _metadataFile('manifest.json'),
      decode: _codec.decodeManifest,
      createDefault: () {
        return CollectionManifest(
          writeEpoch: 0,
          folderRecords: const <CollectionManifestFolderRecord>[],
          noteRecords: const <CollectionManifestNoteRecord>[],
        );
      },
      encode: _codec.encodeManifest,
    );
  }

  Future<CollectionSettings> _readSettings() async {
    return _readDurableOrCreate<CollectionSettings>(
      target: _metadataFile('settings.json'),
      decode: _codec.decodeSettings,
      createDefault: () {
        return _collectionSettingsFrom(const LibrarySettings.initial());
      },
      encode: _codec.encodeSettings,
    );
  }

  Future<CollectionTrash> _readTrash() async {
    return _readDurableOrCreate<CollectionTrash>(
      target: _metadataFile('trash.json'),
      decode: _codec.decodeTrash,
      createDefault: () {
        return CollectionTrash(
          entries: const <CollectionTrashEntry>[],
          tombstones: const <CollectionTombstone>[],
        );
      },
      encode: _codec.encodeTrash,
    );
  }

  Future<T> _readDurableOrCreate<T>({
    required File target,
    required T Function(CollectionJsonMap json) decode,
    required T Function() createDefault,
    required CollectionJsonMap Function(T value) encode,
  }) async {
    if (await target.exists()) {
      final T? recovered = await _recovery.recoverDurableFile<T>(
        target: target,
        decode: decode,
      );
      if (recovered != null) {
        return recovered;
      }
    }

    final T fallback = createDefault();
    await _writeDurableJson(target, encode(fallback), keepBackup: true);
    return fallback;
  }

  Future<void> _writeDurableJson(
    File target,
    CollectionJsonMap json, {
    required bool keepBackup,
  }) async {
    await _atomicWriter.writeText(
      target,
      jsonEncode(json),
      keepBackup: keepBackup,
    );
  }

  CollectionNoteFile _noteFileFromEntry(LibraryNoteEntry note) {
    return CollectionNoteFile(
      metadata: CollectionNoteMetadata(
        noteId: note.id,
        title: note.title,
        createdAt: note.createdAt,
        updatedAt: note.updatedAt,
        lastOpenedAt: note.lastOpenedAt,
        isPinned: note.isPinned,
        template: note.template.metadataValue,
        cover: note.cover.metadataValue,
        previewText: note.previewText,
      ),
      documentPayload: note.restoreSnapshot.document.toJson(),
      restorePayload: _restorePayloadFrom(note.restoreSnapshot),
      assetReferences: const <CollectionAttachmentReference>[],
    );
  }

  CollectionSettings _collectionSettingsFrom(LibrarySettings settings) {
    return CollectionSettings(
      themePreference: settings.themePreference.name,
      defaultTemplate: settings.defaultTemplate.metadataValue,
      defaultBrushColorValue: settings.stylusPreferences.defaultBrushColorValue,
      defaultBrushSize: settings.stylusPreferences.defaultBrushSize,
      defaultEraserMode: settings.stylusPreferences.defaultEraserMode
          .toJsonValue(),
    );
  }

  LibrarySettings _librarySettingsFrom(CollectionSettings settings) {
    return LibrarySettings(
      themePreference: _themePreferenceFrom(settings.themePreference),
      defaultTemplate: libraryNoteTemplateFromMetadata(<String, String>{
        libraryNoteTemplateMetadataKey: settings.defaultTemplate,
      }),
      stylusPreferences: LibraryStylusPreferences(
        defaultBrushColorValue: settings.defaultBrushColorValue,
        defaultBrushSize: settings.defaultBrushSize,
        defaultEraserMode: _eraserModeFrom(settings.defaultEraserMode),
      ),
    );
  }

  CollectionTrash _trashFromState({
    required LibraryState state,
    required CollectionManifest existingManifest,
    required CollectionTrash existingTrash,
    required _PathPlan pathPlan,
    required DateTime now,
  }) {
    final List<CollectionTrashEntry> entries = <CollectionTrashEntry>[];
    for (final String folderId in state.trashedFolderIds) {
      final LibraryFolderEntry? folder = state.foldersById[folderId];
      final String? originalPath = pathPlan.folderPathsById[folderId];
      if (folder == null || originalPath == null) {
        continue;
      }
      entries.add(
        CollectionTrashEntry(
          itemId: folder.id,
          itemKind: _folderKind,
          title: folder.title,
          originalPath: originalPath,
          deletedAt: now,
          attachmentIds: const <String>[],
        ),
      );
    }
    for (final String noteId in state.trashedNoteIds) {
      final LibraryNoteEntry? note = state.notesById[noteId];
      final String? originalPath = pathPlan.notePathsById[noteId];
      if (note == null || originalPath == null) {
        continue;
      }
      entries.add(
        CollectionTrashEntry(
          itemId: note.id,
          itemKind: _noteKind,
          title: note.title,
          originalPath: originalPath,
          deletedAt: now,
          attachmentIds: const <String>[],
        ),
      );
    }

    final Map<String, CollectionTombstone> tombstones =
        <String, CollectionTombstone>{
          for (final CollectionTombstone tombstone in existingTrash.tombstones)
            '${tombstone.itemKind}:${tombstone.itemId}': tombstone,
        };
    for (final CollectionManifestFolderRecord record
        in existingManifest.folderRecords) {
      if (!state.foldersById.containsKey(record.folderId)) {
        tombstones['$_folderKind:${record.folderId}'] = CollectionTombstone(
          itemId: record.folderId,
          itemKind: _folderKind,
          originalPath: record.relativePath,
          deletedAt: now,
        );
      }
    }
    for (final CollectionManifestNoteRecord record
        in existingManifest.noteRecords) {
      if (!state.notesById.containsKey(record.noteId)) {
        tombstones['$_noteKind:${record.noteId}'] = CollectionTombstone(
          itemId: record.noteId,
          itemKind: _noteKind,
          originalPath: record.relativePath,
          deletedAt: now,
        );
      }
    }

    return CollectionTrash(
      entries: entries,
      tombstones: tombstones.values.toList(growable: false),
    );
  }

  Set<String> _trashedIds(CollectionTrash trash, {required String itemKind}) {
    return trash.entries
        .where((CollectionTrashEntry entry) => entry.itemKind == itemKind)
        .map((CollectionTrashEntry entry) => entry.itemId)
        .toSet();
  }

  Future<void> _deleteStaleNoteFiles({
    required Set<String> staleNoteIds,
    required Set<String> staleNotePaths,
  }) async {
    if (staleNoteIds.isEmpty || staleNotePaths.isEmpty) {
      return;
    }
    if (!await _root.exists()) {
      return;
    }
    await for (final FileSystemEntity entity in _root.list(
      recursive: true,
      followLinks: false,
    )) {
      if (entity is! File || !_isNotePath(entity.path)) {
        continue;
      }
      if (_isMetadataPath(entity.path)) {
        continue;
      }
      final String relativePath = _relativePath(entity.path);
      if (!staleNotePaths.contains(relativePath)) {
        continue;
      }
      try {
        final CollectionNoteMetadata metadata = _codec.decodeNoteMetadataOnly(
          _decodeJsonMap(await entity.readAsString()),
        );
        if (staleNoteIds.contains(metadata.noteId)) {
          await entity.delete();
        }
      } on Object {
        continue;
      }
    }
  }

  Future<void> _deleteStaleDirectories(Set<String> staleFolderPaths) async {
    if (staleFolderPaths.isEmpty) {
      return;
    }
    if (!await _root.exists()) {
      return;
    }
    final List<Directory> directories = <Directory>[];
    await for (final FileSystemEntity entity in _root.list(
      recursive: true,
      followLinks: false,
    )) {
      if (entity is Directory && !_isMetadataPath(entity.path)) {
        directories.add(entity);
      }
    }
    directories.sort((Directory left, Directory right) {
      return _relativePath(
        right.path,
      ).length.compareTo(_relativePath(left.path).length);
    });
    for (final Directory directory in directories) {
      final String relativePath = _relativePath(directory.path);
      if (!staleFolderPaths.contains(relativePath)) {
        continue;
      }
      if (await _isDirectoryEmpty(directory)) {
        await directory.delete();
      }
    }
  }

  Future<bool> _isDirectoryEmpty(Directory directory) async {
    await for (final FileSystemEntity _ in directory.list(followLinks: false)) {
      return false;
    }
    return true;
  }

  Directory get _metadataDirectory {
    return Directory(
      _joinSystemPath(<String>[
        _root.path,
        CollectionPathPolicy.metadataDirectoryName,
      ]),
    );
  }

  File _metadataFile(String basename) {
    return File(
      _joinSystemPath(<String>[
        _root.path,
        CollectionPathPolicy.metadataDirectoryName,
        basename,
      ]),
    );
  }

  File _fileForRelativePath(String relativePath) {
    return File(
      _joinSystemPath(<String>[_root.path, ...relativePath.split('/')]),
    );
  }

  Directory _directoryForRelativePath(String relativePath) {
    return Directory(
      _joinSystemPath(<String>[_root.path, ...relativePath.split('/')]),
    );
  }

  bool _isMetadataPath(String absolutePath) {
    final String metadataPrefix =
        '${_metadataDirectory.path}${Platform.pathSeparator}';
    return absolutePath == _metadataDirectory.path ||
        absolutePath.startsWith(metadataPrefix);
  }

  bool _isNotePath(String absolutePath) {
    return absolutePath.toLowerCase().endsWith('.mnote');
  }

  String _relativePath(String absolutePath) {
    final String rootPrefix = '${_root.path}${Platform.pathSeparator}';
    return absolutePath
        .substring(rootPrefix.length)
        .replaceAll(Platform.pathSeparator, '/');
  }
}

/// Local scanner that walks user-visible Collection folders.
class LocalCollectionScanner implements CollectionScanner {
  /// Creates a scanner for one local Collection root.
  const LocalCollectionScanner({
    required Directory root,
    required CollectionCodec codec,
    required CollectionPathPolicy pathPolicy,
    required DateTime Function() now,
  }) : _root = root,
       _codec = codec,
       _pathPolicy = pathPolicy,
       _now = now;

  final Directory _root;
  final CollectionCodec _codec;
  final CollectionPathPolicy _pathPolicy;
  final DateTime Function() _now;

  @override
  Future<CollectionScanResult> scan({
    required String collectionId,
    required CollectionManifest manifest,
    required CollectionTrash trash,
  }) async {
    final DateTime timestamp = _now();
    final Map<String, CollectionManifestFolderRecord> manifestFoldersByPath =
        <String, CollectionManifestFolderRecord>{
          for (final CollectionManifestFolderRecord record
              in manifest.folderRecords)
            record.relativePath: record,
        };
    final Set<String> folderPaths = <String>{};
    final Map<String, LibraryNoteEntry> notesById =
        <String, LibraryNoteEntry>{};
    final List<String> notePaths = <String>[];
    final Map<String, String> notePathsById = <String, String>{};
    final List<CollectionDiagnostic> diagnostics = <CollectionDiagnostic>[];

    if (!await _root.exists()) {
      return CollectionScanResult(
        foldersById: const <String, LibraryFolderEntry>{},
        notesById: const <String, LibraryNoteEntry>{},
        index: CollectionIndex(
          revision: manifest.writeEpoch,
          notePaths: const <String>[],
          folderPaths: const <String>[],
          updatedAt: timestamp,
        ),
        diagnostics: const <CollectionDiagnostic>[],
      );
    }

    await for (final FileSystemEntity entity in _root.list(
      recursive: true,
      followLinks: false,
    )) {
      final String relativePath = _relativePath(entity.path);
      if (_shouldSkip(relativePath)) {
        continue;
      }
      try {
        _pathPolicy.validateRelativePath(relativePath);
      } on CollectionPathException {
        diagnostics.add(
          _diagnostic(
            collectionId: collectionId,
            code: 'path-rejected',
            relativePath: _safeRelativePath(relativePath),
          ),
        );
        continue;
      }

      if (entity is Link) {
        diagnostics.add(
          _diagnostic(
            collectionId: collectionId,
            code: 'symlink-skipped',
            relativePath: _safeRelativePath(relativePath),
          ),
        );
        continue;
      }
      if (entity is Directory) {
        folderPaths.add(relativePath);
        continue;
      }
      if (entity is File && relativePath.toLowerCase().endsWith('.mnote')) {
        _addAncestorFolders(relativePath, folderPaths);
        final LibraryNoteEntry? note = await _readNoteEntry(
          file: entity,
          relativePath: relativePath,
          collectionId: collectionId,
          diagnostics: diagnostics,
        );
        if (note == null) {
          continue;
        }
        if (notesById.containsKey(note.id)) {
          diagnostics.add(
            _diagnostic(
              collectionId: collectionId,
              code: 'duplicate-note-id',
              relativePath: _safeRelativePath(relativePath),
              noteId: note.id,
            ),
          );
          continue;
        }
        notesById[note.id] = note;
        notePaths.add(relativePath);
        notePathsById[note.id] = relativePath;
      }
    }

    final Map<String, String> folderIdsByPath = <String, String>{
      for (final String path in folderPaths)
        path:
            manifestFoldersByPath[path]?.folderId ?? _stableId('folder', path),
    };
    final Map<String, LibraryFolderEntry> foldersById = _foldersFromPaths(
      folderPaths: folderPaths,
      manifestFoldersByPath: manifestFoldersByPath,
      folderIdsByPath: folderIdsByPath,
      timestamp: timestamp,
    );
    final Map<String, LibraryNoteEntry> notesWithFolders =
        <String, LibraryNoteEntry>{
          for (final MapEntry<String, LibraryNoteEntry> entry
              in notesById.entries)
            entry.key: entry.value.copyWith(
              folderId: folderIdsByPath[_parentPath(notePathsById[entry.key]!)],
              clearFolderId: _parentPath(notePathsById[entry.key]!).isEmpty,
            ),
        };

    return CollectionScanResult(
      foldersById: foldersById,
      notesById: notesWithFolders,
      index: CollectionIndex(
        revision: manifest.writeEpoch,
        notePaths: notePaths..sort(),
        folderPaths: folderPaths.toList(growable: false)..sort(),
        updatedAt: timestamp,
      ),
      diagnostics: diagnostics,
    );
  }

  Map<String, LibraryFolderEntry> _foldersFromPaths({
    required Set<String> folderPaths,
    required Map<String, CollectionManifestFolderRecord> manifestFoldersByPath,
    required Map<String, String> folderIdsByPath,
    required DateTime timestamp,
  }) {
    final List<String> orderedPaths = folderPaths.toList(growable: false)
      ..sort((String left, String right) {
        final int depthComparison = _pathDepth(
          left,
        ).compareTo(_pathDepth(right));
        if (depthComparison != 0) {
          return depthComparison;
        }
        return left.toLowerCase().compareTo(right.toLowerCase());
      });
    final Map<String, String> idsByPath = <String, String>{};
    final Map<String, LibraryFolderEntry> foldersById =
        <String, LibraryFolderEntry>{};

    for (final String path in orderedPaths) {
      final CollectionManifestFolderRecord? record =
          manifestFoldersByPath[path];
      final String folderId = folderIdsByPath[path]!;
      final String parentPath = _parentPath(path);
      idsByPath[path] = folderId;
      foldersById[folderId] = LibraryFolderEntry(
        id: folderId,
        parentFolderId: parentPath.isEmpty ? null : idsByPath[parentPath],
        title: record?.title ?? _basename(path),
        accentColorValue:
            record?.accentColorValue ?? _accentColorForTitle(_basename(path)),
        createdAt: record?.createdAt ?? timestamp,
        updatedAt: record?.updatedAt ?? timestamp,
        isFavorite: record?.isFavorite ?? false,
      );
    }
    return foldersById;
  }

  Future<LibraryNoteEntry?> _readNoteEntry({
    required File file,
    required String relativePath,
    required String collectionId,
    required List<CollectionDiagnostic> diagnostics,
  }) async {
    try {
      final CollectionNoteFile noteFile = _codec.decodeNoteFile(
        _decodeJsonMap(await file.readAsString()),
      );
      final LibraryNoteRestoreSnapshot restoreSnapshot = _restoreSnapshotFrom(
        noteFile,
      );
      _recordMissingAttachments(
        noteFile: noteFile,
        collectionId: collectionId,
        diagnostics: diagnostics,
      );
      return LibraryNoteEntry(
        id: noteFile.metadata.noteId,
        title: noteFile.metadata.title,
        previewText: noteFile.metadata.previewText,
        createdAt: noteFile.metadata.createdAt,
        updatedAt: noteFile.metadata.updatedAt,
        lastOpenedAt: noteFile.metadata.lastOpenedAt,
        isPinned: noteFile.metadata.isPinned,
        template: libraryNoteTemplateFromMetadata(<String, String>{
          libraryNoteTemplateMetadataKey: noteFile.metadata.template,
        }),
        cover: libraryNoteCoverFromMetadata(<String, String>{
          libraryNoteCoverMetadataKey: noteFile.metadata.cover,
        }),
        restoreSnapshot: restoreSnapshot,
      );
    } on Object {
      diagnostics.add(
        _diagnostic(
          collectionId: collectionId,
          code: 'malformed-note-skipped',
          relativePath: _safeRelativePath(relativePath),
        ),
      );
      return null;
    }
  }

  void _recordMissingAttachments({
    required CollectionNoteFile noteFile,
    required String collectionId,
    required List<CollectionDiagnostic> diagnostics,
  }) {
    for (final CollectionAttachmentReference reference
        in noteFile.assetReferences) {
      final File assetFile = File(
        _joinSystemPath(<String>[
          _root.path,
          ...reference.relativePath.split('/'),
        ]),
      );
      if (!assetFile.existsSync()) {
        diagnostics.add(
          _diagnostic(
            collectionId: collectionId,
            code: 'missing-attachment',
            relativePath: _safeRelativePath(reference.relativePath),
            noteId: noteFile.metadata.noteId,
          ),
        );
      }
    }
  }

  bool _shouldSkip(String relativePath) {
    return relativePath == CollectionPathPolicy.metadataDirectoryName ||
        relativePath.startsWith(
          '${CollectionPathPolicy.metadataDirectoryName}/',
        ) ||
        relativePath == _attachmentsDirectoryName ||
        relativePath.startsWith('$_attachmentsDirectoryName/');
  }

  String _relativePath(String absolutePath) {
    final String rootPrefix = '${_root.path}${Platform.pathSeparator}';
    return absolutePath
        .substring(rootPrefix.length)
        .replaceAll(Platform.pathSeparator, '/');
  }
}

class _PathPlan {
  _PathPlan({
    required this.folderPathsById,
    required this.notePathsById,
    required this.folderRecords,
    required this.noteRecords,
  });

  final Map<String, String> folderPathsById;
  final Map<String, String> notePathsById;
  final List<CollectionManifestFolderRecord> folderRecords;
  final List<CollectionManifestNoteRecord> noteRecords;

  static _PathPlan build({
    required LibraryState state,
    required CollectionManifest manifest,
    required CollectionPathPolicy pathPolicy,
  }) {
    final Map<String, CollectionManifestFolderRecord> folderRecordsById =
        <String, CollectionManifestFolderRecord>{
          for (final CollectionManifestFolderRecord record
              in manifest.folderRecords)
            record.folderId: record,
        };
    final Map<String, CollectionManifestNoteRecord> noteRecordsById =
        <String, CollectionManifestNoteRecord>{
          for (final CollectionManifestNoteRecord record
              in manifest.noteRecords)
            record.noteId: record,
        };
    final Map<String, String> folderPathsById = <String, String>{};
    final Map<String, Set<String>> childNamesByParent = <String, Set<String>>{};

    void ensureFolderPath(LibraryFolderEntry folder) {
      if (folderPathsById.containsKey(folder.id)) {
        return;
      }
      final String parentPath;
      if (folder.parentFolderId == null) {
        parentPath = '';
      } else {
        final LibraryFolderEntry? parent =
            state.foldersById[folder.parentFolderId];
        if (parent == null) {
          parentPath = '';
        } else {
          ensureFolderPath(parent);
          parentPath = folderPathsById[parent.id]!;
        }
      }
      final Set<String> siblingNames = childNamesByParent.putIfAbsent(
        parentPath,
        () => <String>{},
      );
      final String? existingPath = folderRecordsById[folder.id]?.relativePath;
      if (existingPath != null &&
          _parentPath(existingPath) == parentPath &&
          !siblingNames.contains(_basename(existingPath))) {
        siblingNames.add(_basename(existingPath));
        folderPathsById[folder.id] = existingPath;
        return;
      }

      final String folderName = pathPolicy.allocateSafeFilename(
        title: folder.title,
        existingNames: siblingNames,
      );
      siblingNames.add(folderName);
      folderPathsById[folder.id] = _joinCollectionPath(parentPath, folderName);
    }

    for (final LibraryFolderEntry folder in state.foldersById.values) {
      ensureFolderPath(folder);
    }

    final Map<String, String> notePathsById = <String, String>{};
    for (final LibraryNoteEntry note in state.notesById.values) {
      final String parentPath = note.folderId == null
          ? ''
          : folderPathsById[note.folderId] ?? '';
      final Set<String> siblingNames = childNamesByParent.putIfAbsent(
        parentPath,
        () => <String>{},
      );
      final String? existingPath = noteRecordsById[note.id]?.relativePath;
      if (existingPath != null &&
          _parentPath(existingPath) == parentPath &&
          !siblingNames.contains(_basename(existingPath))) {
        siblingNames.add(_basename(existingPath));
        notePathsById[note.id] = existingPath;
        continue;
      }

      final String fileName = pathPolicy.allocateSafeFilename(
        title: note.title,
        existingNames: siblingNames,
        extension: '.mnote',
      );
      siblingNames.add(fileName);
      notePathsById[note.id] = _joinCollectionPath(parentPath, fileName);
    }

    final List<CollectionManifestFolderRecord> folderRecords = state
        .foldersById
        .values
        .map((LibraryFolderEntry folder) {
          return CollectionManifestFolderRecord(
            folderId: folder.id,
            relativePath: folderPathsById[folder.id]!,
            title: folder.title,
            accentColorValue: folder.accentColorValue,
            createdAt: folder.createdAt,
            updatedAt: folder.updatedAt,
            isFavorite: folder.isFavorite,
          );
        })
        .toList(growable: false);
    final List<CollectionManifestNoteRecord> noteRecords = state
        .notesById
        .values
        .map((LibraryNoteEntry note) {
          return CollectionManifestNoteRecord(
            noteId: note.id,
            relativePath: notePathsById[note.id]!,
            updatedAt: note.updatedAt,
          );
        })
        .toList(growable: false);

    return _PathPlan(
      folderPathsById: folderPathsById,
      notePathsById: notePathsById,
      folderRecords: folderRecords,
      noteRecords: noteRecords,
    );
  }
}

const String _folderKind = 'folder';
const String _noteKind = 'note';
const String _attachmentsDirectoryName = '_attachments';

CollectionJsonMap _restorePayloadFrom(LibraryNoteRestoreSnapshot snapshot) {
  return <String, Object?>{
    'selectedTool': snapshot.selectedTool.toJsonValue(),
    'selectedBrushStyle': snapshot.selectedBrushStyle.toJson(),
    'selectedEraserMode': snapshot.selectedEraserMode.toJsonValue(),
  };
}

LibraryNoteRestoreSnapshot _restoreSnapshotFrom(CollectionNoteFile noteFile) {
  final CollectionJsonMap restorePayload = noteFile.restorePayload;
  return LibraryNoteRestoreSnapshot(
    document: InkNoteDocument.fromJson(
      Map<String, Object?>.from(noteFile.documentPayload),
    ),
    selectedTool: inkToolFromJson(restorePayload['selectedTool']),
    selectedBrushStyle: InkBrushStyle.fromJson(
      jsonMap(restorePayload['selectedBrushStyle']),
    ),
    selectedEraserMode: inkEraserModeFromJson(
      restorePayload['selectedEraserMode'],
    ),
  );
}

CollectionJsonMap _decodeJsonMap(String contents) {
  return Map<String, Object?>.from(
    jsonDecode(contents) as Map<Object?, Object?>,
  );
}

LibraryThemePreference _themePreferenceFrom(String value) {
  for (final LibraryThemePreference preference
      in LibraryThemePreference.values) {
    if (preference.name == value) {
      return preference;
    }
  }
  return LibraryThemePreference.system;
}

InkEraserMode _eraserModeFrom(String value) {
  for (final InkEraserMode mode in InkEraserMode.values) {
    if (mode.name == value) {
      return mode;
    }
  }
  return InkEraserMode.segment;
}

CollectionDiagnostic _diagnostic({
  required String collectionId,
  required String code,
  String? relativePath,
  String? noteId,
}) {
  return CollectionDiagnostic(
    id: _stableId('diagnostic', '$code:${relativePath ?? ''}:${noteId ?? ''}'),
    collectionId: collectionId,
    operation: 'scan',
    component: 'local_collection_repository',
    severity: CollectionDiagnosticSeverity.warning,
    code: code,
    timestamp: DateTime.now().toUtc(),
    relativePath: relativePath,
    noteId: noteId,
  );
}

String _safeRelativePath(String value) {
  if (value.startsWith('/')) {
    return '<absolute-path>';
  }
  return value;
}

void _addAncestorFolders(String relativePath, Set<String> folderPaths) {
  String parentPath = _parentPath(relativePath);
  while (parentPath.isNotEmpty) {
    folderPaths.add(parentPath);
    parentPath = _parentPath(parentPath);
  }
}

String _parentPath(String path) {
  final int index = path.lastIndexOf('/');
  if (index <= 0) {
    return '';
  }
  return path.substring(0, index);
}

int _pathDepth(String path) {
  return path.split('/').length;
}

String _joinCollectionPath(String parentPath, String basename) {
  if (parentPath.isEmpty) {
    return basename;
  }
  return '$parentPath/$basename';
}

String _basename(String path) {
  final String normalized = path.replaceAll('\\', '/');
  final List<String> segments = normalized.split('/');
  return segments.lastWhere((String segment) => segment.isNotEmpty);
}

String _joinSystemPath(List<String> segments) {
  return segments.join(Platform.pathSeparator);
}

String _stableId(String prefix, String source) {
  const int fnvOffset = 0x811c9dc5;
  const int fnvPrime = 0x01000193;
  int hash = fnvOffset;
  for (final int codeUnit in source.codeUnits) {
    hash ^= codeUnit;
    hash = (hash * fnvPrime) & 0xffffffff;
  }
  return '$prefix-${hash.toRadixString(16).padLeft(8, '0')}';
}

int _accentColorForTitle(String title) {
  const List<int> accents = <int>[
    0xFF2F6B5F,
    0xFF4767C9,
    0xFFB8694A,
    0xFF7C5CC6,
    0xFF4C8F7A,
  ];
  final int index = title.runes.fold<int>(
    0,
    (int current, int rune) => current + rune,
  );
  return accents[index % accents.length];
}
