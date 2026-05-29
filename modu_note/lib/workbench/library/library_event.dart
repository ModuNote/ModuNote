import 'package:modu_note/editor_core/domain/entities/ink_eraser_mode.dart';
import 'package:modu_note/workbench/library/library_models.dart';

/// Base type for one explicit library shell event.
sealed class LibraryEvent {
  /// Creates one library shell event.
  const LibraryEvent();
}

/// Requests boot of the runtime-local library shell state.
final class LibraryStarted extends LibraryEvent {
  /// Creates a library startup event.
  const LibraryStarted();
}

/// Requests a fresh Collection snapshot from durable storage.
final class LibraryCollectionRescanRequested extends LibraryEvent {
  /// Creates a Collection rescan event.
  const LibraryCollectionRescanRequested();
}

/// Requests navigation back to the root library container.
final class LibraryRootRequested extends LibraryEvent {
  /// Creates a root-navigation event.
  const LibraryRootRequested();
}

/// Requests that the shell switch to a dedicated library surface.
final class LibrarySurfaceChanged extends LibraryEvent {
  /// Creates a library-surface change event.
  const LibrarySurfaceChanged({required this.surface});

  /// Next surface selected by the user.
  final LibrarySurface surface;
}

/// Requests navigation into a concrete folder.
final class LibraryFolderOpened extends LibraryEvent {
  /// Creates a folder-open event.
  const LibraryFolderOpened({required this.folderId});

  /// Folder identifier selected by the user.
  final String folderId;
}

/// Requests a main-pane view mode change.
final class LibraryViewModeChanged extends LibraryEvent {
  /// Creates a view-mode change event.
  const LibraryViewModeChanged({required this.viewMode});

  /// Next view mode to publish.
  final LibraryViewMode viewMode;
}

/// Requests a main-pane sort-order change.
final class LibrarySortOrderChanged extends LibraryEvent {
  /// Creates a sort-order change event.
  const LibrarySortOrderChanged({required this.sortOrder});

  /// Next sort order to publish.
  final LibrarySortOrder sortOrder;
}

/// Requests a dedicated search query submission.
final class LibrarySearchSubmitted extends LibraryEvent {
  /// Creates a search submission event.
  const LibrarySearchSubmitted({required this.query});

  /// Submitted search string.
  final String query;
}

/// Requests clearing the submitted search query.
final class LibrarySearchCleared extends LibraryEvent {
  /// Creates a search-clear event.
  const LibrarySearchCleared();
}

/// Requests changing the active search filter.
final class LibrarySearchFilterChanged extends LibraryEvent {
  /// Creates a search-filter change event.
  const LibrarySearchFilterChanged({required this.filter});

  /// Next type filter to apply to search results.
  final LibrarySearchFilter filter;
}

/// Requests creation of a new folder in the current container.
final class LibraryFolderCreatedRequested extends LibraryEvent {
  /// Creates a folder-creation request.
  const LibraryFolderCreatedRequested({required this.title});

  /// User-visible title for the new folder.
  final String title;
}

/// Requests creation of a new blank note in the current container.
final class LibraryBlankNoteCreatedRequested extends LibraryEvent {
  /// Creates a blank-note creation request.
  const LibraryBlankNoteCreatedRequested();
}

/// Requests creation of a templated note in the current container.
final class LibraryCustomNoteCreatedRequested extends LibraryEvent {
  /// Creates a templated-note creation request.
  const LibraryCustomNoteCreatedRequested({required this.template, this.cover});

  /// Selected first-page template for the new note.
  final LibraryNoteTemplate template;

  /// Optional cover explicitly chosen by the user.
  final LibraryNoteCover? cover;
}

/// Requests saving a remote collaboration document as a detached local note.
final class LibraryRemoteNotePersisted extends LibraryEvent {
  /// Creates a remote-note persistence event.
  const LibraryRemoteNotePersisted({
    required this.requestId,
    required this.restoreSnapshot,
    required this.sourceRoomId,
    required this.intent,
  });

  /// UI-generated request identifier used to match stale results.
  final int requestId;

  /// Session-local restore snapshot copied from the remote workspace.
  final LibraryNoteRestoreSnapshot restoreSnapshot;

  /// Collaboration room that produced the copied document.
  final String sourceRoomId;

  /// Explicit user action that authorized local persistence.
  final LibraryRemoteNotePersistenceIntent intent;
}

/// Marks the latest remote persistence result as consumed by the UI.
final class LibraryRemotePersistenceResultConsumed extends LibraryEvent {
  /// Creates a remote-persistence-result-consumed event.
  const LibraryRemotePersistenceResultConsumed({required this.requestId});

  /// Request identifier that was already handled by the UI.
  final int requestId;
}

/// Requests that an existing note be opened in the editor.
final class LibraryNoteOpened extends LibraryEvent {
  /// Creates a note-open event.
  const LibraryNoteOpened({required this.noteId});

  /// Note identifier selected by the user.
  final String noteId;
}

/// Requests toggling favorite membership for one folder.
final class LibraryFolderFavoriteToggled extends LibraryEvent {
  /// Creates a folder-favorite toggle event.
  const LibraryFolderFavoriteToggled({required this.folderId});

  /// Folder identifier whose favorite membership should flip.
  final String folderId;
}

