import 'package:modu_note/workbench/collection/collection_models.dart';
import 'package:modu_note/workbench/library/library_models.dart';

/// Immutable state consumed by the library-first shell.
class LibraryState {
  /// Creates immutable library shell state.
  const LibraryState({
    required this.lifecycleStatus,
    required this.foldersById,
    required this.notesById,
    required this.currentFolderId,
    required this.activeSurface,
    required this.viewMode,
    required this.sortOrder,
    required this.searchQuery,
    required this.searchFilter,
    required this.searchHistory,
    required this.trashedFolderIds,
    required this.trashedNoteIds,
    required this.settings,
    required this.navigationRequest,
    required this.snapshotSaveAcknowledgement,
    required this.remotePersistenceResult,
    this.collectionId,
    this.collectionRevision = 0,
    this.collectionDiagnostics = const <CollectionDiagnostic>[],
    this.collectionStatusMessage,
  });

  /// Creates the initial empty library state.
  const LibraryState.initial()
    : lifecycleStatus = LibraryLifecycleStatus.initial,
      foldersById = const <String, LibraryFolderEntry>{},
      notesById = const <String, LibraryNoteEntry>{},
      currentFolderId = null,
      activeSurface = LibrarySurface.home,
      viewMode = LibraryViewMode.grid,
      sortOrder = LibrarySortOrder.recentlyEdited,
      searchQuery = '',
      searchFilter = LibrarySearchFilter.all,
      searchHistory = const <String>[],
      trashedFolderIds = const <String>{},
      trashedNoteIds = const <String>{},
      settings = const LibrarySettings.initial(),
      navigationRequest = null,
      snapshotSaveAcknowledgement = null,
      remotePersistenceResult = null,
      collectionId = null,
      collectionRevision = 0,
      collectionDiagnostics = const <CollectionDiagnostic>[],
      collectionStatusMessage = null;

  /// Current library lifecycle status.
  final LibraryLifecycleStatus lifecycleStatus;

  /// All runtime folder entries keyed by library identifier.
  final Map<String, LibraryFolderEntry> foldersById;

  /// All runtime note entries keyed by library identifier.
  final Map<String, LibraryNoteEntry> notesById;

  /// Currently selected folder identifier. `null` represents the root shell.
  final String? currentFolderId;

  /// Currently selected library surface.
  final LibrarySurface activeSurface;

  /// Current main-pane layout mode.
  final LibraryViewMode viewMode;

  /// Current main-pane sort order.
  final LibrarySortOrder sortOrder;

  /// Submitted library search query used by the dedicated search surface.
  final String searchQuery;

  /// Active type filter for the dedicated search surface.
  final LibrarySearchFilter searchFilter;

  /// Recent submitted search strings shown when the surface is idle.
  final List<String> searchHistory;

  /// Folder identifiers currently staged in runtime-local trash.
  final Set<String> trashedFolderIds;

  /// Note identifiers currently staged in runtime-local trash.
  final Set<String> trashedNoteIds;

  /// Scoped settings owned by the Phase 2 settings surface.
  final LibrarySettings settings;

  /// One-shot editor navigation request.
  final LibraryNavigationRequest? navigationRequest;

  /// One-shot snapshot-save acknowledgement for editor exit coordination.
  final LibraryNoteSnapshotSaveAcknowledgement? snapshotSaveAcknowledgement;

  /// One-shot remote Save copy or Import result for remote workspace UI.
  final LibraryRemotePersistenceResult? remotePersistenceResult;

  /// Active durable Collection identifier, if a repository snapshot is loaded.
  final String? collectionId;

  /// Latest durable Collection snapshot revision observed by the shell.
  final int collectionRevision;

  /// Redacted Collection diagnostics surfaced by the repository or scanner.
  final List<CollectionDiagnostic> collectionDiagnostics;

  /// Optional user-facing status for loading, failure, or stale snapshots.
  final String? collectionStatusMessage;

  /// Returns whether the library shell finished booting.
  bool get isReady {
    return lifecycleStatus == LibraryLifecycleStatus.ready;
  }

  /// Returns whether the library can still render and accept navigation.
  bool get isInteractive {
    return lifecycleStatus == LibraryLifecycleStatus.ready ||
        lifecycleStatus == LibraryLifecycleStatus.stale;
  }

