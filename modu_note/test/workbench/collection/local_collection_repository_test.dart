import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/editor_core/domain/entities/ink_brush_style.dart';
import 'package:modu_note/editor_core/domain/entities/ink_eraser_mode.dart';
import 'package:modu_note/editor_core/domain/entities/ink_note_document.dart';
import 'package:modu_note/editor_core/domain/entities/ink_tool.dart';
import 'package:modu_note/workbench/collection/collection_codec.dart';
import 'package:modu_note/workbench/collection/collection_models.dart';
import 'package:modu_note/workbench/collection/collection_repository.dart';
import 'package:modu_note/workbench/collection/local_collection_repository.dart';
import 'package:modu_note/workbench/library/library_models.dart';
import 'package:modu_note/workbench/library/library_state.dart';

void main() {
  group('LocalCollectionRepository', () {
    late Directory root;
    late DateTime now;

    setUp(() {
      root = Directory.systemTemp.createTempSync('modu_note_repository_test_');
      now = DateTime.utc(2026, 4, 16, 9);
    });

    tearDown(() {
      if (root.existsSync()) {
        root.deleteSync(recursive: true);
      }
    });

    test('creates metadata and opens an empty Collection', () async {
      final LocalCollectionRepository repository = LocalCollectionRepository(
        root: root,
        now: () => now,
      );

      final CollectionSnapshot snapshot = await repository.loadSnapshot();

      expect(snapshot.foldersById, isEmpty);
      expect(snapshot.notesById, isEmpty);
      expect(
        File('${root.path}/.modu_note/collection.json').existsSync(),
        isTrue,
      );
      expect(
        File('${root.path}/.modu_note/manifest.json').existsSync(),
        isTrue,
      );
    });

    test(
      'persists folders, notes, favorites, and settings across reload',
      () async {
        final LocalCollectionRepository repository = LocalCollectionRepository(
          root: root,
          now: () => now,
        );
        final LibraryFolderEntry folder = _folder(
          id: 'folder-1',
          title: 'Courses',
        );
        final LibraryNoteEntry note = _note(
          id: 'note-1',
          folderId: folder.id,
          title: 'Algorithms',
          isPinned: true,
        );
        final LibraryState state = _state(
          foldersById: <String, LibraryFolderEntry>{folder.id: folder},
          notesById: <String, LibraryNoteEntry>{note.id: note},
          settings: const LibrarySettings.initial().copyWith(
            defaultTemplate: LibraryNoteTemplate.dotted,
            stylusPreferences: const LibraryStylusPreferences.initial()
                .copyWith(defaultEraserMode: InkEraserMode.stroke),
          ),
        );

        await repository.saveLibraryState(state);
        final LocalCollectionRepository reloadedRepository =
            LocalCollectionRepository(root: root, now: () => now);
        final CollectionSnapshot snapshot = await reloadedRepository
            .loadSnapshot();

        expect(
          File('${root.path}/Courses/Algorithms.mnote').existsSync(),
          isTrue,
        );
        expect(snapshot.foldersById.values.single.title, 'Courses');
        expect(snapshot.notesById.values.single.title, 'Algorithms');
        expect(snapshot.notesById.values.single.isPinned, isTrue);
        expect(snapshot.settings.defaultTemplate, LibraryNoteTemplate.dotted);
        expect(
          snapshot.settings.stylusPreferences.defaultEraserMode,
          InkEraserMode.stroke,
        );
      },
    );

    test(
      'rescans externally moved note files from the real directory tree',
      () async {
        final LocalCollectionRepository repository = LocalCollectionRepository(
          root: root,
          now: () => now,
        );
        final LibraryFolderEntry folder = _folder(
          id: 'folder-1',
          title: 'Courses',
        );
        final LibraryNoteEntry note = _note(
          id: 'note-1',
          folderId: folder.id,
          title: 'Algorithms',
        );
        await repository.saveLibraryState(
          _state(
            foldersById: <String, LibraryFolderEntry>{folder.id: folder},
            notesById: <String, LibraryNoteEntry>{note.id: note},
          ),
        );
        Directory('${root.path}/Courses').renameSync('${root.path}/Moved');

        final CollectionSnapshot snapshot = await repository.loadSnapshot();
        final LibraryNoteEntry movedNote = snapshot.notesById.values.single;
        final LibraryFolderEntry movedFolder =
            snapshot.foldersById[movedNote.folderId]!;

        expect(movedNote.id, 'note-1');
        expect(movedFolder.title, 'Moved');
      },
    );

    test(
      'skips malformed note files and emits a redacted diagnostic',
      () async {
        final LocalCollectionRepository repository = LocalCollectionRepository(
          root: root,
          now: () => now,
        );
        File('${root.path}/broken.mnote').writeAsStringSync('not-json');

        final CollectionSnapshot snapshot = await repository.loadSnapshot();

        expect(snapshot.notesById, isEmpty);
        expect(
          snapshot.diagnostics.map((CollectionDiagnostic diagnostic) {
            return diagnostic.code;
          }),
          contains('malformed-note-skipped'),
        );
        expect(snapshot.diagnostics.single.relativePath, 'broken.mnote');
      },
    );

    test(
      'permanently deletes stale note files known by the manifest',
      () async {
        final LocalCollectionRepository repository = LocalCollectionRepository(
          root: root,
          now: () => now,
        );
        final LibraryNoteEntry note = _note(id: 'note-1', title: 'Algorithms');

        await repository.saveLibraryState(
          _state(notesById: <String, LibraryNoteEntry>{note.id: note}),
        );
        await repository.saveLibraryState(_state());

        expect(File('${root.path}/Algorithms.mnote').existsSync(), isFalse);
        expect((await repository.loadSnapshot()).notesById, isEmpty);
      },
    );

    test('reports missing attachments without blocking note scans', () async {
      final LocalCollectionRepository repository = LocalCollectionRepository(
        root: root,
        now: () => now,
      );
      final LibraryNoteEntry note = _note(id: 'note-1', title: 'Lecture');
      final CollectionNoteFile noteFile = CollectionNoteFile(
        metadata: CollectionNoteMetadata(
          noteId: note.id,
          title: note.title,
          createdAt: note.createdAt,
          updatedAt: note.updatedAt,
          lastOpenedAt: note.lastOpenedAt,
          template: note.template.metadataValue,
          cover: note.cover.metadataValue,
          previewText: note.previewText,
        ),
        documentPayload: note.restoreSnapshot.document.toJson(),
        restorePayload: _restorePayload(note.restoreSnapshot),
        assetReferences: const <CollectionAttachmentReference>[
          CollectionAttachmentReference(
            assetId: 'asset-1',
            relativePath: '_attachments/application/missing.pdf',
            mimeType: 'application/pdf',
            byteSize: 12,
          ),
        ],
      );
      File('${root.path}/Lecture.mnote').writeAsStringSync(
        jsonEncode(const CollectionCodec().encodeNoteFile(noteFile)),
      );

      final CollectionSnapshot snapshot = await repository.loadSnapshot();

      expect(snapshot.notesById, contains('note-1'));
      expect(
        snapshot.diagnostics.map((CollectionDiagnostic diagnostic) {
          return diagnostic.code;
        }),
        contains('missing-attachment'),
      );
    });

    test('surfaces duplicate note IDs as recoverable diagnostics', () async {
      final LocalCollectionRepository repository = LocalCollectionRepository(
        root: root,
        now: () => now,
      );
      final LibraryNoteEntry note = _note(id: 'note-1', title: 'Algorithms');
      await repository.saveLibraryState(
        _state(notesById: <String, LibraryNoteEntry>{note.id: note}),
      );
      File(
        '${root.path}/Algorithms.mnote',
      ).copySync('${root.path}/Duplicate.mnote');

      final CollectionSnapshot snapshot = await repository.loadSnapshot();

      expect(snapshot.notesById.length, 1);
      expect(
        snapshot.diagnostics.map((CollectionDiagnostic diagnostic) {
          return diagnostic.code;
        }),
        contains('duplicate-note-id'),
      );
    });

    test(
      'persists trash and restore state across repository reloads',
      () async {
        final LocalCollectionRepository repository = LocalCollectionRepository(
          root: root,
          now: () => now,
        );
        final LibraryNoteEntry note = _note(id: 'note-1', title: 'Algorithms');
        final LibraryState liveState = _state(
          notesById: <String, LibraryNoteEntry>{note.id: note},
        );
        await repository.saveLibraryState(liveState);
        await repository.saveLibraryState(
          liveState.copyWith(trashedNoteIds: <String>{note.id}),
        );

        CollectionSnapshot snapshot = await LocalCollectionRepository(
          root: root,
          now: () => now,
        ).loadSnapshot();
        expect(snapshot.trashedNoteIds, <String>{note.id});

        await repository.saveLibraryState(
          snapshot.toLibraryState().copyWith(trashedNoteIds: <String>{}),
        );
        snapshot = await LocalCollectionRepository(
          root: root,
          now: () => now,
        ).loadSnapshot();
        expect(snapshot.trashedNoteIds, isEmpty);
      },
    );

    test(
      'rejects stale repository snapshots from older durable epochs',
      () async {
        final LocalCollectionRepository repository = LocalCollectionRepository(
          root: root,
          now: () => now,
        );
        final LibraryNoteEntry note = _note(id: 'note-1', title: 'Algorithms');
        final CollectionSnapshot initialSnapshot = await repository
            .loadSnapshot();
        await repository.saveLibraryState(
          initialSnapshot.toLibraryState().copyWith(
            notesById: <String, LibraryNoteEntry>{note.id: note},
          ),
        );

        await expectLater(
          repository.saveLibraryState(
            initialSnapshot.toLibraryState().copyWith(
              notesById: <String, LibraryNoteEntry>{},
            ),
          ),
          throwsA(
            isA<CollectionRepositoryException>().having(
              (CollectionRepositoryException error) => error.code,
              'code',
              'stale-snapshot',
            ),
          ),
        );
      },
    );
  });
}

