import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:modu_note/editor_core/domain/entities/ink_brush_style.dart';
import 'package:modu_note/editor_core/domain/entities/ink_page.dart';
import 'package:modu_note/editor_core/domain/entities/ink_note_document.dart';
import 'package:modu_note/editor_core/domain/entities/ink_stroke.dart';
import 'package:modu_note/editor_core/domain/entities/ink_tool.dart';
import 'package:modu_note/editor_core/infrastructure/ids/ink_id_generator.dart';
import 'package:modu_note/workbench/collection/collection_repository.dart';
import 'package:modu_note/workbench/library/library_event.dart';
import 'package:modu_note/workbench/library/library_id_generator.dart';
import 'package:modu_note/workbench/library/library_models.dart';
import 'package:modu_note/workbench/library/library_state.dart';

/// Bloc that owns low-frequency note-library orchestration.
class LibraryBloc extends Bloc<LibraryEvent, LibraryState> {
  /// Creates the library shell bloc.
  LibraryBloc({
    LibraryIdGenerator? libraryIdGenerator,
    InkIdGenerator? inkIdGenerator,
    DateTime Function()? now,
    LibraryState? bootstrapState,
    CollectionRepository? collectionRepository,
    bool useDemoBootstrap = false,
  }) : _libraryIdGenerator =
           libraryIdGenerator ?? RuntimeLibraryIdGenerator(now: now),
       _inkIdGenerator = inkIdGenerator ?? TimestampInkIdGenerator(now: now),
       _now = now ?? DateTime.now,
       _bootstrapState = bootstrapState,
       _collectionRepository = collectionRepository,
       _useDemoBootstrap = useDemoBootstrap,
       super(const LibraryState.initial()) {
    on<LibraryStarted>(_onStarted);
    on<LibraryCollectionRescanRequested>(_onCollectionRescanRequested);
    on<LibraryRootRequested>(_onRootRequested);
    on<LibrarySurfaceChanged>(_onSurfaceChanged);
    on<LibraryFolderOpened>(_onFolderOpened);
    on<LibraryViewModeChanged>(_onViewModeChanged);
    on<LibrarySortOrderChanged>(_onSortOrderChanged);
    on<LibrarySearchSubmitted>(_onSearchSubmitted);
    on<LibrarySearchCleared>(_onSearchCleared);
    on<LibrarySearchFilterChanged>(_onSearchFilterChanged);
    on<LibraryFolderCreatedRequested>(_onFolderCreatedRequested);
    on<LibraryBlankNoteCreatedRequested>(_onBlankNoteCreatedRequested);
    on<LibraryCustomNoteCreatedRequested>(_onCustomNoteCreatedRequested);
    on<LibraryRemoteNotePersisted>(_onRemoteNotePersisted);
    on<LibraryRemotePersistenceResultConsumed>(
      _onRemotePersistenceResultConsumed,
    );
    on<LibraryNoteOpened>(_onNoteOpened);
    on<LibraryFolderFavoriteToggled>(_onFolderFavoriteToggled);
    on<LibraryNoteFavoriteToggled>(_onNoteFavoriteToggled);
    on<LibraryFolderMovedToTrashRequested>(_onFolderMovedToTrashRequested);
    on<LibraryNoteMovedToTrashRequested>(_onNoteMovedToTrashRequested);
    on<LibraryFolderRestoreRequested>(_onFolderRestoreRequested);
    on<LibraryNoteRestoreRequested>(_onNoteRestoreRequested);
    on<LibraryFolderPermanentDeleteRequested>(
      _onFolderPermanentDeleteRequested,
    );
    on<LibraryNotePermanentDeleteRequested>(_onNotePermanentDeleteRequested);
    on<LibraryTrashEmptiedRequested>(_onTrashEmptiedRequested);
    on<LibraryThemePreferenceChanged>(_onThemePreferenceChanged);
    on<LibraryDefaultTemplateChanged>(_onDefaultTemplateChanged);
    on<LibraryStylusColorChanged>(_onStylusColorChanged);
    on<LibraryStylusSizeChanged>(_onStylusSizeChanged);
    on<LibraryStylusEraserModeChanged>(_onStylusEraserModeChanged);
    on<LibraryNoteTitleChanged>(_onNoteTitleChanged);
    on<LibraryNoteSnapshotSaved>(_onNoteSnapshotSaved);
    on<LibraryNavigationRequestConsumed>(_onNavigationRequestConsumed);
    on<LibraryNoteSnapshotSaveAcknowledgementConsumed>(
      _onSnapshotSaveAcknowledgementConsumed,
    );
  }

  final LibraryIdGenerator _libraryIdGenerator;
  final InkIdGenerator _inkIdGenerator;
  final DateTime Function() _now;
  final LibraryState? _bootstrapState;
  final CollectionRepository? _collectionRepository;
  final bool _useDemoBootstrap;
  int _navigationSequence = 0;
  int _snapshotSaveAcknowledgementSequence = 0;

  /// Handles the initial boot event for the library shell.
  Future<void> _onStarted(
    LibraryStarted event,
    Emitter<LibraryState> emit,
  ) async {
    if (state.isInteractive) {
      return;
    }
    final CollectionRepository? collectionRepository = _collectionRepository;
    if (collectionRepository != null) {
      emit(
        state.copyWith(
          lifecycleStatus: LibraryLifecycleStatus.loading,
          collectionStatusMessage: 'Opening Collection...',
        ),
      );
      try {
        final CollectionSnapshot snapshot = await collectionRepository
            .loadSnapshot();
        emit(snapshot.toLibraryState());
      } on Object {
        emit(
          const LibraryState.initial().copyWith(
            lifecycleStatus: LibraryLifecycleStatus.failure,
            collectionStatusMessage: 'Collection could not be opened.',
          ),
        );
      }
      return;
    }
    if (_bootstrapState != null) {
      emit(_bootstrapState);
      return;
    }
    if (_useDemoBootstrap) {
      emit(_buildInitialState());
      return;
    }
    emit(
      const LibraryState.initial().copyWith(
        lifecycleStatus: LibraryLifecycleStatus.ready,
      ),
    );
  }