  /// Currently selected folder, if any.
  LibraryFolderEntry? get currentFolder {
    if (currentFolderId == null) {
      return null;
    }
    final LibraryFolderEntry? folder = foldersById[currentFolderId];
    if (folder == null || _isFolderHidden(folder.id)) {
      return null;
    }
    return folder;
  }

  /// User-visible title for the current surface or container.
  String get currentContainerTitle {
    switch (activeSurface) {
      case LibrarySurface.home:
        return currentFolder?.title ?? 'Library';
      case LibrarySurface.quickAccess:
        return 'Quick Access';
      case LibrarySurface.favorites:
        return 'Favorites';
      case LibrarySurface.search:
        return searchQuery.trim().isEmpty ? 'Search Library' : 'Search Results';
      case LibrarySurface.trash:
        return 'Trash';
      case LibrarySurface.settings:
        return 'Settings';
    }
  }

  /// Folder path from the root library to the current container.
  List<LibraryFolderEntry> get currentFolderPath {
    if (activeSurface != LibrarySurface.home) {
      return const <LibraryFolderEntry>[];
    }

    final List<LibraryFolderEntry> path = <LibraryFolderEntry>[];
    LibraryFolderEntry? cursor = currentFolder;

    while (cursor != null) {
      path.add(cursor);
      cursor = cursor.parentFolderId == null
          ? null
          : foldersById[cursor.parentFolderId];
      if (cursor != null && _isFolderHidden(cursor.id)) {
        cursor = null;
      }
    }

    return path.reversed.toList(growable: false);
  }

  /// All non-trashed notes known to the library shell.
  List<LibraryNoteEntry> get allNotes {
    return _sortNotes(
      notesById.values
          .where((LibraryNoteEntry note) {
            return !_isNoteHidden(note.id);
          })
          .toList(growable: false),
    );
  }

  /// Folders shown in the current home container.
  List<LibraryFolderEntry> get visibleFolders {
    if (activeSurface != LibrarySurface.home) {
      return const <LibraryFolderEntry>[];
    }
    final List<LibraryFolderEntry> folders = foldersById.values
        .where((LibraryFolderEntry folder) {
          return folder.parentFolderId == currentFolderId &&
              !_isFolderHidden(folder.id);
        })
        .toList(growable: false);
    return _sortFolders(folders);
  }

  /// Notes shown in the current home container.
  List<LibraryNoteEntry> get visibleNotes {
    if (activeSurface != LibrarySurface.home) {
      return const <LibraryNoteEntry>[];
    }
    final List<LibraryNoteEntry> notes = notesById.values
        .where((LibraryNoteEntry note) {
          return note.folderId == currentFolderId && !_isNoteHidden(note.id);
        })
        .toList(growable: false);
    return _sortNotes(notes);
  }

  /// Root-level folders used by the sidebar tree.
  List<LibraryFolderEntry> get rootFolders {
    final List<LibraryFolderEntry> folders = foldersById.values
        .where((LibraryFolderEntry folder) {
          return folder.parentFolderId == null && !_isFolderHidden(folder.id);
        })
        .toList(growable: false);
    return _sortFolders(
      folders,
      sortOrderOverride: LibrarySortOrder.alphabetical,
    );
  }

  /// Notes surfaced by the Quick Access carousel on the home surface.
  List<LibraryNoteEntry> get quickAccessNotes {
    return quickAccessCatalog.take(8).toList(growable: false);
  }

  /// Uncapped quick-access candidates used by the dedicated surface.
  List<LibraryNoteEntry> get quickAccessCatalog {
    final List<LibraryNoteEntry> pinnedNotes = notesById.values
        .where((LibraryNoteEntry note) {
          return note.isPinned && !_isNoteHidden(note.id);
        })
        .toList(growable: false);
    pinnedNotes.sort((LibraryNoteEntry left, LibraryNoteEntry right) {
      final int recentComparison = right.recentActivityAt.compareTo(
        left.recentActivityAt,
      );
      if (recentComparison != 0) {
        return recentComparison;
      }
      return left.title.toLowerCase().compareTo(right.title.toLowerCase());
    });

    final List<LibraryNoteEntry> recentNotes = notesById.values
        .where((LibraryNoteEntry note) {
          return !note.isPinned && !_isNoteHidden(note.id);
        })
        .toList(growable: false);
    recentNotes.sort((LibraryNoteEntry left, LibraryNoteEntry right) {
      final int recentComparison = right.recentActivityAt.compareTo(
        left.recentActivityAt,
      );
      if (recentComparison != 0) {
        return recentComparison;
      }
      return left.title.toLowerCase().compareTo(right.title.toLowerCase());
    });

    return <LibraryNoteEntry>[...pinnedNotes, ...recentNotes];
  }

