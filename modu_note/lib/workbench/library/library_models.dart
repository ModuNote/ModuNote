import 'package:modu_note/editor_core/domain/entities/ink_brush_style.dart';
import 'package:modu_note/editor_core/domain/entities/ink_eraser_mode.dart';
import 'package:modu_note/editor_core/domain/entities/ink_note_document.dart';
import 'package:modu_note/editor_core/domain/entities/ink_tool.dart';
import 'package:modu_note/workbench/workspace/workspace_session_seed.dart';

/// Metadata key that stores the selected first-page template.
const String libraryNoteTemplateMetadataKey = 'libraryTemplate';

/// Metadata key that stores the selected library cover treatment.
const String libraryNoteCoverMetadataKey = 'libraryCover';

/// Metadata key that stores the collaboration room copied into this note.
const String libraryRemoteSourceRoomIdMetadataKey =
    'remoteCollaborationSourceRoomId';

/// Metadata key that stores the remote document identifier copied locally.
const String libraryRemoteSourceDocumentIdMetadataKey =
    'remoteCollaborationSourceDocumentId';

/// Metadata key that stores the explicit remote persistence action used.
const String libraryRemotePersistenceIntentMetadataKey =
    'remoteCollaborationPersistenceIntent';

/// Metadata key that stores when a remote session was copied locally.
const String libraryRemotePersistedAtMetadataKey =
    'remoteCollaborationPersistedAt';

/// Lifecycle status exposed by the library shell host.
enum LibraryLifecycleStatus {
  /// The library has not booted yet.
  initial,

  /// The library is loading or rescanning Collection storage.
  loading,

  /// The library shell is ready for interaction.
  ready,

  /// The library failed before it could provide an interactive snapshot.
  failure,

  /// The library remains interactive with the last known snapshot after a
  /// recoverable Collection load or save failure.
  stale,
}

/// Dedicated library-shell surfaces available in Phase 2.
enum LibrarySurface {
  /// The default folder and note browser.
  home,

  /// The dedicated quick-access catalog.
  quickAccess,

  /// The dedicated favorites aggregation surface.
  favorites,

  /// The dedicated search-results surface.
  search,

  /// The runtime-local recovery surface.
  trash,

  /// The scoped settings surface.
  settings,
}

/// User-facing labels for library surfaces.
extension LibrarySurfaceLabel on LibrarySurface {
  /// Returns a concise label for the current surface.
  String get label {
    switch (this) {
      case LibrarySurface.home:
        return 'Library';
      case LibrarySurface.quickAccess:
        return 'Quick Access';
      case LibrarySurface.favorites:
        return 'Favorites';
      case LibrarySurface.search:
        return 'Search';
      case LibrarySurface.trash:
        return 'Trash';
      case LibrarySurface.settings:
        return 'Settings';
    }
  }
}

/// Layout mode used by the main library pane.
enum LibraryViewMode {
  /// Renders folders and notes as cards.
  grid,

  /// Renders folders and notes as stacked rows.
  list,
}

/// User-facing labels for library view modes.
extension LibraryViewModeLabel on LibraryViewMode {
  /// Returns a concise label for the current view mode.
  String get label {
    switch (this) {
      case LibraryViewMode.grid:
        return 'Grid';
      case LibraryViewMode.list:
        return 'List';
    }
  }
}

/// Sort order used by the main library pane.
enum LibrarySortOrder {
  /// Sorts library entries by the most recently updated first.
  recentlyEdited,

  /// Sorts library entries alphabetically by title.
  alphabetical,
}

/// User-facing labels for library sort orders.
extension LibrarySortOrderLabel on LibrarySortOrder {
  /// Returns a concise label for the current sort order.
  String get label {
    switch (this) {
      case LibrarySortOrder.recentlyEdited:
        return 'Recent';
      case LibrarySortOrder.alphabetical:
        return 'A-Z';
    }
  }
}

/// Supported search filters for the dedicated search surface.
enum LibrarySearchFilter {
  /// Shows all supported result types together.
  all,

  /// Shows only note matches.
  notes,

  /// Shows only folder matches.
  folders,
}

/// User-facing labels for search filters.
extension LibrarySearchFilterLabel on LibrarySearchFilter {
  /// Returns a concise label for the current search filter.
  String get label {
    switch (this) {
      case LibrarySearchFilter.all:
        return 'All';
      case LibrarySearchFilter.notes:
        return 'Notes';
      case LibrarySearchFilter.folders:
        return 'Folders';
    }
  }
}