  /// Reloads the active Collection from durable storage.
  Future<void> _onCollectionRescanRequested(
    LibraryCollectionRescanRequested event,
    Emitter<LibraryState> emit,
  ) async {
    final CollectionRepository? collectionRepository = _collectionRepository;
    if (collectionRepository == null) {
      return;
    }
    final LibraryState previousState = state;
    emit(
      state.copyWith(
        lifecycleStatus: LibraryLifecycleStatus.loading,
        collectionStatusMessage: 'Rescanning Collection...',
      ),
    );
    try {
      final CollectionSnapshot snapshot = await collectionRepository
          .loadSnapshot();
      emit(
        _mergeRepositoryState(
          persistedState: snapshot.toLibraryState(),
          requestedState: previousState.copyWith(
            lifecycleStatus: LibraryLifecycleStatus.ready,
            clearCollectionStatusMessage: true,
          ),
        ),
      );
    } on Object {
      emit(
        previousState.copyWith(
          lifecycleStatus: previousState.isInteractive
              ? LibraryLifecycleStatus.stale
              : LibraryLifecycleStatus.failure,
          collectionStatusMessage:
              'Collection rescan failed. Showing the last known snapshot.',
        ),
      );
    }
  }

  /// Emits runtime state or persists it first when a repository is attached.
  Future<void> _emitPersisted(
    LibraryState nextState,
    Emitter<LibraryState> emit,
  ) async {
    final CollectionRepository? collectionRepository = _collectionRepository;
    if (collectionRepository == null) {
      emit(nextState);
      return;
    }

    try {
      final CollectionMutationResult result = await collectionRepository
          .saveLibraryState(nextState);
      emit(
        _mergeRepositoryState(
          persistedState: result.snapshot.toLibraryState(),
          requestedState: nextState,
        ),
      );
    } on Object {
      emit(
        state.copyWith(
          lifecycleStatus: LibraryLifecycleStatus.stale,
          collectionStatusMessage:
              'Collection save failed. Changes were not written to disk.',
        ),
      );
    }
  }

  /// Preserves transient UI state across repository-backed snapshot reloads.
  LibraryState _mergeRepositoryState({
    required LibraryState persistedState,
    required LibraryState requestedState,
  }) {
    return persistedState.copyWith(
      currentFolderId: requestedState.currentFolderId,
      clearCurrentFolderId: requestedState.currentFolderId == null,
      activeSurface: requestedState.activeSurface,
      viewMode: requestedState.viewMode,
      sortOrder: requestedState.sortOrder,
      searchQuery: requestedState.searchQuery,
      searchFilter: requestedState.searchFilter,
      searchHistory: requestedState.searchHistory,
      navigationRequest: requestedState.navigationRequest,
      snapshotSaveAcknowledgement: requestedState.snapshotSaveAcknowledgement,
      remotePersistenceResult: requestedState.remotePersistenceResult,
      clearCollectionStatusMessage: true,
    );
  }

  /// Handles navigation back to the root library surface.
  void _onRootRequested(
    LibraryRootRequested event,
    Emitter<LibraryState> emit,
  ) {
    emit(
      state.copyWith(
        activeSurface: LibrarySurface.home,
        clearCurrentFolderId: true,
      ),
    );
  }

  /// Handles switching between dedicated library surfaces.
  void _onSurfaceChanged(
    LibrarySurfaceChanged event,
    Emitter<LibraryState> emit,
  ) {
    if (event.surface == state.activeSurface) {
      return;
    }
    emit(state.copyWith(activeSurface: event.surface));
  }

  /// Handles navigation into a concrete folder from any surface.
  void _onFolderOpened(LibraryFolderOpened event, Emitter<LibraryState> emit) {
    if (!state.foldersById.containsKey(event.folderId) ||
        state.isFolderTrashed(event.folderId)) {
      return;
    }
    emit(
      state.copyWith(
        activeSurface: LibrarySurface.home,
        currentFolderId: event.folderId,
      ),
    );
  }

  /// Handles main-pane layout changes.
  void _onViewModeChanged(
    LibraryViewModeChanged event,
    Emitter<LibraryState> emit,
  ) {
    if (event.viewMode == state.viewMode) {
      return;
    }
    emit(state.copyWith(viewMode: event.viewMode));
  }

  /// Handles main-pane sort-order changes.
  void _onSortOrderChanged(
    LibrarySortOrderChanged event,
    Emitter<LibraryState> emit,
  ) {
    if (event.sortOrder == state.sortOrder) {
      return;
    }
    emit(state.copyWith(sortOrder: event.sortOrder));
  }

  /// Handles dedicated search submissions and search history updates.
  void _onSearchSubmitted(
    LibrarySearchSubmitted event,
    Emitter<LibraryState> emit,
  ) {
    final String trimmedQuery = event.query.trim();
    emit(
      state.copyWith(
        activeSurface: LibrarySurface.search,
        searchQuery: trimmedQuery,
        searchHistory: _recordSearchQuery(trimmedQuery),
      ),
    );
  }

  /// Handles search-query resets from the dedicated search surface.
  void _onSearchCleared(
    LibrarySearchCleared event,
    Emitter<LibraryState> emit,
  ) {
    emit(state.copyWith(searchQuery: ''));
  }

