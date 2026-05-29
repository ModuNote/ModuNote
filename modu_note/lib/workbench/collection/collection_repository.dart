import 'package:modu_note/workbench/collection/collection_models.dart';
import 'package:modu_note/workbench/library/library_models.dart';
import 'package:modu_note/workbench/library/library_state.dart';

/// Error raised when a repository mutation cannot be safely committed.
class CollectionRepositoryException implements Exception {
  /// Creates a repository exception.
  const CollectionRepositoryException({
    required this.code,
    required this.message,
  });

  /// Stable repository error code.
  final String code;

  /// Redacted human-readable message.
  final String message;

  @override
  String toString() {
    return 'CollectionRepositoryException($code, $message)';
  }
}

/// Immutable repository snapshot consumed by the library shell.
class CollectionSnapshot {
  /// Creates one Collection repository snapshot.
  CollectionSnapshot({
    required this.collectionId,
    required this.revision,
    required Map<String, LibraryFolderEntry> foldersById,
    required Map<String, LibraryNoteEntry> notesById,
    required Set<String> trashedFolderIds,
    required Set<String> trashedNoteIds,
    required this.settings,
    required List<CollectionDiagnostic> diagnostics,
  }) : foldersById = Map<String, LibraryFolderEntry>.unmodifiable(foldersById),
       notesById = Map<String, LibraryNoteEntry>.unmodifiable(notesById),
       trashedFolderIds = Set<String>.unmodifiable(trashedFolderIds),
       trashedNoteIds = Set<String>.unmodifiable(trashedNoteIds),
       diagnostics = List<CollectionDiagnostic>.unmodifiable(diagnostics);

  /// Stable Collection identifier.
  final String collectionId;

  /// Monotonic snapshot revision.
  final int revision;

  /// Folder entries keyed by durable library identifier.
  final Map<String, LibraryFolderEntry> foldersById;

  /// Note entries keyed by durable note identifier.
  final Map<String, LibraryNoteEntry> notesById;

  /// Folder identifiers currently in durable trash.
  final Set<String> trashedFolderIds;

  /// Note identifiers currently in durable trash.
  final Set<String> trashedNoteIds;

  /// Collection-scoped library settings.
  final LibrarySettings settings;

  /// Redacted repository diagnostics.
  final List<CollectionDiagnostic> diagnostics;

  /// Converts this snapshot to the library shell state model.
  LibraryState toLibraryState() {
    return LibraryState(
      lifecycleStatus: LibraryLifecycleStatus.ready,
      foldersById: foldersById,
      notesById: notesById,
      currentFolderId: null,
      activeSurface: LibrarySurface.home,
      viewMode: LibraryViewMode.grid,
      sortOrder: LibrarySortOrder.recentlyEdited,
      searchQuery: '',
      searchFilter: LibrarySearchFilter.all,
      searchHistory: const <String>[],
      trashedFolderIds: trashedFolderIds,
      trashedNoteIds: trashedNoteIds,
      settings: settings,
      navigationRequest: null,
      snapshotSaveAcknowledgement: null,
      remotePersistenceResult: null,
      collectionId: collectionId,
      collectionRevision: revision,
      collectionDiagnostics: diagnostics,
      collectionStatusMessage: null,
    );
  }
}

/// Result returned after one repository-backed mutation.
class CollectionMutationResult {
  /// Creates a repository mutation result.
  const CollectionMutationResult({required this.snapshot});

  /// Repository snapshot after the mutation completed.
  final CollectionSnapshot snapshot;
}

/// Scanner result produced from one Collection directory traversal.
class CollectionScanResult {
  /// Creates a Collection scan result.
  CollectionScanResult({
    required Map<String, LibraryFolderEntry> foldersById,
    required Map<String, LibraryNoteEntry> notesById,
    required this.index,
    required List<CollectionDiagnostic> diagnostics,
  }) : foldersById = Map<String, LibraryFolderEntry>.unmodifiable(foldersById),
       notesById = Map<String, LibraryNoteEntry>.unmodifiable(notesById),
       diagnostics = List<CollectionDiagnostic>.unmodifiable(diagnostics);

  /// Scanned visible folders keyed by durable identifier.
  final Map<String, LibraryFolderEntry> foldersById;

  /// Scanned note files keyed by durable note identifier.
  final Map<String, LibraryNoteEntry> notesById;

  /// Rebuildable scan index.
  final CollectionIndex index;

  /// Redacted diagnostics emitted while scanning.
  final List<CollectionDiagnostic> diagnostics;
}

/// Reads Collection directories and `.mnote` files into library metadata.
abstract class CollectionScanner {
  /// Scans a Collection root and returns durable library metadata.
  Future<CollectionScanResult> scan({
    required String collectionId,
    required CollectionManifest manifest,
    required CollectionTrash trash,
  });
}

/// Durable local Collection repository boundary.
abstract class CollectionRepository {
  /// Loads or creates the active Collection snapshot.
  Future<CollectionSnapshot> loadSnapshot();

  /// Persists the provided library state and returns the new snapshot.
  Future<CollectionMutationResult> saveLibraryState(LibraryState state);
}