  /// Quick-access section used by the dedicated quick-access surface.
  List<LibraryCollectionSection> get quickAccessSections {
    final List<LibraryCollectionEntry> entries = quickAccessCatalog
        .map((LibraryNoteEntry note) {
          return _toNoteCollectionEntry(note);
        })
        .toList(growable: false);
    if (entries.isEmpty) {
      return const <LibraryCollectionSection>[];
    }
    return <LibraryCollectionSection>[
      LibraryCollectionSection(
        id: 'quick-access-notes',
        title: 'Pinned and recent notes',
        items: entries,
      ),
    ];
  }

  /// Favorite folders grouped for the dedicated Favorites surface.
  List<LibraryFolderEntry> get favoriteFolders {
    final List<LibraryFolderEntry> folders = foldersById.values
        .where((LibraryFolderEntry folder) {
          return folder.isFavorite && !_isFolderHidden(folder.id);
        })
        .toList(growable: false);
    return _sortFolders(
      folders,
      sortOrderOverride: LibrarySortOrder.alphabetical,
    );
  }

  /// Favorite notes grouped for the dedicated Favorites surface.
  List<LibraryNoteEntry> get favoriteNotes {
    final List<LibraryNoteEntry> notes = notesById.values
        .where((LibraryNoteEntry note) {
          return note.isPinned && !_isNoteHidden(note.id);
        })
        .toList(growable: false);
    notes.sort((LibraryNoteEntry left, LibraryNoteEntry right) {
      final int recentComparison = right.recentActivityAt.compareTo(
        left.recentActivityAt,
      );
      if (recentComparison != 0) {
        return recentComparison;
      }
      return left.title.toLowerCase().compareTo(right.title.toLowerCase());
    });
    return notes;
  }

  /// Backward-compatible alias used by existing tests and sidebar copy.
  List<LibraryNoteEntry> get pinnedNotes {
    return favoriteNotes;
  }

  /// Shared grouped favorites projection used by the dedicated surface.
  List<LibraryCollectionSection> get favoriteSections {
    final List<LibraryCollectionSection> sections =
        <LibraryCollectionSection>[];
    if (favoriteFolders.isNotEmpty) {
      sections.add(
        LibraryCollectionSection(
          id: 'favorite-folders',
          title: 'Favorite folders',
          items: favoriteFolders
              .map((LibraryFolderEntry folder) {
                return _toFolderCollectionEntry(folder);
              })
              .toList(growable: false),
        ),
      );
    }
    if (favoriteNotes.isNotEmpty) {
      sections.add(
        LibraryCollectionSection(
          id: 'favorite-notes',
          title: 'Favorite notes',
          items: favoriteNotes
              .map((LibraryNoteEntry note) {
                return _toNoteCollectionEntry(note);
              })
              .toList(growable: false),
        ),
      );
    }
    return sections;
  }

  /// Recent notes shown in the sidebar.
  List<LibraryNoteEntry> get recentNotes {
    final List<LibraryNoteEntry> notes = notesById.values
        .where((LibraryNoteEntry note) => !_isNoteHidden(note.id))
        .toList(growable: false);
    notes.sort((LibraryNoteEntry left, LibraryNoteEntry right) {
      final int recentComparison = right.recentActivityAt.compareTo(
        left.recentActivityAt,
      );
      if (recentComparison != 0) {
        return recentComparison;
      }
      return left.title.toLowerCase().compareTo(right.title.toLowerCase());
    });
    return notes.take(6).toList(growable: false);
  }

  /// Returns sorted child folders for the provided parent identifier.
  List<LibraryFolderEntry> childFoldersFor(String? parentFolderId) {
    final List<LibraryFolderEntry> folders = foldersById.values
        .where((LibraryFolderEntry folder) {
          return folder.parentFolderId == parentFolderId &&
              !_isFolderHidden(folder.id);
        })
        .toList(growable: false);
    return _sortFolders(
      folders,
      sortOrderOverride: LibrarySortOrder.alphabetical,
    );
  }