  /// Handles search-filter changes from the dedicated search surface.
  void _onSearchFilterChanged(
    LibrarySearchFilterChanged event,
    Emitter<LibraryState> emit,
  ) {
    if (event.filter == state.searchFilter) {
      return;
    }
    emit(state.copyWith(searchFilter: event.filter));
  }

  /// Handles folder creation inside the current home container.
  Future<void> _onFolderCreatedRequested(
    LibraryFolderCreatedRequested event,
    Emitter<LibraryState> emit,
  ) async {
    final String trimmedTitle = event.title.trim();
    if (trimmedTitle.isEmpty) {
      return;
    }

    final DateTime timestamp = _now();
    final LibraryFolderEntry folder = LibraryFolderEntry(
      id: _libraryIdGenerator.newFolderId(),
      parentFolderId: state.currentFolderId,
      title: trimmedTitle,
      accentColorValue: _accentColorForTitle(trimmedTitle),
      createdAt: timestamp,
      updatedAt: timestamp,
      isFavorite: false,
    );
    final Map<String, LibraryFolderEntry> nextFolders =
        Map<String, LibraryFolderEntry>.from(state.foldersById)
          ..[folder.id] = folder;

    await _emitPersisted(
      state.copyWith(
        activeSurface: LibrarySurface.home,
        foldersById: nextFolders,
      ),
      emit,
    );
  }

  /// Handles the fast blank-note creation path.
  Future<void> _onBlankNoteCreatedRequested(
    LibraryBlankNoteCreatedRequested event,
    Emitter<LibraryState> emit,
  ) async {
    await _emitPersisted(
      _createNoteState(
        template: LibraryNoteTemplate.blank,
        cover: LibraryNoteCover.sand,
      ),
      emit,
    );
  }

  /// Handles the richer templated note-creation path.
  Future<void> _onCustomNoteCreatedRequested(
    LibraryCustomNoteCreatedRequested event,
    Emitter<LibraryState> emit,
  ) async {
    await _emitPersisted(
      _createNoteState(
        template: event.template,
        cover: event.cover ?? LibraryNoteCover.sand,
      ),
      emit,
    );
  }

  /// Handles explicit remote-session Save copy and Import requests.
  Future<void> _onRemoteNotePersisted(
    LibraryRemoteNotePersisted event,
    Emitter<LibraryState> emit,
  ) async {
    try {
      final DateTime timestamp = _now();
      final LibraryNoteRestoreSnapshot restoreSnapshot =
          _createDetachedRemoteRestoreSnapshot(
            sourceSnapshot: event.restoreSnapshot,
            sourceRoomId: event.sourceRoomId,
            intent: event.intent,
            persistedAt: timestamp,
          );
      final String noteId = _libraryIdGenerator.newNoteId();
      final String title = _resolvedNoteTitle(
        fallbackTitle: 'Remote Copy ${state.notesById.length + 1}',
        document: restoreSnapshot.document,
      );
      final LibraryNoteTemplate template = libraryNoteTemplateFromMetadata(
        restoreSnapshot.document.metadata,
        fallback: LibraryNoteTemplate.blank,
      );
      final LibraryNoteCover cover = libraryNoteCoverFromMetadata(
        restoreSnapshot.document.metadata,
        fallback: LibraryNoteCover.sand,
      );
      final LibraryNoteEntry note = LibraryNoteEntry(
        id: noteId,
        folderId: state.currentFolderId,
        title: title,
        previewText: _previewTextForSnapshot(restoreSnapshot),
        createdAt: timestamp,
        updatedAt: timestamp,
        lastOpenedAt: event.intent == LibraryRemoteNotePersistenceIntent.import
            ? timestamp
            : null,
        isPinned: false,
        template: template,
        cover: cover,
        restoreSnapshot: restoreSnapshot,
      );
      final Map<String, LibraryNoteEntry> nextNotes =
          Map<String, LibraryNoteEntry>.from(state.notesById)..[note.id] = note;

      await _emitPersisted(
        state.copyWith(
          activeSurface: LibrarySurface.home,
          notesById: nextNotes,
          navigationRequest:
              event.intent == LibraryRemoteNotePersistenceIntent.import
              ? _buildNavigationRequest(noteId: note.id)
              : null,
          clearNavigationRequest:
              event.intent == LibraryRemoteNotePersistenceIntent.saveCopy,
          clearRemotePersistenceResult: true,
        ),
        emit,
      );
      emit(
        state.copyWith(
          remotePersistenceResult: LibraryRemotePersistenceResult(
            requestId: event.requestId,
            intent: event.intent,
            sourceRoomId: event.sourceRoomId,
            status: LibraryRemotePersistenceStatus.success,
            noteId: note.id,
          ),
        ),
      );
    } catch (_) {
      emit(
        state.copyWith(
          remotePersistenceResult: LibraryRemotePersistenceResult(
            requestId: event.requestId,
            intent: event.intent,
            sourceRoomId: event.sourceRoomId,
            status: LibraryRemotePersistenceStatus.failure,
            message: 'Remote session could not be saved to the library.',
          ),
        ),
      );
    }
  }

  /// Handles clearing consumed remote persistence results.
  void _onRemotePersistenceResultConsumed(
    LibraryRemotePersistenceResultConsumed event,
    Emitter<LibraryState> emit,
  ) {
    if (state.remotePersistenceResult?.requestId != event.requestId) {
      return;
    }
    emit(state.copyWith(clearRemotePersistenceResult: true));
  }