/// Explicit user action used when a remote session becomes a local note.
enum LibraryRemoteNotePersistenceIntent {
  /// Save a detached copy but remain in the remote collaboration route.
  saveCopy,

  /// Save a detached copy and hand it to the local editor flow.
  import,
}

/// Stable metadata values for remote persistence actions.
extension LibraryRemoteNotePersistenceIntentMetadata
    on LibraryRemoteNotePersistenceIntent {
  /// Returns the stable persisted metadata value for this action.
  String get metadataValue {
    return switch (this) {
      LibraryRemoteNotePersistenceIntent.saveCopy => 'saveCopy',
      LibraryRemoteNotePersistenceIntent.import => 'import',
    };
  }
}

/// Supported library theme preferences.
enum LibraryThemePreference {
  /// Defers to the host platform brightness.
  system,

  /// Forces the library shell into light mode.
  light,

  /// Forces the library shell into dark mode.
  dark,
}

/// User-facing labels for theme preferences.
extension LibraryThemePreferenceLabel on LibraryThemePreference {
  /// Returns a concise label for the current theme preference.
  String get label {
    switch (this) {
      case LibraryThemePreference.system:
        return 'System';
      case LibraryThemePreference.light:
        return 'Light';
      case LibraryThemePreference.dark:
        return 'Dark';
    }
  }
}

/// Built-in first-page templates available during note creation.
enum LibraryNoteTemplate {
  /// Plain blank paper.
  blank,

  /// Wide ruled paper.
  ruled,

  /// Light graph paper.
  grid,

  /// Light dotted paper.
  dotted,
}

/// User-facing labels and metadata helpers for note templates.
extension LibraryNoteTemplateLabel on LibraryNoteTemplate {
  /// Returns a concise label for the current template.
  String get label {
    switch (this) {
      case LibraryNoteTemplate.blank:
        return 'Blank';
      case LibraryNoteTemplate.ruled:
        return 'Ruled';
      case LibraryNoteTemplate.grid:
        return 'Grid';
      case LibraryNoteTemplate.dotted:
        return 'Dotted';
    }
  }

  /// Returns the stable metadata value written into note documents.
  String get metadataValue {
    return name;
  }
}

/// Resolves a template from persisted note metadata.
LibraryNoteTemplate libraryNoteTemplateFromMetadata(
  Map<String, String> metadata, {
  LibraryNoteTemplate fallback = LibraryNoteTemplate.ruled,
}) {
  final String? storedValue = metadata[libraryNoteTemplateMetadataKey];
  for (final LibraryNoteTemplate template in LibraryNoteTemplate.values) {
    if (template.metadataValue == storedValue) {
      return template;
    }
  }
  return fallback;
}

/// Built-in cover treatments available during note creation.
enum LibraryNoteCover {
  /// Warm sand cover with a paper-like tone.
  sand,

  /// Cool mint cover for study notes.
  mint,

  /// Blue dusk cover for technical notebooks.
  dusk,

  /// Neutral graphite cover for reference notes.
  graphite,
}

/// User-facing labels and palette helpers for note covers.
extension LibraryNoteCoverLabel on LibraryNoteCover {
  /// Returns a concise label for the current cover.
  String get label {
    switch (this) {
      case LibraryNoteCover.sand:
        return 'Sand';
      case LibraryNoteCover.mint:
        return 'Mint';
      case LibraryNoteCover.dusk:
        return 'Dusk';
      case LibraryNoteCover.graphite:
        return 'Graphite';
    }
  }

  /// Returns the stable metadata value written into note documents.
  String get metadataValue {
    return name;
  }

  /// Leading palette color used by library previews.
  int get primaryColorValue {
    switch (this) {
      case LibraryNoteCover.sand:
        return 0xFFF1DEC2;
      case LibraryNoteCover.mint:
        return 0xFFD6F0E1;
      case LibraryNoteCover.dusk:
        return 0xFFDDE5FB;
      case LibraryNoteCover.graphite:
        return 0xFFE2E5EC;
    }
  }

  /// Trailing palette color used by library previews.
  int get secondaryColorValue {
    switch (this) {
      case LibraryNoteCover.sand:
        return 0xFFE0BF85;
      case LibraryNoteCover.mint:
        return 0xFF8EC8AB;
      case LibraryNoteCover.dusk:
        return 0xFF788AC4;
      case LibraryNoteCover.graphite:
        return 0xFF7F8A9A;
    }
  }
}