  /// Shared grouped search projection used by the dedicated search surface.
  List<LibraryCollectionSection> get searchSections {
    final String trimmedQuery = searchQuery.trim().toLowerCase();
    if (trimmedQuery.isEmpty) {
      return const <LibraryCollectionSection>[];
    }

    final List<LibraryCollectionSection> sections =
        <LibraryCollectionSection>[];
    final List<LibraryFolderEntry> matchingFolders = _matchingFolders(
      trimmedQuery,
    );
    final List<LibraryNoteEntry> matchingNotes = _matchingNotes(trimmedQuery);

    if (searchFilter != LibrarySearchFilter.notes &&
        matchingFolders.isNotEmpty) {
      sections.add(
        LibraryCollectionSection(
          id: 'search-folders',
          title: 'Folders',
          items: matchingFolders
              .map((LibraryFolderEntry folder) {
                return _toFolderCollectionEntry(folder);
              })
              .toList(growable: false),
        ),
      );
    }

    if (searchFilter != LibrarySearchFilter.folders &&
        matchingNotes.isNotEmpty) {
      sections.add(
        LibraryCollectionSection(
          id: 'search-notes',
          title: 'Notes',
          items: matchingNotes
              .map((LibraryNoteEntry note) {
                return _toNoteCollectionEntry(note);
              })
              .toList(growable: false),
        ),
      );
    }

    return sections;
  }

  /// Returns note matches for the provided metadata-driven query.
  List<LibraryNoteEntry> searchNotes(String query) {
    final String trimmedQuery = query.trim().toLowerCase();
    if (trimmedQuery.isEmpty) {
      return recentNotes;
    }
    return _matchingNotes(trimmedQuery);
  }

  /// Shared grouped trash projection used by the dedicated recovery surface.
  List<LibraryCollectionSection> get trashSections {
    final List<LibraryCollectionSection> sections =
        <LibraryCollectionSection>[];
    final List<LibraryFolderEntry> trashedFolders = _rootTrashedFolders();
    final List<LibraryNoteEntry> trashedNotes = _rootTrashedNotes();

    if (trashedFolders.isNotEmpty) {
      sections.add(
        LibraryCollectionSection(
          id: 'trash-folders',
          title: 'Folders',
          items: trashedFolders
              .map((LibraryFolderEntry folder) {
                return _toFolderCollectionEntry(folder);
              })
              .toList(growable: false),
        ),
      );
    }

    if (trashedNotes.isNotEmpty) {
      sections.add(
        LibraryCollectionSection(
          id: 'trash-notes',
          title: 'Notes',
          items: trashedNotes
              .map((LibraryNoteEntry note) {
                return _toNoteCollectionEntry(note);
              })
              .toList(growable: false),
        ),
      );
    }

    return sections;
  }

  /// Returns whether the runtime-local Trash currently has recoverable items.
  bool get hasTrashItems {
    return trashSections.isNotEmpty;
  }

  /// Counts direct child folders and notes for one folder card.
  int itemCountForFolder(String folderId) {
    final int folderCount = foldersById.values.where((
      LibraryFolderEntry folder,
    ) {
      return folder.parentFolderId == folderId && !_isFolderHidden(folder.id);
    }).length;
    final int noteCount = notesById.values.where((LibraryNoteEntry note) {
      return note.folderId == folderId && !_isNoteHidden(note.id);
    }).length;
    return folderCount + noteCount;
  }

  /// Returns whether the provided folder currently sits in runtime-local trash.
  bool isFolderTrashed(String folderId) {
    return trashedFolderIds.contains(folderId);
  }

  /// Returns whether the provided note currently sits in runtime-local trash.
  bool isNoteTrashed(String noteId) {
    return trashedNoteIds.contains(noteId);
  }

