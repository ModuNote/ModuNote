import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/editor_core/domain/entities/ink_brush_style.dart';
import 'package:modu_note/editor_core/domain/entities/ink_eraser_mode.dart';
import 'package:modu_note/editor_core/domain/entities/ink_note_document.dart';
import 'package:modu_note/editor_core/domain/entities/ink_tool.dart';
import 'package:modu_note/workbench/collection/collection_models.dart';
import 'package:modu_note/workbench/collection/collection_repository.dart';
import 'package:modu_note/workbench/collection/local_collection_repository.dart';
import 'package:modu_note/workbench/library/library_bloc.dart';
import 'package:modu_note/workbench/library/library_event.dart';
import 'package:modu_note/workbench/library/library_models.dart';
import 'package:modu_note/workbench/library/library_state.dart';

void main() {
  group('LibraryBloc repository integration', () {
    late Directory root;
    late DateTime now;

    setUp(() {
      root = Directory.systemTemp.createTempSync('modu_note_bloc_repo_test_');
      now = DateTime.utc(2026, 4, 16, 10);
    });

    tearDown(() {
      if (root.existsSync()) {
        root.deleteSync(recursive: true);
      }
    });

    test('boots from an empty Collection and persists note creation', () async {
      final LibraryBloc libraryBloc = _bloc(root: root, now: now);
      addTearDown(libraryBloc.close);

      libraryBloc.add(const LibraryStarted());
      await _waitForCondition(() => libraryBloc.state.isReady);

      expect(libraryBloc.state.isReady, isTrue);
      expect(libraryBloc.state.notesById, isEmpty);

      libraryBloc.add(const LibraryBlankNoteCreatedRequested());
      await _waitForCondition(() => libraryBloc.state.notesById.length == 1);

      expect(libraryBloc.state.notesById.length, 1);
      expect(File('${root.path}/Untitled Note 1.mnote').existsSync(), isTrue);

      final LibraryBloc reloadedBloc = _bloc(root: root, now: now);
      addTearDown(reloadedBloc.close);
      reloadedBloc.add(const LibraryStarted());
      await _waitForCondition(() => reloadedBloc.state.notesById.length == 1);

      expect(
        reloadedBloc.state.notesById.values.single.title,
        'Untitled Note 1',
      );
    });

    test(
      'emits editor save acknowledgement after durable file update',
      () async {
        final LibraryBloc libraryBloc = _bloc(root: root, now: now);
        addTearDown(libraryBloc.close);
        libraryBloc.add(const LibraryStarted());
        await _waitForCondition(() => libraryBloc.state.isReady);
        libraryBloc.add(const LibraryBlankNoteCreatedRequested());
        await _waitForCondition(() => libraryBloc.state.notesById.length == 1);
        final LibraryNoteEntry note = libraryBloc.state.notesById.values.single;
        final LibraryNoteRestoreSnapshot renamedSnapshot =
            LibraryNoteRestoreSnapshot(
              document: note.restoreSnapshot.document
                  .replaceMetadata(<String, String>{
                    'title': 'Durable Rename',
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
            restoreSnapshot: renamedSnapshot,
          ),
        );
        await _waitForCondition(() {
          return libraryBloc.state.snapshotSaveAcknowledgement?.noteId ==
              note.id;
        });

        expect(libraryBloc.state.snapshotSaveAcknowledgement?.noteId, note.id);
        expect(
          File('${root.path}/Untitled Note 1.mnote').readAsStringSync(),
          contains('Durable Rename'),
        );
      },
    );

    test(
      'surfaces startup repository failures as library failure state',
      () async {
        final LibraryBloc libraryBloc = LibraryBloc(
          collectionRepository: _FailingCollectionRepository(),
        );
        addTearDown(libraryBloc.close);

        libraryBloc.add(const LibraryStarted());
        await _waitForCondition(() {
          return libraryBloc.state.lifecycleStatus ==
              LibraryLifecycleStatus.failure;
        });

        expect(libraryBloc.state.collectionStatusMessage, isNotNull);
      },
    );

    test('keeps last snapshot interactive after rescan failure', () async {
      final _ToggleCollectionRepository repository =
          _ToggleCollectionRepository();
      final LibraryBloc libraryBloc = LibraryBloc(
        collectionRepository: repository,
      );
      addTearDown(libraryBloc.close);
      libraryBloc.add(const LibraryStarted());
      await _waitForCondition(() => libraryBloc.state.isReady);

      repository.failLoads = true;
      libraryBloc.add(const LibraryCollectionRescanRequested());
      await _waitForCondition(() {
        return libraryBloc.state.lifecycleStatus ==
            LibraryLifecycleStatus.stale;
      });

      expect(libraryBloc.state.isInteractive, isTrue);
      expect(libraryBloc.state.notesById, contains('note-1'));
      expect(
        libraryBloc.state.collectionStatusMessage,
        contains('last known snapshot'),
      );
    });
  });
}

/// Builds a repository-backed library bloc for integration tests.
LibraryBloc _bloc({required Directory root, required DateTime now}) {
  return LibraryBloc(
    collectionRepository: LocalCollectionRepository(root: root, now: () => now),
    now: () => now,
  );
}

/// Waits until an asynchronous Bloc condition becomes true.
Future<void> _waitForCondition(bool Function() predicate) async {
  for (int index = 0; index < 50; index += 1) {
    if (predicate()) {
      return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  fail('Timed out waiting for repository-backed library state.');
}

class _FailingCollectionRepository implements CollectionRepository {
  @override
  Future<CollectionSnapshot> loadSnapshot() async {
    throw const CollectionRepositoryException(
      code: 'load-failed',
      message: 'Load failed.',
    );
  }

  @override
  Future<CollectionMutationResult> saveLibraryState(LibraryState state) async {
    throw const CollectionRepositoryException(
      code: 'save-failed',
      message: 'Save failed.',
    );
  }
}

class _ToggleCollectionRepository implements CollectionRepository {
  bool failLoads = false;

  @override
  Future<CollectionSnapshot> loadSnapshot() async {
    if (failLoads) {
      throw const CollectionRepositoryException(
        code: 'load-failed',
        message: 'Load failed.',
      );
    }
    final DateTime timestamp = DateTime.utc(2026, 4, 16, 10);
    return CollectionSnapshot(
      collectionId: 'collection-1',
      revision: 1,
      foldersById: const <String, LibraryFolderEntry>{},
      notesById: <String, LibraryNoteEntry>{
        'note-1': LibraryNoteEntry(
          id: 'note-1',
          title: 'Durable Note',
          previewText: 'Preview',
          createdAt: timestamp,
          updatedAt: timestamp,
          lastOpenedAt: timestamp,
          isPinned: false,
          template: LibraryNoteTemplate.grid,
          cover: LibraryNoteCover.dusk,
          restoreSnapshot: LibraryNoteRestoreSnapshot(
            document: _emptyDocument(),
            selectedTool: InkTool.pen,
            selectedBrushStyle: const InkBrushStyle.pen(),
            selectedEraserMode: InkEraserMode.segment,
          ),
        ),
      },
      trashedFolderIds: const <String>{},
      trashedNoteIds: const <String>{},
      settings: const LibrarySettings.initial(),
      diagnostics: const <CollectionDiagnostic>[],
    );
  }

  @override
  Future<CollectionMutationResult> saveLibraryState(LibraryState state) async {
    return CollectionMutationResult(snapshot: await loadSnapshot());
  }
}

InkNoteDocument _emptyDocument() {
  return InkNoteDocument.empty(documentId: 'doc-1', firstPageId: 'page-1');
}