/// Resolves a cover from persisted note metadata.
LibraryNoteCover libraryNoteCoverFromMetadata(
  Map<String, String> metadata, {
  LibraryNoteCover fallback = LibraryNoteCover.sand,
}) {
  final String? storedValue = metadata[libraryNoteCoverMetadataKey];
  for (final LibraryNoteCover cover in LibraryNoteCover.values) {
    if (cover.metadataValue == storedValue) {
      return cover;
    }
  }
  return fallback;
}

/// Supported mixed-item projection kinds for discovery surfaces.
enum LibraryCollectionItemKind {
  /// A library folder entry.
  folder,

  /// A runtime-local note entry.
  note,
}

/// Typed runtime restore payload stored for one library note.
class LibraryNoteRestoreSnapshot {
  /// Creates a note restore snapshot.
  const LibraryNoteRestoreSnapshot({
    required this.document,
    required this.selectedTool,
    required this.selectedBrushStyle,
    required this.selectedEraserMode,
  });

  /// In-memory document restored when the note is reopened.
  final InkNoteDocument document;

  /// Tool selected when the note last left the editor.
  final InkTool selectedTool;

  /// Brush style selected when the note last left the editor.
  final InkBrushStyle selectedBrushStyle;

  /// Eraser mode selected when the note last left the editor.
  final InkEraserMode selectedEraserMode;

  /// Converts the restore payload into a workspace session seed.
  WorkspaceSessionSeed toWorkspaceSessionSeed() {
    return WorkspaceSessionSeed(
      initialDocument: document,
      initialTool: selectedTool,
      initialBrushStyle: selectedBrushStyle,
      initialEraserMode: selectedEraserMode,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is LibraryNoteRestoreSnapshot &&
        other.document == document &&
        other.selectedTool == selectedTool &&
        other.selectedBrushStyle == selectedBrushStyle &&
        other.selectedEraserMode == selectedEraserMode;
  }

  @override
  int get hashCode {
    return Object.hash(
      document,
      selectedTool,
      selectedBrushStyle,
      selectedEraserMode,
    );
  }
}

/// Typed folder metadata owned by the library shell.
class LibraryFolderEntry {
  /// Creates one folder entry.
  const LibraryFolderEntry({
    required this.id,
    required this.title,
    required this.accentColorValue,
    required this.createdAt,
    required this.updatedAt,
    required this.isFavorite,
    this.parentFolderId,
  });

  /// Stable library identifier for the folder.
  final String id;

  /// Optional parent folder identifier.
  final String? parentFolderId;

  /// User-visible folder title.
  final String title;

  /// Accent color used by library presentation surfaces.
  final int accentColorValue;

  /// Folder creation timestamp.
  final DateTime createdAt;

  /// Latest low-frequency update timestamp for the folder.
  final DateTime updatedAt;

  /// Whether the folder appears in the Favorites aggregation.
  final bool isFavorite;

  /// Creates a modified copy of the folder entry.
  LibraryFolderEntry copyWith({
    String? parentFolderId,
    bool clearParentFolderId = false,
    String? title,
    int? accentColorValue,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? isFavorite,
  }) {
    return LibraryFolderEntry(
      id: id,
      parentFolderId: clearParentFolderId
          ? null
          : parentFolderId ?? this.parentFolderId,
      title: title ?? this.title,
      accentColorValue: accentColorValue ?? this.accentColorValue,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isFavorite: isFavorite ?? this.isFavorite,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is LibraryFolderEntry &&
        other.id == id &&
        other.parentFolderId == parentFolderId &&
        other.title == title &&
        other.accentColorValue == accentColorValue &&
        other.createdAt == createdAt &&
        other.updatedAt == updatedAt &&
        other.isFavorite == isFavorite;
  }

  @override
  int get hashCode {
    return Object.hash(
      id,
      parentFolderId,
      title,
      accentColorValue,
      createdAt,
      updatedAt,
      isFavorite,
    );
  }
}

/// Typed note metadata owned by the library shell.
class LibraryNoteEntry {
  /// Creates one note entry.
  const LibraryNoteEntry({
    required this.id,
    required this.title,
    required this.previewText,
    required this.createdAt,
    required this.updatedAt,
    required this.isPinned,
    required this.template,
    required this.cover,
    required this.restoreSnapshot,
    this.folderId,
    this.lastOpenedAt,
  });