  /// Handles note-opening requests from any discovery surface.
  Future<void> _onNoteOpened(
    LibraryNoteOpened event,
    Emitter<LibraryState> emit,
  ) async {
    final LibraryNoteEntry? note = state.notesById[event.noteId];
    if (note == null || state.isNoteTrashed(event.noteId)) {
      return;
    }

    final DateTime timestamp = _now();
    final Map<String, LibraryNoteEntry> nextNotes =
        Map<String, LibraryNoteEntry>.from(state.notesById)
          ..[event.noteId] = note.copyWith(lastOpenedAt: timestamp);

    await _emitPersisted(
      state.copyWith(
        notesById: nextNotes,
        navigationRequest: _buildNavigationRequest(noteId: event.noteId),
      ),
      emit,
    );
  }

  /// Handles favorite toggles for folders.
  Future<void> _onFolderFavoriteToggled(
    LibraryFolderFavoriteToggled event,
    Emitter<LibraryState> emit,
  ) async {
    final LibraryFolderEntry? folder = state.foldersById[event.folderId];
    if (folder == null) {
      return;
    }
    final Map<String, LibraryFolderEntry> nextFolders =
        Map<String, LibraryFolderEntry>.from(state.foldersById)
          ..[event.folderId] = folder.copyWith(isFavorite: !folder.isFavorite);
    await _emitPersisted(state.copyWith(foldersById: nextFolders), emit);
  }

  /// Handles favorite toggles for notes.
  Future<void> _onNoteFavoriteToggled(
    LibraryNoteFavoriteToggled event,
    Emitter<LibraryState> emit,
  ) async {
    final LibraryNoteEntry? note = state.notesById[event.noteId];
    if (note == null) {
      return;
    }
    final Map<String, LibraryNoteEntry> nextNotes =
        Map<String, LibraryNoteEntry>.from(state.notesById)
          ..[event.noteId] = note.copyWith(isPinned: !note.isPinned);
    await _emitPersisted(state.copyWith(notesById: nextNotes), emit);
  }

  /// Handles moving a folder subtree into trash.
  Future<void> _onFolderMovedToTrashRequested(
    LibraryFolderMovedToTrashRequested event,
    Emitter<LibraryState> emit,
  ) async {
    if (!state.foldersById.containsKey(event.folderId) ||
        state.isFolderTrashed(event.folderId)) {
      return;
    }

    final Set<String> descendantFolderIds = _descendantFolderIds(
      rootFolderId: event.folderId,
      foldersById: state.foldersById,
    );
    final Set<String> descendantNoteIds = _descendantNoteIds(
      folderIds: descendantFolderIds,
      notesById: state.notesById,
    );

    await _emitPersisted(
      state.copyWith(
        trashedFolderIds: <String>{
          ...state.trashedFolderIds,
          ...descendantFolderIds,
        },
        trashedNoteIds: <String>{...state.trashedNoteIds, ...descendantNoteIds},
        clearCurrentFolderId: descendantFolderIds.contains(
          state.currentFolderId,
        ),
      ),
      emit,
    );
  }

  /// Handles moving a single note into trash.
  Future<void> _onNoteMovedToTrashRequested(
    LibraryNoteMovedToTrashRequested event,
    Emitter<LibraryState> emit,
  ) async {
    if (!state.notesById.containsKey(event.noteId) ||
        state.isNoteTrashed(event.noteId)) {
      return;
    }
    await _emitPersisted(
      state.copyWith(
        trashedNoteIds: <String>{...state.trashedNoteIds, event.noteId},
      ),
      emit,
    );
  }

  /// Handles restoring a trashed folder subtree.
  Future<void> _onFolderRestoreRequested(
    LibraryFolderRestoreRequested event,
    Emitter<LibraryState> emit,
  ) async {
    if (!state.trashedFolderIds.contains(event.folderId)) {
      return;
    }

    final Set<String> descendantFolderIds = _descendantFolderIds(
      rootFolderId: event.folderId,
      foldersById: state.foldersById,
    );
    final Set<String> descendantNoteIds = _descendantNoteIds(
      folderIds: descendantFolderIds,
      notesById: state.notesById,
    );
    final Set<String> nextTrashedFolderIds = Set<String>.from(
      state.trashedFolderIds,
    )..removeAll(descendantFolderIds);
    final Set<String> nextTrashedNoteIds = Set<String>.from(
      state.trashedNoteIds,
    )..removeAll(descendantNoteIds);

    await _emitPersisted(
      state.copyWith(
        trashedFolderIds: nextTrashedFolderIds,
        trashedNoteIds: nextTrashedNoteIds,
      ),
      emit,
    );
  }

  /// Handles restoring a single trashed note.
  Future<void> _onNoteRestoreRequested(
    LibraryNoteRestoreRequested event,
    Emitter<LibraryState> emit,
  ) async {
    if (!state.trashedNoteIds.contains(event.noteId)) {
      return;
    }
    final Set<String> nextTrashedNoteIds = Set<String>.from(
      state.trashedNoteIds,
    )..remove(event.noteId);
    await _emitPersisted(
      state.copyWith(trashedNoteIds: nextTrashedNoteIds),
      emit,
    );
  }