  /// Creates a modified copy of the library state.
  LibraryState copyWith({
    LibraryLifecycleStatus? lifecycleStatus,
    Map<String, LibraryFolderEntry>? foldersById,
    Map<String, LibraryNoteEntry>? notesById,
    String? currentFolderId,
    bool clearCurrentFolderId = false,
    LibrarySurface? activeSurface,
    LibraryViewMode? viewMode,
    LibrarySortOrder? sortOrder,
    String? searchQuery,
    LibrarySearchFilter? searchFilter,
    List<String>? searchHistory,
    Set<String>? trashedFolderIds,
    Set<String>? trashedNoteIds,
    LibrarySettings? settings,
    LibraryNavigationRequest? navigationRequest,
    bool clearNavigationRequest = false,
    LibraryNoteSnapshotSaveAcknowledgement? snapshotSaveAcknowledgement,
    bool clearSnapshotSaveAcknowledgement = false,
    LibraryRemotePersistenceResult? remotePersistenceResult,
    bool clearRemotePersistenceResult = false,
    String? collectionId,
    bool clearCollectionId = false,
    int? collectionRevision,
    List<CollectionDiagnostic>? collectionDiagnostics,
    String? collectionStatusMessage,
    bool clearCollectionStatusMessage = false,
  }) {
    return LibraryState(
      lifecycleStatus: lifecycleStatus ?? this.lifecycleStatus,
      foldersById: Map<String, LibraryFolderEntry>.unmodifiable(
        foldersById ?? this.foldersById,
      ),
      notesById: Map<String, LibraryNoteEntry>.unmodifiable(
        notesById ?? this.notesById,
      ),
      currentFolderId: clearCurrentFolderId
          ? null
          : currentFolderId ?? this.currentFolderId,
      activeSurface: activeSurface ?? this.activeSurface,
      viewMode: viewMode ?? this.viewMode,
      sortOrder: sortOrder ?? this.sortOrder,
      searchQuery: searchQuery ?? this.searchQuery,
      searchFilter: searchFilter ?? this.searchFilter,
      searchHistory: List<String>.unmodifiable(
        searchHistory ?? this.searchHistory,
      ),
      trashedFolderIds: Set<String>.unmodifiable(
        trashedFolderIds ?? this.trashedFolderIds,
      ),
      trashedNoteIds: Set<String>.unmodifiable(
        trashedNoteIds ?? this.trashedNoteIds,
      ),
      settings: settings ?? this.settings,
      navigationRequest: clearNavigationRequest
          ? null
          : navigationRequest ?? this.navigationRequest,
      snapshotSaveAcknowledgement: clearSnapshotSaveAcknowledgement
          ? null
          : snapshotSaveAcknowledgement ?? this.snapshotSaveAcknowledgement,
      remotePersistenceResult: clearRemotePersistenceResult
          ? null
          : remotePersistenceResult ?? this.remotePersistenceResult,
      collectionId: clearCollectionId
          ? null
          : collectionId ?? this.collectionId,
      collectionRevision: collectionRevision ?? this.collectionRevision,
      collectionDiagnostics: List<CollectionDiagnostic>.unmodifiable(
        collectionDiagnostics ?? this.collectionDiagnostics,
      ),
      collectionStatusMessage: clearCollectionStatusMessage
          ? null
          : collectionStatusMessage ?? this.collectionStatusMessage,
    );
  }

  /// Builds a shared collection projection for one folder entry.
  LibraryCollectionEntry _toFolderCollectionEntry(LibraryFolderEntry folder) {
    final String? parentFolderTitle = folder.parentFolderId == null
        ? null
        : foldersById[folder.parentFolderId]?.title;
    return LibraryCollectionEntry.folder(
      folder: folder,
      itemCount: itemCountForFolder(folder.id),
      parentFolderTitle: parentFolderTitle,
    );
  }

  /// Builds a shared collection projection for one note entry.
  LibraryCollectionEntry _toNoteCollectionEntry(LibraryNoteEntry note) {
    final String? parentFolderTitle = note.folderId == null
        ? null
        : foldersById[note.folderId]?.title;
    return LibraryCollectionEntry.note(
      note: note,
      parentFolderTitle: parentFolderTitle,
    );
  }

  /// Returns whether one folder matches the current search query.
  bool _matchesFolderQuery(LibraryFolderEntry folder, String trimmedQuery) {
    final String folderId = folder.id.toLowerCase();
    final String title = folder.title.toLowerCase();
    final String parentTitle = folder.parentFolderId == null
        ? 'library'
        : foldersById[folder.parentFolderId]?.title.toLowerCase() ?? 'library';
    return folderId.contains(trimmedQuery) ||
        title.contains(trimmedQuery) ||
        parentTitle.contains(trimmedQuery);
  }