  /// Stable library identifier for the note.
  final String id;

  /// Optional parent folder identifier.
  final String? folderId;

  /// User-visible note title.
  final String title;

  /// Concise summary text used by search and non-minimal note surfaces.
  final String previewText;

  /// Note creation timestamp.
  final DateTime createdAt;

  /// Latest document-save timestamp observed by the library shell.
  final DateTime updatedAt;

  /// Latest note-open timestamp used for recent ordering.
  final DateTime? lastOpenedAt;

  /// Whether the note appears in the Favorites aggregation.
  final bool isPinned;

  /// Built-in template applied to the first note surface.
  final LibraryNoteTemplate template;

  /// Cover metadata used by library previews.
  final LibraryNoteCover cover;

  /// Runtime-local restore payload for the note.
  final LibraryNoteRestoreSnapshot restoreSnapshot;

  /// Effective recent-activity timestamp for quick-access projections.
  DateTime get recentActivityAt {
    return lastOpenedAt ?? updatedAt;
  }

  /// Creates a modified copy of the note entry.
  LibraryNoteEntry copyWith({
    String? folderId,
    bool clearFolderId = false,
    String? title,
    String? previewText,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? lastOpenedAt,
    bool clearLastOpenedAt = false,
    bool? isPinned,
    LibraryNoteTemplate? template,
    LibraryNoteCover? cover,
    LibraryNoteRestoreSnapshot? restoreSnapshot,
  }) {
    return LibraryNoteEntry(
      id: id,
      folderId: clearFolderId ? null : folderId ?? this.folderId,
      title: title ?? this.title,
      previewText: previewText ?? this.previewText,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      lastOpenedAt: clearLastOpenedAt
          ? null
          : lastOpenedAt ?? this.lastOpenedAt,
      isPinned: isPinned ?? this.isPinned,
      template: template ?? this.template,
      cover: cover ?? this.cover,
      restoreSnapshot: restoreSnapshot ?? this.restoreSnapshot,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is LibraryNoteEntry &&
        other.id == id &&
        other.folderId == folderId &&
        other.title == title &&
        other.previewText == previewText &&
        other.createdAt == createdAt &&
        other.updatedAt == updatedAt &&
        other.lastOpenedAt == lastOpenedAt &&
        other.isPinned == isPinned &&
        other.template == template &&
        other.cover == cover &&
        other.restoreSnapshot == restoreSnapshot;
  }

  @override
  int get hashCode {
    return Object.hash(
      id,
      folderId,
      title,
      previewText,
      createdAt,
      updatedAt,
      lastOpenedAt,
      isPinned,
      template,
      cover,
      restoreSnapshot,
    );
  }
}

/// Scoped stylus defaults owned by the library settings surface.
class LibraryStylusPreferences {
  /// Creates the stylus preference snapshot.
  const LibraryStylusPreferences({
    required this.defaultBrushColorValue,
    required this.defaultBrushSize,
    required this.defaultEraserMode,
  });

  /// Baseline stylus defaults used by the first library shell launch.
  const LibraryStylusPreferences.initial()
    : defaultBrushColorValue = 0xFF1F5C4F,
      defaultBrushSize = 3.25,
      defaultEraserMode = InkEraserMode.segment;

  /// Preferred default brush color for new notes.
  final int defaultBrushColorValue;

  /// Preferred default brush thickness for new notes.
  final double defaultBrushSize;

  /// Preferred default eraser mode for new notes.
  final InkEraserMode defaultEraserMode;

  /// Creates a modified copy of the stylus defaults.
  LibraryStylusPreferences copyWith({
    int? defaultBrushColorValue,
    double? defaultBrushSize,
    InkEraserMode? defaultEraserMode,
  }) {
    return LibraryStylusPreferences(
      defaultBrushColorValue:
          defaultBrushColorValue ?? this.defaultBrushColorValue,
      defaultBrushSize: defaultBrushSize ?? this.defaultBrushSize,
      defaultEraserMode: defaultEraserMode ?? this.defaultEraserMode,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is LibraryStylusPreferences &&
        other.defaultBrushColorValue == defaultBrushColorValue &&
        other.defaultBrushSize == defaultBrushSize &&
        other.defaultEraserMode == defaultEraserMode;
  }

  @override
  int get hashCode {
    return Object.hash(
      defaultBrushColorValue,
      defaultBrushSize,
      defaultEraserMode,
    );
  }
}

/// Library-adjacent settings supported by the Phase 2 surface.
class LibrarySettings {
  /// Creates the settings snapshot.
  const LibrarySettings({
    required this.themePreference,
    required this.defaultTemplate,
    required this.stylusPreferences,
  });