/// Builds a ready library state for repository tests.
LibraryState _state({
  Map<String, LibraryFolderEntry> foldersById =
      const <String, LibraryFolderEntry>{},
  Map<String, LibraryNoteEntry> notesById = const <String, LibraryNoteEntry>{},
  Set<String> trashedFolderIds = const <String>{},
  Set<String> trashedNoteIds = const <String>{},
  LibrarySettings settings = const LibrarySettings.initial(),
}) {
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
  );
}

/// Builds a folder entry for repository tests.
LibraryFolderEntry _folder({required String id, required String title}) {
  final DateTime timestamp = DateTime.utc(2026, 4, 16, 9);
  return LibraryFolderEntry(
    id: id,
    title: title,
    accentColorValue: 0xFF2F6B5F,
    createdAt: timestamp,
    updatedAt: timestamp,
    isFavorite: true,
  );
}

/// Builds a note entry with a matching restore snapshot.
LibraryNoteEntry _note({
  required String id,
  required String title,
  String? folderId,
  bool isPinned = false,
}) {
  final DateTime timestamp = DateTime.utc(2026, 4, 16, 9);
  final LibraryNoteRestoreSnapshot restoreSnapshot = _restoreSnapshot(
    noteId: id,
    title: title,
  );
  return LibraryNoteEntry(
    id: id,
    folderId: folderId,
    title: title,
    previewText: 'Blank page ready for handwriting.',
    createdAt: timestamp,
    updatedAt: timestamp,
    lastOpenedAt: timestamp,
    isPinned: isPinned,
    template: LibraryNoteTemplate.grid,
    cover: LibraryNoteCover.dusk,
    restoreSnapshot: restoreSnapshot,
  );
}

/// Builds a restore snapshot that can round-trip through `.mnote`.
LibraryNoteRestoreSnapshot _restoreSnapshot({
  required String noteId,
  required String title,
}) {
  final InkNoteDocument document =
      InkNoteDocument.empty(
        documentId: 'doc-$noteId',
        firstPageId: 'page-$noteId',
      ).replaceMetadata(<String, String>{
        'title': title,
        libraryNoteTemplateMetadataKey: LibraryNoteTemplate.grid.metadataValue,
        libraryNoteCoverMetadataKey: LibraryNoteCover.dusk.metadataValue,
      });
  return LibraryNoteRestoreSnapshot(
    document: document,
    selectedTool: InkTool.pen,
    selectedBrushStyle: const InkBrushStyle.pen(),
    selectedEraserMode: InkEraserMode.segment,
  );
}

/// Converts editor restore UI state into the `.mnote` restore section.
CollectionJsonMap _restorePayload(LibraryNoteRestoreSnapshot snapshot) {
  return <String, Object?>{
    'selectedTool': snapshot.selectedTool.toJsonValue(),
    'selectedBrushStyle': snapshot.selectedBrushStyle.toJson(),
    'selectedEraserMode': snapshot.selectedEraserMode.toJsonValue(),
  };
}