  /// Handles permanent deletion of a folder subtree from trash.
  Future<void> _onFolderPermanentDeleteRequested(
    LibraryFolderPermanentDeleteRequested event,
    Emitter<LibraryState> emit,
  ) async {
    if (!state.foldersById.containsKey(event.folderId)) {
      return;
    }

    final Set<String> descendantFolderIds = _descendantFolderIds(
      rootFolderId: event.folderId,
      foldersById: state.foldersById,
    );
    final Set<String> descendantNoteIds = _descendantNoteIds(
      folderIds: descendantFolderIds,
      notesById: state.notesById,
    );

    final Map<String, LibraryFolderEntry> nextFolders =
        Map<String, LibraryFolderEntry>.from(state.foldersById)
          ..removeWhere((String key, LibraryFolderEntry value) {
            return descendantFolderIds.contains(key);
          });
    final Map<String, LibraryNoteEntry> nextNotes =
        Map<String, LibraryNoteEntry>.from(state.notesById)
          ..removeWhere((String key, LibraryNoteEntry value) {
            return descendantNoteIds.contains(key);
          });
    final Set<String> nextTrashedFolderIds = Set<String>.from(
      state.trashedFolderIds,
    )..removeAll(descendantFolderIds);
    final Set<String> nextTrashedNoteIds = Set<String>.from(
      state.trashedNoteIds,
    )..removeAll(descendantNoteIds);

    await _emitPersisted(
      state.copyWith(
        foldersById: nextFolders,
        notesById: nextNotes,
        trashedFolderIds: nextTrashedFolderIds,
        trashedNoteIds: nextTrashedNoteIds,
        clearCurrentFolderId: descendantFolderIds.contains(
          state.currentFolderId,
        ),
      ),
      emit,
    );
  }

  /// Handles permanent deletion of a single note from trash.
  Future<void> _onNotePermanentDeleteRequested(
    LibraryNotePermanentDeleteRequested event,
    Emitter<LibraryState> emit,
  ) async {
    if (!state.notesById.containsKey(event.noteId)) {
      return;
    }

    final Map<String, LibraryNoteEntry> nextNotes =
        Map<String, LibraryNoteEntry>.from(state.notesById)
          ..remove(event.noteId);
    final Set<String> nextTrashedNoteIds = Set<String>.from(
      state.trashedNoteIds,
    )..remove(event.noteId);

    await _emitPersisted(
      state.copyWith(notesById: nextNotes, trashedNoteIds: nextTrashedNoteIds),
      emit,
    );
  }

  /// Handles permanently deleting every recoverable trash item.
  Future<void> _onTrashEmptiedRequested(
    LibraryTrashEmptiedRequested event,
    Emitter<LibraryState> emit,
  ) async {
    if (!state.hasTrashItems) {
      return;
    }

    final Map<String, LibraryFolderEntry> nextFolders =
        Map<String, LibraryFolderEntry>.from(state.foldersById)
          ..removeWhere((String key, LibraryFolderEntry value) {
            return state.trashedFolderIds.contains(key);
          });
    final Map<String, LibraryNoteEntry> nextNotes =
        Map<String, LibraryNoteEntry>.from(state.notesById)
          ..removeWhere((String key, LibraryNoteEntry value) {
            return state.trashedNoteIds.contains(key);
          });

    await _emitPersisted(
      state.copyWith(
        foldersById: nextFolders,
        notesById: nextNotes,
        trashedFolderIds: <String>{},
        trashedNoteIds: <String>{},
        clearCurrentFolderId:
            state.currentFolderId != null &&
            state.trashedFolderIds.contains(state.currentFolderId),
      ),
      emit,
    );
  }

  /// Handles theme preference updates from the settings surface.
  Future<void> _onThemePreferenceChanged(
    LibraryThemePreferenceChanged event,
    Emitter<LibraryState> emit,
  ) async {
    await _emitPersisted(
      state.copyWith(
        settings: state.settings.copyWith(
          themePreference: event.themePreference,
        ),
      ),
      emit,
    );
  }

  /// Handles default-template updates from the settings surface.
  Future<void> _onDefaultTemplateChanged(
    LibraryDefaultTemplateChanged event,
    Emitter<LibraryState> emit,
  ) async {
    await _emitPersisted(
      state.copyWith(
        settings: state.settings.copyWith(defaultTemplate: event.template),
      ),
      emit,
    );
  }

  /// Handles stylus color updates from the settings surface.
  Future<void> _onStylusColorChanged(
    LibraryStylusColorChanged event,
    Emitter<LibraryState> emit,
  ) async {
    await _emitPersisted(
      state.copyWith(
        settings: state.settings.copyWith(
          stylusPreferences: state.settings.stylusPreferences.copyWith(
            defaultBrushColorValue: event.colorValue,
          ),
        ),
      ),
      emit,
    );
  }

  /// Handles stylus size updates from the settings surface.
  Future<void> _onStylusSizeChanged(
    LibraryStylusSizeChanged event,
    Emitter<LibraryState> emit,
  ) async {
    await _emitPersisted(
      state.copyWith(
        settings: state.settings.copyWith(
          stylusPreferences: state.settings.stylusPreferences.copyWith(
            defaultBrushSize: event.size,
          ),
        ),
      ),
      emit,
    );
  }

  /// Handles stylus eraser-mode updates from the settings surface.
  Future<void> _onStylusEraserModeChanged(
    LibraryStylusEraserModeChanged event,
    Emitter<LibraryState> emit,
  ) async {
    await _emitPersisted(
      state.copyWith(
        settings: state.settings.copyWith(
          stylusPreferences: state.settings.stylusPreferences.copyWith(
            defaultEraserMode: event.eraserMode,
          ),
        ),
      ),
      emit,
    );
  }

  /// Handles note-title updates while keeping editor-exit acks untouched.
  Future<void> _onNoteTitleChanged(
    LibraryNoteTitleChanged event,
    Emitter<LibraryState> emit,
  ) async {
    final LibraryNoteEntry? note = state.notesById[event.noteId];
    final String nextTitle = event.title.trim();
    if (note == null || nextTitle.isEmpty || nextTitle == note.title) {
      return;
    }

    final DateTime timestamp = _now();
    final LibraryNoteRestoreSnapshot nextRestoreSnapshot =
        _restoreSnapshotWithTitle(
          restoreSnapshot: note.restoreSnapshot,
          title: nextTitle,
        );
    final Map<String, LibraryNoteEntry> nextNotes =
        Map<String, LibraryNoteEntry>.from(state.notesById)
          ..[event.noteId] = note.copyWith(
            title: nextTitle,
            updatedAt: timestamp,
            lastOpenedAt: timestamp,
            restoreSnapshot: nextRestoreSnapshot,
          );

    await _emitPersisted(state.copyWith(notesById: nextNotes), emit);
  }