  /// Creates the default settings snapshot for the library shell.
  const LibrarySettings.initial()
    : themePreference = LibraryThemePreference.system,
      defaultTemplate = LibraryNoteTemplate.ruled,
      stylusPreferences = const LibraryStylusPreferences.initial();

  /// Selected theme mode for the library shell.
  final LibraryThemePreference themePreference;

  /// Default template preselected by richer note-creation flows.
  final LibraryNoteTemplate defaultTemplate;

  /// Stylus defaults applied to newly created note sessions.
  final LibraryStylusPreferences stylusPreferences;

  /// Creates a modified copy of the settings snapshot.
  LibrarySettings copyWith({
    LibraryThemePreference? themePreference,
    LibraryNoteTemplate? defaultTemplate,
    LibraryStylusPreferences? stylusPreferences,
  }) {
    return LibrarySettings(
      themePreference: themePreference ?? this.themePreference,
      defaultTemplate: defaultTemplate ?? this.defaultTemplate,
      stylusPreferences: stylusPreferences ?? this.stylusPreferences,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is LibrarySettings &&
        other.themePreference == themePreference &&
        other.defaultTemplate == defaultTemplate &&
        other.stylusPreferences == stylusPreferences;
  }

  @override
  int get hashCode {
    return Object.hash(themePreference, defaultTemplate, stylusPreferences);
  }
}

/// Shared mixed-item projection consumed by discovery and recovery surfaces.
class LibraryCollectionEntry {
  /// Creates a shared collection entry.
  const LibraryCollectionEntry({
    required this.id,
    required this.kind,
    required this.title,
    required this.updatedAt,
    required this.isFavorite,
    this.previewText,
    this.itemCount,
    this.accentColorValue,
    this.cover,
    this.template,
    this.parentFolderTitle,
  });

  /// Creates a mixed-item projection from a folder entry.
  factory LibraryCollectionEntry.folder({
    required LibraryFolderEntry folder,
    required int itemCount,
    String? parentFolderTitle,
  }) {
    return LibraryCollectionEntry(
      id: folder.id,
      kind: LibraryCollectionItemKind.folder,
      title: folder.title,
      updatedAt: folder.updatedAt,
      isFavorite: folder.isFavorite,
      itemCount: itemCount,
      accentColorValue: folder.accentColorValue,
      parentFolderTitle: parentFolderTitle,
    );
  }

  /// Creates a mixed-item projection from a note entry.
  factory LibraryCollectionEntry.note({
    required LibraryNoteEntry note,
    String? parentFolderTitle,
  }) {
    return LibraryCollectionEntry(
      id: note.id,
      kind: LibraryCollectionItemKind.note,
      title: note.title,
      updatedAt: note.updatedAt,
      isFavorite: note.isPinned,
      previewText: note.previewText,
      cover: note.cover,
      template: note.template,
      parentFolderTitle: parentFolderTitle,
    );
  }

  /// Stable runtime identifier of the projected item.
  final String id;

  /// Mixed-item projection kind.
  final LibraryCollectionItemKind kind;

  /// User-visible title.
  final String title;

  /// Latest user-visible update timestamp.
  final DateTime updatedAt;

  /// Whether the entry is currently favorited.
  final bool isFavorite;

  /// Optional note preview text.
  final String? previewText;

  /// Optional direct item count for folders.
  final int? itemCount;

  /// Optional accent color for folders.
  final int? accentColorValue;

  /// Optional note cover metadata.
  final LibraryNoteCover? cover;

  /// Optional note template metadata.
  final LibraryNoteTemplate? template;

  /// Optional parent-folder title used by search and mixed listings.
  final String? parentFolderTitle;

  /// Returns whether the projection represents a folder.
  bool get isFolder {
    return kind == LibraryCollectionItemKind.folder;
  }

  /// Returns whether the projection represents a note.
  bool get isNote {
    return kind == LibraryCollectionItemKind.note;
  }

