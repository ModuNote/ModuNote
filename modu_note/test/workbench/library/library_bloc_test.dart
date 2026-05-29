import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/editor_core/domain/entities/ink_eraser_mode.dart';
import 'package:modu_note/workbench/library/library_bloc.dart';
import 'package:modu_note/workbench/library/library_event.dart';
import 'package:modu_note/workbench/library/library_models.dart';

/// Drains asynchronous bloc microtasks for library tests.
Future<void> _drainLibraryBlocQueue() async {
  for (int index = 0; index < 6; index += 1) {
    await Future<void>.delayed(Duration.zero);
  }
}

/// Verifies library boot, discovery, recovery, settings, and creation flows.
void main() {
  LibraryBloc buildBloc() {
    return LibraryBloc(
      now: () => DateTime(2026, 4, 9, 12),
      useDemoBootstrap: true,
    );
  }

  test(
    'boots runtime-local folders, notes, and quick-access projections',
    () async {
      final LibraryBloc libraryBloc = buildBloc();
      addTearDown(libraryBloc.close);

      libraryBloc.add(const LibraryStarted());
      await _drainLibraryBlocQueue();

      expect(libraryBloc.state.isReady, isTrue);
      expect(
        libraryBloc.state.rootFolders.map((LibraryFolderEntry folder) {
          return folder.title;
        }),
        containsAll(<String>['University', 'Projects', 'Reference']),
      );
      expect(
        libraryBloc.state.quickAccessNotes
            .map((LibraryNoteEntry note) {
              return note.title;
            })
            .toList(growable: false),
        <String>['Daily Review', 'Architecture Ideas', 'Week 6 Lecture'],
      );
      expect(
        libraryBloc.state.favoriteSections.map((
          LibraryCollectionSection section,
        ) {
          return section.title;
        }),
        containsAll(<String>['Favorite folders', 'Favorite notes']),
      );
    },
  );

  test(
    'caps quick access at eight notes while keeping favorites first',
    () async {
      final LibraryBloc libraryBloc = buildBloc();
      addTearDown(libraryBloc.close);

      libraryBloc.add(const LibraryStarted());
      await _drainLibraryBlocQueue();

      for (int index = 0; index < 7; index += 1) {
        libraryBloc.add(const LibraryBlankNoteCreatedRequested());
        await _drainLibraryBlocQueue();
      }

      final String newestNoteId = libraryBloc.state.notesById.values.firstWhere(
        (LibraryNoteEntry note) {
          return note.title == 'Untitled Note 10';
        },
      ).id;
      libraryBloc.add(LibraryNoteFavoriteToggled(noteId: newestNoteId));
      await _drainLibraryBlocQueue();

      expect(libraryBloc.state.quickAccessNotes.length, 8);
      expect(
        libraryBloc.state.quickAccessNotes.take(3).map((LibraryNoteEntry note) {
          return note.isPinned;
        }),
        everyElement(isTrue),
      );
    },
  );

  test('navigates folders and updates the current container context', () async {
    final LibraryBloc libraryBloc = buildBloc();
    addTearDown(libraryBloc.close);

    libraryBloc.add(const LibraryStarted());
    await _drainLibraryBlocQueue();

    final String universityId = libraryBloc.state.rootFolders.firstWhere((
      LibraryFolderEntry folder,
    ) {
      return folder.title == 'University';
    }).id;

    libraryBloc.add(LibraryFolderOpened(folderId: universityId));
    await _drainLibraryBlocQueue();

    expect(libraryBloc.state.currentContainerTitle, 'University');
    expect(
      libraryBloc.state.visibleFolders.map((LibraryFolderEntry folder) {
        return folder.title;
      }),
      containsAll(<String>['Linear Algebra', 'Algorithms']),
    );
  });

  test('groups metadata-driven search results by folders and notes', () async {
    final LibraryBloc libraryBloc = buildBloc();
    addTearDown(libraryBloc.close);

    libraryBloc.add(const LibraryStarted());
    await _drainLibraryBlocQueue();
    libraryBloc.add(const LibrarySearchSubmitted(query: 'alg'));
    await _drainLibraryBlocQueue();

    expect(libraryBloc.state.activeSurface, LibrarySurface.search);
    expect(
      libraryBloc.state.searchSections.map((LibraryCollectionSection section) {
        return section.title;
      }),
      containsAll(<String>['Folders', 'Notes']),
    );
  });

  test(
    'moves a folder subtree into trash and restores the same identities',
    () async {
      final LibraryBloc libraryBloc = buildBloc();
      addTearDown(libraryBloc.close);

      libraryBloc.add(const LibraryStarted());
      await _drainLibraryBlocQueue();

      final String universityId = libraryBloc.state.rootFolders.firstWhere((
        LibraryFolderEntry folder,
      ) {
        return folder.title == 'University';
      }).id;

      libraryBloc.add(
        LibraryFolderMovedToTrashRequested(folderId: universityId),
      );
      await _drainLibraryBlocQueue();

      expect(libraryBloc.state.trashedFolderIds.contains(universityId), isTrue);
      expect(
        libraryBloc.state.rootFolders.any((LibraryFolderEntry folder) {
          return folder.id == universityId;
        }),
        isFalse,
      );

      libraryBloc.add(LibraryFolderRestoreRequested(folderId: universityId));
      await _drainLibraryBlocQueue();

      expect(
        libraryBloc.state.trashedFolderIds.contains(universityId),
        isFalse,
      );
      expect(
        libraryBloc.state.rootFolders.any((LibraryFolderEntry folder) {
          return folder.id == universityId;
        }),
        isTrue,
      );
    },
  );

  test('applies settings defaults to templated note creation', () async {
    final LibraryBloc libraryBloc = buildBloc();
    addTearDown(libraryBloc.close);

    libraryBloc.add(const LibraryStarted());
    await _drainLibraryBlocQueue();
    libraryBloc.add(
      const LibraryDefaultTemplateChanged(template: LibraryNoteTemplate.dotted),
    );
    libraryBloc.add(const LibraryStylusColorChanged(colorValue: 0xFF335CC9));
    libraryBloc.add(const LibraryStylusSizeChanged(size: 4.5));
    libraryBloc.add(
      const LibraryStylusEraserModeChanged(eraserMode: InkEraserMode.stroke),
    );
    await _drainLibraryBlocQueue();

    libraryBloc.add(
      const LibraryCustomNoteCreatedRequested(
        template: LibraryNoteTemplate.dotted,
      ),
    );
    await _drainLibraryBlocQueue();

    final LibraryNoteEntry createdNote = libraryBloc.state.notesById.values
        .firstWhere((LibraryNoteEntry note) {
          return note.title == 'Untitled Note 4';
        });

    expect(createdNote.template, LibraryNoteTemplate.dotted);
    expect(createdNote.cover, LibraryNoteCover.sand);
    expect(
      createdNote.restoreSnapshot.selectedBrushStyle.colorValue,
      0xFF335CC9,
    );
    expect(createdNote.restoreSnapshot.selectedBrushStyle.size, 4.5);
    expect(
      createdNote.restoreSnapshot.selectedEraserMode,
      InkEraserMode.stroke,
    );
  });

  test(
    'keeps recent ordering and restore metadata aligned after reopen',
    () async {
      final LibraryBloc libraryBloc = buildBloc();
      addTearDown(libraryBloc.close);

      libraryBloc.add(const LibraryStarted());
      await _drainLibraryBlocQueue();

      final LibraryNoteEntry note = libraryBloc.state.notesById.values
          .firstWhere((LibraryNoteEntry entry) {
            return entry.title == 'Architecture Ideas';
          });

      libraryBloc.add(LibraryNoteOpened(noteId: note.id));
      await _drainLibraryBlocQueue();

      expect(libraryBloc.state.recentNotes.first.id, note.id);

      final LibraryNoteRestoreSnapshot updatedSnapshot =
          LibraryNoteRestoreSnapshot(
            document: note.restoreSnapshot.document
                .replaceMetadata(<String, String>{
                  'title': 'Recovered Architecture Ideas',
                  libraryNoteTemplateMetadataKey:
                      LibraryNoteTemplate.grid.metadataValue,
                  libraryNoteCoverMetadataKey:
                      LibraryNoteCover.mint.metadataValue,
                }),
            selectedTool: note.restoreSnapshot.selectedTool,
            selectedBrushStyle: note.restoreSnapshot.selectedBrushStyle,
            selectedEraserMode: note.restoreSnapshot.selectedEraserMode,
          );
      libraryBloc.add(
        LibraryNoteSnapshotSaved(
          noteId: note.id,
          restoreSnapshot: updatedSnapshot,
        ),
      );
      await _drainLibraryBlocQueue();

      expect(
        libraryBloc.state.notesById[note.id]?.title,
        'Recovered Architecture Ideas',
      );
      expect(
        libraryBloc.state.notesById[note.id]?.template,
        LibraryNoteTemplate.grid,
      );
      expect(
        libraryBloc.state.notesById[note.id]?.cover,
        LibraryNoteCover.mint,
      );
      expect(libraryBloc.state.snapshotSaveAcknowledgement?.noteId, note.id);
    },
  );
}