  /// Handles save handoff after returning from the editor route.
  Future<void> _onNoteSnapshotSaved(
    LibraryNoteSnapshotSaved event,
    Emitter<LibraryState> emit,
  ) async {
    final LibraryNoteEntry? note = state.notesById[event.noteId];
    if (note == null) {
      return;
    }

    final DateTime timestamp = _now();
    final String resolvedTitle = _resolvedNoteTitle(
      fallbackTitle: note.title,
      document: event.restoreSnapshot.document,
    );
    final LibraryNoteTemplate resolvedTemplate =
        libraryNoteTemplateFromMetadata(
          event.restoreSnapshot.document.metadata,
          fallback: note.template,
        );
    final LibraryNoteCover resolvedCover = libraryNoteCoverFromMetadata(
      event.restoreSnapshot.document.metadata,
      fallback: note.cover,
    );
    final Map<String, LibraryNoteEntry> nextNotes =
        Map<String, LibraryNoteEntry>.from(state.notesById)
          ..[event.noteId] = note.copyWith(
            title: resolvedTitle,
            previewText: _previewTextForSnapshot(event.restoreSnapshot),
            updatedAt: timestamp,
            lastOpenedAt: timestamp,
            template: resolvedTemplate,
            cover: resolvedCover,
            restoreSnapshot: event.restoreSnapshot,
          );

    await _emitPersisted(
      state.copyWith(
        notesById: nextNotes,
        snapshotSaveAcknowledgement: _buildSnapshotSaveAcknowledgement(
          noteId: event.noteId,
        ),
      ),
      emit,
    );
  }

  /// Handles clearing consumed editor-navigation requests.
  void _onNavigationRequestConsumed(
    LibraryNavigationRequestConsumed event,
    Emitter<LibraryState> emit,
  ) {
    if (state.navigationRequest?.sequence != event.sequence) {
      return;
    }
    emit(state.copyWith(clearNavigationRequest: true));
  }

  /// Handles clearing consumed snapshot-save acknowledgements.
  void _onSnapshotSaveAcknowledgementConsumed(
    LibraryNoteSnapshotSaveAcknowledgementConsumed event,
    Emitter<LibraryState> emit,
  ) {
    if (state.snapshotSaveAcknowledgement?.sequence != event.sequence) {
      return;
    }
    emit(state.copyWith(clearSnapshotSaveAcknowledgement: true));
  }

  /// Seeds the initial library shell state used by the runtime-local MVP.
  LibraryState _buildInitialState() {
    final DateTime timestamp = _now();
    final DateTime oneHourAgo = timestamp.subtract(const Duration(hours: 1));
    final DateTime twoHoursAgo = timestamp.subtract(const Duration(hours: 2));
    final DateTime threeHoursAgo = timestamp.subtract(const Duration(hours: 3));

    final String universityId = _libraryIdGenerator.newFolderId();
    final String projectsId = _libraryIdGenerator.newFolderId();
    final String referenceId = _libraryIdGenerator.newFolderId();
    final String algebraId = _libraryIdGenerator.newFolderId();
    final String algorithmsId = _libraryIdGenerator.newFolderId();

    final Map<String, LibraryFolderEntry> folders =
        <String, LibraryFolderEntry>{
          universityId: LibraryFolderEntry(
            id: universityId,
            title: 'University',
            accentColorValue: 0xFF2F6B5F,
            createdAt: threeHoursAgo,
            updatedAt: oneHourAgo,
            isFavorite: true,
          ),
          projectsId: LibraryFolderEntry(
            id: projectsId,
            title: 'Projects',
            accentColorValue: 0xFFB8694A,
            createdAt: threeHoursAgo,
            updatedAt: twoHoursAgo,
            isFavorite: false,
          ),
          referenceId: LibraryFolderEntry(
            id: referenceId,
            title: 'Reference',
            accentColorValue: 0xFF4767C9,
            createdAt: threeHoursAgo,
            updatedAt: threeHoursAgo,
            isFavorite: false,
          ),
          algebraId: LibraryFolderEntry(
            id: algebraId,
            parentFolderId: universityId,
            title: 'Linear Algebra',
            accentColorValue: 0xFF66A18C,
            createdAt: twoHoursAgo,
            updatedAt: oneHourAgo,
            isFavorite: false,
          ),
          algorithmsId: LibraryFolderEntry(
            id: algorithmsId,
            parentFolderId: universityId,
            title: 'Algorithms',
            accentColorValue: 0xFF5D82D9,
            createdAt: twoHoursAgo,
            updatedAt: twoHoursAgo,
            isFavorite: true,
          ),
        };

    final LibraryNoteEntry dailyReview = _seedNote(
      title: 'Daily Review',
      previewText:
          'Blank page ready for lecture notes, diagrams, and action items.',
      createdAt: threeHoursAgo,
      updatedAt: oneHourAgo,
      lastOpenedAt: oneHourAgo,
      isPinned: true,
      template: LibraryNoteTemplate.ruled,
      cover: LibraryNoteCover.sand,
    );
    final LibraryNoteEntry lectureNote = _seedNote(
      folderId: algebraId,
      title: 'Week 6 Lecture',
      previewText: 'Matrices, eigenvectors, and sketch space for examples.',
      createdAt: twoHoursAgo,
      updatedAt: twoHoursAgo,
      lastOpenedAt: twoHoursAgo,
      isPinned: false,
      template: LibraryNoteTemplate.grid,
      cover: LibraryNoteCover.dusk,
    );
    final LibraryNoteEntry architectureIdeas = _seedNote(
      folderId: projectsId,
      title: 'Architecture Ideas',
      previewText: 'BLoC seams, editor boundaries, and route handoff notes.',
      createdAt: threeHoursAgo,
      updatedAt: threeHoursAgo,
      lastOpenedAt: threeHoursAgo,
      isPinned: true,
      template: LibraryNoteTemplate.dotted,
      cover: LibraryNoteCover.graphite,
    );

    final Map<String, LibraryNoteEntry> notes = <String, LibraryNoteEntry>{
      dailyReview.id: dailyReview,
      lectureNote.id: lectureNote,
      architectureIdeas.id: architectureIdeas,
    };

    return LibraryState(
      lifecycleStatus: LibraryLifecycleStatus.ready,
      foldersById: Map<String, LibraryFolderEntry>.unmodifiable(folders),
      notesById: Map<String, LibraryNoteEntry>.unmodifiable(notes),
      currentFolderId: null,
      activeSurface: LibrarySurface.home,
      viewMode: LibraryViewMode.grid,
      sortOrder: LibrarySortOrder.recentlyEdited,
      searchQuery: '',
      searchFilter: LibrarySearchFilter.all,
      searchHistory: const <String>[],
      trashedFolderIds: const <String>{},
      trashedNoteIds: const <String>{},
      settings: const LibrarySettings.initial(),
      navigationRequest: null,
      snapshotSaveAcknowledgement: null,
      remotePersistenceResult: null,
    );
  }