  @override
  bool operator ==(Object other) {
    return other is LibraryCollectionEntry &&
        other.id == id &&
        other.kind == kind &&
        other.title == title &&
        other.updatedAt == updatedAt &&
        other.isFavorite == isFavorite &&
        other.previewText == previewText &&
        other.itemCount == itemCount &&
        other.accentColorValue == accentColorValue &&
        other.cover == cover &&
        other.template == template &&
        other.parentFolderTitle == parentFolderTitle;
  }

  @override
  int get hashCode {
    return Object.hash(
      id,
      kind,
      title,
      updatedAt,
      isFavorite,
      previewText,
      itemCount,
      accentColorValue,
      cover,
      template,
      parentFolderTitle,
    );
  }
}

/// Shared grouped collection consumed by Favorites, Search, and Trash.
class LibraryCollectionSection {
  /// Creates a grouped section for one mixed-item surface.
  const LibraryCollectionSection({
    required this.id,
    required this.title,
    required this.items,
  });

  /// Stable section identifier used by tests and widgets.
  final String id;

  /// User-visible title of the section.
  final String title;

  /// Entries rendered in the section.
  final List<LibraryCollectionEntry> items;

  @override
  bool operator ==(Object other) {
    return other is LibraryCollectionSection &&
        other.id == id &&
        other.title == title &&
        _listEquals<LibraryCollectionEntry>(other.items, items);
  }

  @override
  int get hashCode {
    return Object.hash(id, title, Object.hashAll(items));
  }
}

/// One one-shot navigation request emitted by the library shell.
class LibraryNavigationRequest {
  /// Creates a one-shot navigation request.
  const LibraryNavigationRequest({
    required this.noteId,
    required this.sequence,
  });

  /// Note identifier that should be opened in the editor.
  final String noteId;

  /// Monotonic sequence used by `BlocListener`.
  final int sequence;

  @override
  bool operator ==(Object other) {
    return other is LibraryNavigationRequest &&
        other.noteId == noteId &&
        other.sequence == sequence;
  }

  @override
  int get hashCode {
    return Object.hash(noteId, sequence);
  }
}

/// One-shot acknowledgement emitted after a note snapshot save completes.
class LibraryNoteSnapshotSaveAcknowledgement {
  /// Creates a one-shot snapshot-save acknowledgement.
  const LibraryNoteSnapshotSaveAcknowledgement({
    required this.noteId,
    required this.sequence,
  });

  /// Note identifier whose restore payload was committed.
  final String noteId;

  /// Monotonic acknowledgement sequence consumed by `BlocListener`.
  final int sequence;

  @override
  bool operator ==(Object other) {
    return other is LibraryNoteSnapshotSaveAcknowledgement &&
        other.noteId == noteId &&
        other.sequence == sequence;
  }

  @override
  int get hashCode {
    return Object.hash(noteId, sequence);
  }
}

/// Result status for one explicit remote session persistence request.
enum LibraryRemotePersistenceStatus {
  /// The remote session was copied into the local library.
  success,

  /// The remote session could not be copied into the local library.
  failure,
}

/// One-shot result emitted after a remote Save copy or Import request.
class LibraryRemotePersistenceResult {
  /// Creates a one-shot remote persistence result.
  const LibraryRemotePersistenceResult({
    required this.requestId,
    required this.intent,
    required this.sourceRoomId,
    required this.status,
    this.noteId,
    this.message,
  });

  /// UI-generated request identifier used to match stale results.
  final int requestId;

  /// Explicit remote persistence action requested by the user.
  final LibraryRemoteNotePersistenceIntent intent;

  /// Collaboration room that produced the copied document.
  final String sourceRoomId;

  /// Whether persistence succeeded or failed.
  final LibraryRemotePersistenceStatus status;

  /// Created local note identifier when persistence succeeded.
  final String? noteId;

  /// Optional user-facing or diagnostic message.
  final String? message;

  @override
  bool operator ==(Object other) {
    return other is LibraryRemotePersistenceResult &&
        other.requestId == requestId &&
        other.intent == intent &&
        other.sourceRoomId == sourceRoomId &&
        other.status == status &&
        other.noteId == noteId &&
        other.message == message;
  }

  @override
  int get hashCode {
    return Object.hash(
      requestId,
      intent,
      sourceRoomId,
      status,
      noteId,
      message,
    );
  }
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