  /// Returns whether one note matches the current search query.
  bool _matchesNoteQuery(LibraryNoteEntry note, String trimmedQuery) {
    final String noteId = note.id.toLowerCase();
    final String title = note.title.toLowerCase();
    final String preview = note.previewText.toLowerCase();
    final String folderTitle = note.folderId == null
        ? 'library'
        : foldersById[note.folderId]?.title.toLowerCase() ?? 'library';
    final String templateLabel = note.template.label.toLowerCase();
    return noteId.contains(trimmedQuery) ||
        title.contains(trimmedQuery) ||
        preview.contains(trimmedQuery) ||
        folderTitle.contains(trimmedQuery) ||
        templateLabel.contains(trimmedQuery);
  }

  /// Returns matching non-trashed folders sorted for search presentation.
  List<LibraryFolderEntry> _matchingFolders(String trimmedQuery) {
    final List<LibraryFolderEntry> matches = foldersById.values
        .where((LibraryFolderEntry folder) {
          return !_isFolderHidden(folder.id) &&
              _matchesFolderQuery(folder, trimmedQuery);
        })
        .toList(growable: false);
    return _sortFolders(
      matches,
      sortOrderOverride: LibrarySortOrder.alphabetical,
    );
  }

  /// Returns matching non-trashed notes sorted for search presentation.
  List<LibraryNoteEntry> _matchingNotes(String trimmedQuery) {
    final List<LibraryNoteEntry> matches = notesById.values
        .where((LibraryNoteEntry note) {
          return !_isNoteHidden(note.id) &&
              _matchesNoteQuery(note, trimmedQuery);
        })
        .toList(growable: false);
    matches.sort((LibraryNoteEntry left, LibraryNoteEntry right) {
      final int recentComparison = right.recentActivityAt.compareTo(
        left.recentActivityAt,
      );
      if (recentComparison != 0) {
        return recentComparison;
      }
      return left.title.toLowerCase().compareTo(right.title.toLowerCase());
    });
    return matches;
  }

  /// Returns whether the folder should disappear from standard library views.
  bool _isFolderHidden(String folderId) {
    if (trashedFolderIds.contains(folderId)) {
      return true;
    }
    String? parentFolderId = foldersById[folderId]?.parentFolderId;
    while (parentFolderId != null) {
      if (trashedFolderIds.contains(parentFolderId)) {
        return true;
      }
      parentFolderId = foldersById[parentFolderId]?.parentFolderId;
    }
    return false;
  }

  /// Returns whether the note should disappear from standard library views.
  bool _isNoteHidden(String noteId) {
    if (trashedNoteIds.contains(noteId)) {
      return true;
    }
    String? parentFolderId = notesById[noteId]?.folderId;
    while (parentFolderId != null) {
      if (trashedFolderIds.contains(parentFolderId)) {
        return true;
      }
      parentFolderId = foldersById[parentFolderId]?.parentFolderId;
    }
    return false;
  }

  /// Returns whether a folder has a trashed ancestor folder.
  bool _hasTrashedAncestorFolder(String? folderId) {
    String? cursor = folderId;
    while (cursor != null) {
      final LibraryFolderEntry? folder = foldersById[cursor];
      if (folder == null) {
        return false;
      }
      if (trashedFolderIds.contains(folder.id)) {
        return true;
      }
      cursor = folder.parentFolderId;
    }
    return false;
  }

  /// Returns root-level trashed folders for the Trash surface.
  List<LibraryFolderEntry> _rootTrashedFolders() {
    final List<LibraryFolderEntry> folders = foldersById.values
        .where((LibraryFolderEntry folder) {
          if (!trashedFolderIds.contains(folder.id)) {
            return false;
          }
          return !_hasTrashedAncestorFolder(folder.parentFolderId);
        })
        .toList(growable: false);
    return _sortFolders(
      folders,
      sortOrderOverride: LibrarySortOrder.alphabetical,
    );
  }

  /// Returns root-level trashed notes for the Trash surface.
  List<LibraryNoteEntry> _rootTrashedNotes() {
    final List<LibraryNoteEntry> notes = notesById.values
        .where((LibraryNoteEntry note) {
          return trashedNoteIds.contains(note.id) &&
              !_hasTrashedAncestorFolder(note.folderId);
        })
        .toList(growable: false);
    notes.sort((LibraryNoteEntry left, LibraryNoteEntry right) {
      final int recentComparison = right.updatedAt.compareTo(left.updatedAt);
      if (recentComparison != 0) {
        return recentComparison;
      }
      return left.title.toLowerCase().compareTo(right.title.toLowerCase());
    });
    return notes;
  }