  /// Creates a seeded runtime-local note for bootstrap data.
  LibraryNoteEntry _seedNote({
    required String title,
    required String previewText,
    required DateTime createdAt,
    required DateTime updatedAt,
    required DateTime lastOpenedAt,
    required bool isPinned,
    required LibraryNoteTemplate template,
    required LibraryNoteCover cover,
    String? folderId,
  }) {
    return LibraryNoteEntry(
      id: _libraryIdGenerator.newNoteId(),
      folderId: folderId,
      title: title,
      previewText: previewText,
      createdAt: createdAt,
      updatedAt: updatedAt,
      lastOpenedAt: lastOpenedAt,
      isPinned: isPinned,
      template: template,
      cover: cover,
      restoreSnapshot: _createRestoreSnapshot(
        title: title,
        template: template,
        cover: cover,
        stylusPreferences: state.settings.stylusPreferences,
      ),
    );
  }

  /// Creates the next note and navigation request.
  LibraryState _createNoteState({
    required LibraryNoteTemplate template,
    required LibraryNoteCover cover,
  }) {
    final DateTime timestamp = _now();
    final String title = 'Untitled Note ${state.notesById.length + 1}';
    final LibraryNoteRestoreSnapshot restoreSnapshot = _createRestoreSnapshot(
      title: title,
      template: template,
      cover: cover,
      stylusPreferences: state.settings.stylusPreferences,
    );
    final LibraryNoteEntry note = LibraryNoteEntry(
      id: _libraryIdGenerator.newNoteId(),
      folderId: state.currentFolderId,
      title: title,
      previewText: _previewTextForSnapshot(restoreSnapshot),
      createdAt: timestamp,
      updatedAt: timestamp,
      lastOpenedAt: timestamp,
      isPinned: false,
      template: template,
      cover: cover,
      restoreSnapshot: restoreSnapshot,
    );
    final Map<String, LibraryNoteEntry> nextNotes =
        Map<String, LibraryNoteEntry>.from(state.notesById)..[note.id] = note;

    return state.copyWith(
      activeSurface: LibrarySurface.home,
      notesById: nextNotes,
      navigationRequest: _buildNavigationRequest(noteId: note.id),
    );
  }

  /// Builds a one-shot editor navigation request.
  LibraryNavigationRequest _buildNavigationRequest({required String noteId}) {
    _navigationSequence += 1;
    return LibraryNavigationRequest(
      noteId: noteId,
      sequence: _navigationSequence,
    );
  }

  /// Builds a one-shot acknowledgement for an editor-exit save handoff.
  LibraryNoteSnapshotSaveAcknowledgement _buildSnapshotSaveAcknowledgement({
    required String noteId,
  }) {
    _snapshotSaveAcknowledgementSequence += 1;
    return LibraryNoteSnapshotSaveAcknowledgement(
      noteId: noteId,
      sequence: _snapshotSaveAcknowledgementSequence,
    );
  }

  /// Returns a restore snapshot whose document metadata carries the title.
  LibraryNoteRestoreSnapshot _restoreSnapshotWithTitle({
    required LibraryNoteRestoreSnapshot restoreSnapshot,
    required String title,
  }) {
    final Map<String, String> nextMetadata = <String, String>{
      ...restoreSnapshot.document.metadata,
      'title': title,
    };
    return LibraryNoteRestoreSnapshot(
      document: restoreSnapshot.document.replaceMetadata(nextMetadata),
      selectedTool: restoreSnapshot.selectedTool,
      selectedBrushStyle: restoreSnapshot.selectedBrushStyle,
      selectedEraserMode: restoreSnapshot.selectedEraserMode,
    );
  }