/// Requests toggling favorite membership for one note.
final class LibraryNoteFavoriteToggled extends LibraryEvent {
  /// Creates a note-favorite toggle event.
  const LibraryNoteFavoriteToggled({required this.noteId});

  /// Note identifier whose favorite membership should flip.
  final String noteId;
}

/// Requests moving a folder subtree into runtime-local trash.
final class LibraryFolderMovedToTrashRequested extends LibraryEvent {
  /// Creates a folder-trash request.
  const LibraryFolderMovedToTrashRequested({required this.folderId});

  /// Folder identifier that should move into trash.
  final String folderId;
}

/// Requests moving a single note into runtime-local trash.
final class LibraryNoteMovedToTrashRequested extends LibraryEvent {
  /// Creates a note-trash request.
  const LibraryNoteMovedToTrashRequested({required this.noteId});

  /// Note identifier that should move into trash.
  final String noteId;
}

/// Requests restoring a folder subtree from runtime-local trash.
final class LibraryFolderRestoreRequested extends LibraryEvent {
  /// Creates a folder-restore request.
  const LibraryFolderRestoreRequested({required this.folderId});

  /// Folder identifier that should be restored.
  final String folderId;
}

/// Requests restoring a single note from runtime-local trash.
final class LibraryNoteRestoreRequested extends LibraryEvent {
  /// Creates a note-restore request.
  const LibraryNoteRestoreRequested({required this.noteId});

  /// Note identifier that should be restored.
  final String noteId;
}

/// Requests permanently deleting a folder subtree from runtime-local trash.
final class LibraryFolderPermanentDeleteRequested extends LibraryEvent {
  /// Creates a folder-permanent-delete request.
  const LibraryFolderPermanentDeleteRequested({required this.folderId});

  /// Folder identifier that should be deleted permanently.
  final String folderId;
}

/// Requests permanently deleting a single note from runtime-local trash.
final class LibraryNotePermanentDeleteRequested extends LibraryEvent {
  /// Creates a note-permanent-delete request.
  const LibraryNotePermanentDeleteRequested({required this.noteId});

  /// Note identifier that should be deleted permanently.
  final String noteId;
}

/// Requests permanently deleting every runtime-local trash item.
final class LibraryTrashEmptiedRequested extends LibraryEvent {
  /// Creates an empty-trash request.
  const LibraryTrashEmptiedRequested();
}

/// Requests a theme preference update from the settings surface.
final class LibraryThemePreferenceChanged extends LibraryEvent {
  /// Creates a theme-preference change event.
  const LibraryThemePreferenceChanged({required this.themePreference});

  /// Next theme preference selected by the user.
  final LibraryThemePreference themePreference;
}

/// Requests a default-template update from the settings surface.
final class LibraryDefaultTemplateChanged extends LibraryEvent {
  /// Creates a default-template change event.
  const LibraryDefaultTemplateChanged({required this.template});

  /// Next default template selected by the user.
  final LibraryNoteTemplate template;
}

/// Requests a stylus color update from the settings surface.
final class LibraryStylusColorChanged extends LibraryEvent {
  /// Creates a stylus-color change event.
  const LibraryStylusColorChanged({required this.colorValue});

  /// Preferred default brush color for newly created notes.
  final int colorValue;
}

/// Requests a stylus thickness update from the settings surface.
final class LibraryStylusSizeChanged extends LibraryEvent {
  /// Creates a stylus-size change event.
  const LibraryStylusSizeChanged({required this.size});

  /// Preferred default brush size for newly created notes.
  final double size;
}

/// Requests an eraser-mode update from the settings surface.
final class LibraryStylusEraserModeChanged extends LibraryEvent {
  /// Creates a stylus-eraser-mode change event.
  const LibraryStylusEraserModeChanged({required this.eraserMode});

  /// Preferred default eraser mode for newly created notes.
  final InkEraserMode eraserMode;
}

/// Requests a note-title update without completing an editor-exit save.
final class LibraryNoteTitleChanged extends LibraryEvent {
  /// Creates a note-title change event.
  const LibraryNoteTitleChanged({required this.noteId, required this.title});

  /// Note identifier whose user-visible title changed.
  final String noteId;

  /// Next user-visible title requested by the editor.
  final String title;
}

/// Saves the latest restore snapshot after returning from the editor.
final class LibraryNoteSnapshotSaved extends LibraryEvent {
  /// Creates a note-snapshot save event.
  const LibraryNoteSnapshotSaved({
    required this.noteId,
    required this.restoreSnapshot,
  });

  /// Note identifier whose restore payload changed.
  final String noteId;

  /// Latest runtime-local restore payload.
  final LibraryNoteRestoreSnapshot restoreSnapshot;
}

/// Marks the latest navigation request as consumed by the UI.
final class LibraryNavigationRequestConsumed extends LibraryEvent {
  /// Creates a navigation-consumed event.
  const LibraryNavigationRequestConsumed({required this.sequence});

  /// Request sequence that was already handled by the UI.
  final int sequence;
}

/// Marks the latest snapshot-save acknowledgement as consumed by the UI.
final class LibraryNoteSnapshotSaveAcknowledgementConsumed
    extends LibraryEvent {
  /// Creates a snapshot-save-acknowledgement-consumed event.
  const LibraryNoteSnapshotSaveAcknowledgementConsumed({
    required this.sequence,
  });

  /// Acknowledgement sequence that was already handled by the UI.
  final int sequence;
}