  List<LibraryFolderEntry> _sortFolders(
    List<LibraryFolderEntry> folders, {
    LibrarySortOrder? sortOrderOverride,
  }) {
    final LibrarySortOrder effectiveSortOrder = sortOrderOverride ?? sortOrder;
    folders.sort((LibraryFolderEntry left, LibraryFolderEntry right) {
      if (effectiveSortOrder == LibrarySortOrder.alphabetical) {
        return left.title.toLowerCase().compareTo(right.title.toLowerCase());
      }
      final int updatedComparison = right.updatedAt.compareTo(left.updatedAt);
      if (updatedComparison != 0) {
        return updatedComparison;
      }
      return left.title.toLowerCase().compareTo(right.title.toLowerCase());
    });
    return folders;
  }

  List<LibraryNoteEntry> _sortNotes(List<LibraryNoteEntry> notes) {
    notes.sort((LibraryNoteEntry left, LibraryNoteEntry right) {
      if (sortOrder == LibrarySortOrder.alphabetical) {
        return left.title.toLowerCase().compareTo(right.title.toLowerCase());
      }
      final int updatedComparison = right.updatedAt.compareTo(left.updatedAt);
      if (updatedComparison != 0) {
        return updatedComparison;
      }
      return left.title.toLowerCase().compareTo(right.title.toLowerCase());
    });
    return notes;
  }

  @override
  bool operator ==(Object other) {
    return other is LibraryState &&
        other.lifecycleStatus == lifecycleStatus &&
        _mapEquals(other.foldersById, foldersById) &&
        _mapEquals(other.notesById, notesById) &&
        other.currentFolderId == currentFolderId &&
        other.activeSurface == activeSurface &&
        other.viewMode == viewMode &&
        other.sortOrder == sortOrder &&
        other.searchQuery == searchQuery &&
        _listEquals(other.searchHistory, searchHistory) &&
        other.searchFilter == searchFilter &&
        _setEquals(other.trashedFolderIds, trashedFolderIds) &&
        _setEquals(other.trashedNoteIds, trashedNoteIds) &&
        other.settings == settings &&
        other.navigationRequest == navigationRequest &&
        other.snapshotSaveAcknowledgement == snapshotSaveAcknowledgement &&
        other.remotePersistenceResult == remotePersistenceResult &&
        other.collectionId == collectionId &&
        other.collectionRevision == collectionRevision &&
        _listEquals(other.collectionDiagnostics, collectionDiagnostics) &&
        other.collectionStatusMessage == collectionStatusMessage;
  }

  @override
  int get hashCode {
    return Object.hash(
      lifecycleStatus,
      Object.hashAllUnordered(foldersById.entries),
      Object.hashAllUnordered(notesById.entries),
      currentFolderId,
      activeSurface,
      viewMode,
      sortOrder,
      searchQuery,
      searchFilter,
      Object.hashAll(searchHistory),
      Object.hashAllUnordered(trashedFolderIds),
      Object.hashAllUnordered(trashedNoteIds),
      settings,
      navigationRequest,
      snapshotSaveAcknowledgement,
      remotePersistenceResult,
      collectionId,
      collectionRevision,
      Object.hashAll(collectionDiagnostics),
      collectionStatusMessage,
    );
  }
}

bool _mapEquals<T, U>(Map<T, U> left, Map<T, U> right) {
  if (identical(left, right)) {
    return true;
  }
  if (left.length != right.length) {
    return false;
  }
  for (final MapEntry<T, U> entry in left.entries) {
    if (!right.containsKey(entry.key) || right[entry.key] != entry.value) {
      return false;
    }
  }
  return true;
}

bool _listEquals<T>(List<T> left, List<T> right) {
  if (identical(left, right)) {
    return true;
  }
  if (left.length != right.length) {
    return false;
  }
  for (int index = 0; index < left.length; index += 1) {
    if (left[index] != right[index]) {
      return false;
    }
  }
  return true;
}

bool _setEquals<T>(Set<T> left, Set<T> right) {
  if (identical(left, right)) {
    return true;
  }
  if (left.length != right.length) {
    return false;
  }
  for (final T value in left) {
    if (!right.contains(value)) {
      return false;
    }
  }
  return true;
}