  /// Builds a runtime-local restore snapshot for one new note.
  LibraryNoteRestoreSnapshot _createRestoreSnapshot({
    required String title,
    required LibraryNoteTemplate template,
    required LibraryNoteCover cover,
    required LibraryStylusPreferences stylusPreferences,
  }) {
    final String documentId = _inkIdGenerator.newDocumentId();
    final String firstPageId = _inkIdGenerator.newPageId(
      documentId: documentId,
    );
    final InkNoteDocument document =
        InkNoteDocument.empty(
          documentId: documentId,
          firstPageId: firstPageId,
        ).replaceMetadata(<String, String>{
          'title': title,
          libraryNoteTemplateMetadataKey: template.metadataValue,
          libraryNoteCoverMetadataKey: cover.metadataValue,
        });

    return LibraryNoteRestoreSnapshot(
      document: document,
      selectedTool: InkTool.pen,
      selectedBrushStyle: InkBrushStyle(
        tool: InkTool.pen,
        colorValue: stylusPreferences.defaultBrushColorValue,
        size: stylusPreferences.defaultBrushSize,
        opacity: 1.0,
      ),
      selectedEraserMode: stylusPreferences.defaultEraserMode,
    );
  }

  /// Creates a local-only copy of a remote restore payload.
  LibraryNoteRestoreSnapshot _createDetachedRemoteRestoreSnapshot({
    required LibraryNoteRestoreSnapshot sourceSnapshot,
    required String sourceRoomId,
    required LibraryRemoteNotePersistenceIntent intent,
    required DateTime persistedAt,
  }) {
    final InkNoteDocument sourceDocument = sourceSnapshot.document;
    final String documentId = _inkIdGenerator.newDocumentId();
    final List<InkPage> pages = sourceDocument.pages
        .map((InkPage page) {
          final String pageId = _inkIdGenerator.newPageId(
            documentId: documentId,
          );
          return InkPage(
            id: pageId,
            objectType: page.objectType,
            pdfAttachment: page.pdfAttachment,
            strokes: page.strokes
                .map((InkStroke stroke) {
                  return InkStroke(
                    id: _inkIdGenerator.newStrokeId(
                      documentId: documentId,
                      pageId: pageId,
                    ),
                    objectType: stroke.objectType,
                    createdAt: stroke.createdAt,
                    points: stroke.points,
                    brushStyle: stroke.brushStyle,
                  );
                })
                .toList(growable: false),
          );
        })
        .toList(growable: false);
    final Map<String, String> metadata = <String, String>{
      ...sourceDocument.metadata,
      libraryRemoteSourceRoomIdMetadataKey: sourceRoomId,
      libraryRemoteSourceDocumentIdMetadataKey: sourceDocument.id,
      libraryRemotePersistenceIntentMetadataKey: intent.metadataValue,
      libraryRemotePersistedAtMetadataKey: persistedAt
          .toUtc()
          .toIso8601String(),
    };

    return LibraryNoteRestoreSnapshot(
      document: InkNoteDocument(
        id: documentId,
        objectType: sourceDocument.objectType,
        schemaVersion: sourceDocument.schemaVersion,
        pages: pages,
        metadata: metadata,
      ),
      selectedTool: sourceSnapshot.selectedTool,
      selectedBrushStyle: sourceSnapshot.selectedBrushStyle,
      selectedEraserMode: sourceSnapshot.selectedEraserMode,
    );
  }

  /// Resolves the user-visible note title from persisted note metadata.
  String _resolvedNoteTitle({
    required String fallbackTitle,
    required InkNoteDocument document,
  }) {
    final String? metadataTitle = document.metadata['title'];
    if (metadataTitle == null || metadataTitle.trim().isEmpty) {
      return fallbackTitle;
    }
    return metadataTitle.trim();
  }

  /// Builds the recent-search history list after one submission.
  List<String> _recordSearchQuery(String trimmedQuery) {
    if (trimmedQuery.isEmpty) {
      return state.searchHistory;
    }

    final List<String> nextHistory = <String>[
      trimmedQuery,
      ...state.searchHistory.where((String query) {
        return query.toLowerCase() != trimmedQuery.toLowerCase();
      }),
    ];
    return nextHistory.take(5).toList(growable: false);
  }

  /// Converts one restore snapshot into a short preview string.
  String _previewTextForSnapshot(LibraryNoteRestoreSnapshot snapshot) {
    final int pageCount = snapshot.document.pages.length;
    final int strokeCount = snapshot.document.pages.fold<int>(0, (
      int current,
      InkPage page,
    ) {
      return current + page.strokes.length;
    });
    if (strokeCount == 0) {
      return pageCount == 1
          ? 'Blank page ready for handwriting.'
          : '$pageCount blank pages ready for handwriting.';
    }
    if (strokeCount == 1) {
      return pageCount == 1
          ? '1 committed stroke on 1 page.'
          : '1 committed stroke across $pageCount pages.';
    }
    return '$strokeCount committed strokes across $pageCount pages.';
  }

  /// Generates a deterministic accent color for newly created folders.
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

  /// Returns every descendant folder identifier for one folder subtree.
  Set<String> _descendantFolderIds({
    required String rootFolderId,
    required Map<String, LibraryFolderEntry> foldersById,
  }) {
    final Set<String> descendantIds = <String>{rootFolderId};
    final List<String> pendingFolderIds = <String>[rootFolderId];

    while (pendingFolderIds.isNotEmpty) {
      final String currentFolderId = pendingFolderIds.removeLast();
      for (final LibraryFolderEntry folder in foldersById.values) {
        if (folder.parentFolderId != currentFolderId) {
          continue;
        }
        if (descendantIds.add(folder.id)) {
          pendingFolderIds.add(folder.id);
        }
      }
    }

    return descendantIds;
  }

  /// Returns every note identifier contained in one folder subtree.
  Set<String> _descendantNoteIds({
    required Set<String> folderIds,
    required Map<String, LibraryNoteEntry> notesById,
  }) {
    return notesById.values
        .where((LibraryNoteEntry note) => folderIds.contains(note.folderId))
        .map((LibraryNoteEntry note) => note.id)
        .toSet();
  }
}
