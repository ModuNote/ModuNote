import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/workbench/collection/collection_models.dart';
import 'package:modu_note/workbench/library/library_bloc.dart';
import 'package:modu_note/workbench/library/library_event.dart';
import 'package:modu_note/workbench/library/library_models.dart';
import 'package:modu_note/workbench/library/library_state.dart';
import 'package:modu_note/workbench/library/widgets/library_shell_panel.dart';
import 'package:modu_note/workbench/library/widgets/library_visual_tokens.dart';
import 'package:modu_note/workbench/library/widgets/note_library_shell_screen.dart';
import 'package:modu_note/workbench/workspace/workspace_session_factory.dart';

Future<LibraryBloc> _pumpLibraryShell(
  WidgetTester tester, {
  required Size surfaceSize,
  LibraryBloc? libraryBloc,
}) async {
  final LibraryBloc resolvedLibraryBloc =
      libraryBloc ??
      LibraryBloc(now: () => DateTime(2026, 4, 9, 12), useDemoBootstrap: true);
  resolvedLibraryBloc.add(const LibraryStarted());
  addTearDown(resolvedLibraryBloc.close);
  await tester.binding.setSurfaceSize(surfaceSize);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      home: BlocProvider<LibraryBloc>.value(
        value: resolvedLibraryBloc,
        child: NoteLibraryShellScreen(
          workspaceSessionFactory: createDefaultWorkspaceSession,
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pumpAndSettle();
  return resolvedLibraryBloc;
}

Future<void> _drawCommittedStroke({
  required WidgetTester tester,
  required Finder canvasFinder,
}) async {
  final Offset start = tester.getCenter(canvasFinder) - const Offset(120, 60);
  final TestGesture stylus = await tester.createGesture(
    kind: PointerDeviceKind.stylus,
  );
  await stylus.down(start);
  await tester.pump();
  await stylus.moveTo(start + const Offset(180, 90));
  await tester.pump();
  await stylus.up();
  await _pumpWorkspaceFrames(tester);
}

Future<void> _pumpWorkspaceFrames(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 100));
}

String _noteIdByTitle(LibraryBloc libraryBloc, String title) {
  return libraryBloc.state.notesById.values.firstWhere((LibraryNoteEntry note) {
    return note.title == title;
  }).id;
}

Finder _entryCardFinder({
  required LibraryCollectionItemKind kind,
  required String id,
}) {
  return find.byKey(Key('library-entry-card-${kind.name}-$id'));
}

Finder _statusPillFinder(String keyValue, String expectedValue) {
  return find.descendant(
    of: find.byKey(Key(keyValue)),
    matching: find.textContaining(expectedValue),
  );
}

LibraryState _diagnosticLibraryState() {
  return LibraryState(
    lifecycleStatus: LibraryLifecycleStatus.ready,
    foldersById: const <String, LibraryFolderEntry>{},
    notesById: const <String, LibraryNoteEntry>{},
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
    collectionId: 'collection-1',
    collectionRevision: 1,
    collectionDiagnostics: <CollectionDiagnostic>[
      CollectionDiagnostic(
        id: 'diagnostic-1',
        collectionId: 'collection-1',
        operation: 'scan',
        component: 'local_collection_repository',
        severity: CollectionDiagnosticSeverity.warning,
        code: 'malformed-note-skipped',
        relativePath: 'broken.mnote',
        timestamp: DateTime.utc(2026, 4, 16),
      ),
    ],
  );
}

/// Delays snapshot-save events until the test explicitly releases them.
class DelayedSnapshotSaveLibraryBloc extends LibraryBloc {
  /// Creates a library bloc that can hold editor-exit snapshot saves.
  DelayedSnapshotSaveLibraryBloc({required DateTime Function() now})
    : super(now: now, useDemoBootstrap: true);

  final Completer<void> _snapshotSaveRelease = Completer<void>();

  @override
  void add(LibraryEvent event) {
    if (event is LibraryNoteSnapshotSaved &&
        !_snapshotSaveRelease.isCompleted) {
      unawaited(_forwardSnapshotSaveWhenReleased(event));
      return;
    }
    super.add(event);
  }

  /// Releases the held snapshot-save event so the bloc can acknowledge it.
  void releaseSnapshotSave() {
    if (_snapshotSaveRelease.isCompleted) {
      return;
    }
    _snapshotSaveRelease.complete();
  }

  /// Forwards the delayed snapshot-save event once the test allows it.
  Future<void> _forwardSnapshotSaveWhenReleased(
    LibraryNoteSnapshotSaved event,
  ) async {
    await _snapshotSaveRelease.future;
    if (isClosed) {
      return;
    }
    super.add(event);
  }
}

/// Returns whether the current search projection includes the note.
bool _hasSearchResult(LibraryBloc libraryBloc, String noteId) {
  return libraryBloc.state.searchSections.any((
    LibraryCollectionSection section,
  ) {
    return section.items.any((LibraryCollectionEntry entry) {
      return entry.id == noteId && entry.isNote;
    });
  });
}

/// Verifies discovery, recovery, settings, creation, and editor handoff flows.
void main() {
  testWidgets('renders the wide library shell with phase-two navigation', (
    WidgetTester tester,
  ) async {
    await _pumpLibraryShell(tester, surfaceSize: const Size(1400, 960));

    expect(find.byKey(const Key('library-sidebar')), findsOneWidget);
    expect(
      find.byKey(const Key('library-quick-access-button')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('library-favorites-button')), findsOneWidget);
    expect(find.byKey(const Key('library-trash-button')), findsOneWidget);
    expect(find.byKey(const Key('library-settings-button')), findsOneWidget);
    expect(find.byKey(const Key('quick-access-carousel')), findsOneWidget);
  });

  testWidgets(
    'expands the library header while keeping actions on a second row',
    (WidgetTester tester) async {
      await _pumpLibraryShell(tester, surfaceSize: const Size(1800, 960));

      final Rect headerRect = tester.getRect(
        find.byKey(const Key('library-main-header')),
      );
      final Rect titleBlockRect = tester.getRect(
        find.byKey(const Key('library-header-title-block')),
      );
      final Rect actionsRect = tester.getRect(
        find.byKey(const Key('library-header-actions')),
      );

      expect(headerRect.width, greaterThan(1300));
      expect(actionsRect.top, greaterThan(titleBlockRect.bottom));
    },
  );

  testWidgets('keeps quick access edit time at the card bottom right', (
    WidgetTester tester,
  ) async {
    final LibraryBloc libraryBloc = await _pumpLibraryShell(
      tester,
      surfaceSize: const Size(1400, 960),
    );
    final LibraryNoteEntry note = libraryBloc.state.quickAccessNotes.first;
    final Finder cardFinder = find.byKey(Key('quick-access-card-${note.id}'));
    final Finder titleFinder = find.descendant(
      of: cardFinder,
      matching: find.text(note.title),
    );
    final Finder titleBandFinder = find.byKey(
      Key('quick-access-title-band-${note.id}'),
    );
    final Finder editedTimeFinder = find.descendant(
      of: cardFinder,
      matching: find.byKey(Key('quick-access-edited-time-${note.id}')),
    );

    final Rect cardRect = tester.getRect(cardFinder);
    final Rect titleBandRect = tester.getRect(titleBandFinder);
    final Rect editedTimeRect = tester.getRect(editedTimeFinder);

    expect(titleFinder, findsOneWidget);
    expect(cardRect.height, lessThanOrEqualTo(148));
    expect(editedTimeRect.top, greaterThan(titleBandRect.bottom));
    expect(
      (cardRect.right - editedTimeRect.right).abs(),
      lessThanOrEqualTo(20),
    );
    expect(
      (cardRect.bottom - editedTimeRect.bottom).abs(),
      lessThanOrEqualTo(24),
    );
  });

  testWidgets('uses the focused workbench visual contract on wide screens', (
    WidgetTester tester,
  ) async {
    await _pumpLibraryShell(tester, surfaceSize: const Size(1400, 960));

    final DecoratedBox workbenchBackground = tester.widget<DecoratedBox>(
      find.byKey(const Key('library-workbench-background')),
    );
    final BoxDecoration workbenchDecoration =
        workbenchBackground.decoration as BoxDecoration;
    final LibraryShellPanel sidebarPanel = tester.widget<LibraryShellPanel>(
      find.byKey(const Key('library-sidebar')),
    );
    final LibraryShellPanel headerPanel = tester.widget<LibraryShellPanel>(
      find.byKey(const Key('library-main-header')),
    );
    final ListTile activeHomeTile = tester.widget<ListTile>(
      find.descendant(
        of: find.byKey(const Key('library-home-button')),
        matching: find.byType(ListTile),
      ),
    );
    final ThemeData libraryTheme = Theme.of(
      tester.element(find.byKey(const Key('library-create-fab'))),
    );

    expect(workbenchDecoration.color, LibraryVisualTokens.workbench);
    expect(workbenchDecoration.color, const Color(0xFFFAF9F5));
    expect(sidebarPanel.backgroundColor, LibraryVisualTokens.workbenchPanel);
    expect(sidebarPanel.backgroundColor, const Color(0xFFFFFDFA));
    expect(sidebarPanel.borderColor, LibraryVisualTokens.workbenchBorder);
    expect(sidebarPanel.borderColor, const Color(0xFFE6DFD8));
    expect(activeHomeTile.tileColor, LibraryVisualTokens.activeFill);
    expect(
      libraryTheme.floatingActionButtonTheme.backgroundColor,
      LibraryVisualTokens.accent,
    );
    expect(
      libraryTheme.floatingActionButtonTheme.foregroundColor,
      LibraryVisualTokens.onAccent,
    );
    expect(
      headerPanel.borderRadius,
      const BorderRadius.all(Radius.circular(LibraryVisualTokens.panelRadius)),
    );
  });

  testWidgets('labels icon-forward library controls for accessibility', (
    WidgetTester tester,
  ) async {
    final LibraryBloc libraryBloc = await _pumpLibraryShell(
      tester,
      surfaceSize: const Size(1400, 960),
    );
    final String noteId = _noteIdByTitle(libraryBloc, 'Daily Review');
    await tester.ensureVisible(find.byKey(Key('library-trash-note-$noteId')));
    final IconButton trashButton = tester.widget<IconButton>(
      find.byKey(Key('library-trash-note-$noteId')),
    );

    expect(find.byTooltip('Create library item'), findsOneWidget);
    expect(
      find.byKey(const Key('library-join-collaboration-button')),
      findsOneWidget,
    );
    expect(trashButton.tooltip, 'Move note to Trash');
    expect(trashButton.color, LibraryVisualTokens.destructive);
  });

  testWidgets('opens library collaboration join flow without a local note', (
    WidgetTester tester,
  ) async {
    await _pumpLibraryShell(tester, surfaceSize: const Size(1400, 960));

    await tester.tap(
      find.byKey(const Key('library-join-collaboration-button')),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('library-join-collaboration-dialog')),
      findsOneWidget,
    );
    expect(find.text('Join collaboration'), findsOneWidget);
    expect(
      find.text(
        'Join a host session without opening or modifying a local note.',
      ),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('library-collaboration-room-code-field')),
      findsOneWidget,
    );
    final FilledButton joinButton = tester.widget<FilledButton>(
      find.byKey(const Key('library-collaboration-join-button')),
    );
    expect(joinButton.onPressed, isNull);
    expect(find.text('Ready to join'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('library-collaboration-room-code-field')),
      'room-1',
    );
    await tester.pumpAndSettle();
    final FilledButton enabledJoinButton = tester.widget<FilledButton>(
      find.byKey(const Key('library-collaboration-join-button')),
    );
    expect(enabledJoinButton.onPressed, isNotNull);
    await tester.tap(
      find.byKey(const Key('library-collaboration-join-button')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('library-join-collaboration-dialog')),
      findsNothing,
    );
    expect(
      find.byKey(const Key('remote-collaboration-workspace')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('workspace-back-button')), findsNothing);
  });

  testWidgets('surfaces Collection diagnostics with a rescan action', (
    WidgetTester tester,
  ) async {
    final LibraryBloc libraryBloc = LibraryBloc(
      bootstrapState: _diagnosticLibraryState(),
    );
    await _pumpLibraryShell(
      tester,
      surfaceSize: const Size(1400, 960),
      libraryBloc: libraryBloc,
    );

    expect(
      find.byKey(const Key('library-collection-status-banner')),
      findsOneWidget,
    );
    expect(find.text('Collection diagnostics'), findsOneWidget);
    expect(find.text('broken.mnote'), findsOneWidget);
    expect(
      find.byKey(const Key('library-collection-rescan-button')),
      findsOneWidget,
    );
  });

  testWidgets('keeps library collaboration join reachable on compact screens', (
    WidgetTester tester,
  ) async {
    await _pumpLibraryShell(tester, surfaceSize: const Size(720, 960));

    await tester.tap(
      find.byKey(const Key('library-join-collaboration-button')),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('library-join-collaboration-dialog')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('library-collaboration-room-code-field')),
      findsOneWidget,
    );
    final FilledButton joinButton = tester.widget<FilledButton>(
      find.byKey(const Key('library-collaboration-join-button')),
    );
    expect(joinButton.onPressed, isNull);
    await tester.tap(
      find.byKey(const Key('library-collaboration-cancel-button')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('library-join-collaboration-dialog')),
      findsNothing,
    );
  });

  testWidgets('labels compact navigation icons when the sidebar collapses', (
    WidgetTester tester,
  ) async {
    await _pumpLibraryShell(tester, surfaceSize: const Size(720, 960));

    expect(find.byTooltip('Open library navigation'), findsOneWidget);
    expect(find.byTooltip('Search library'), findsOneWidget);
  });

  testWidgets('creates a folder from the floating action flow', (
    WidgetTester tester,
  ) async {
    await _pumpLibraryShell(tester, surfaceSize: const Size(1400, 960));

    await tester.tap(find.byKey(const Key('library-create-fab')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('create-folder-action')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('create-folder-name-field')),
      'Semester Drafts',
    );
    await tester.tap(find.byKey(const Key('create-folder-confirm-button')));
    await tester.pumpAndSettle();

    expect(find.text('Semester Drafts'), findsWidgets);
  });

  testWidgets('opens dedicated search results into the editor route', (
    WidgetTester tester,
  ) async {
    final LibraryBloc libraryBloc = await _pumpLibraryShell(
      tester,
      surfaceSize: const Size(1400, 960),
    );
    final String noteId = _noteIdByTitle(libraryBloc, 'Week 6 Lecture');

    await tester.tap(find.byKey(const Key('library-sidebar-search-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('library-search-field')),
      'Week 6',
    );
    await tester.tap(find.byKey(const Key('library-search-submit-button')));
    await tester.pumpAndSettle();
    await tester.tap(
      _entryCardFinder(kind: LibraryCollectionItemKind.note, id: noteId),
    );
    await _pumpWorkspaceFrames(tester);

    expect(find.byKey(const Key('workspace-back-button')), findsOneWidget);
    expect(find.text('Week 6 Lecture'), findsWidgets);
  });

  testWidgets('shows a clear empty state for unmatched search queries', (
    WidgetTester tester,
  ) async {
    await _pumpLibraryShell(tester, surfaceSize: const Size(1400, 960));

    await tester.tap(find.byKey(const Key('library-sidebar-search-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('library-search-field')),
      'no-matching-query',
    );
    await tester.tap(find.byKey(const Key('library-search-submit-button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('library-search-empty-state')), findsOneWidget);

    await tester.tap(find.byKey(const Key('library-search-clear-button')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('library-search-history-no-matching-query')),
      findsOneWidget,
    );
  });

  testWidgets(
    'opens the dedicated quick access surface from the home carousel',
    (WidgetTester tester) async {
      await _pumpLibraryShell(tester, surfaceSize: const Size(1400, 960));

      await tester.tap(find.byKey(const Key('quick-access-view-all-button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('quick-access-surface')), findsOneWidget);
      expect(find.text('Quick Access'), findsWidgets);
    },
  );

  testWidgets(
    'removes a pinned note from the Favorites surface without deleting it',
    (WidgetTester tester) async {
      final LibraryBloc libraryBloc = await _pumpLibraryShell(
        tester,
        surfaceSize: const Size(1400, 960),
      );
      final String noteId = _noteIdByTitle(libraryBloc, 'Daily Review');

      await tester.tap(find.byKey(const Key('library-favorites-button')));
      await tester.pumpAndSettle();

      expect(
        _entryCardFinder(kind: LibraryCollectionItemKind.note, id: noteId),
        findsOneWidget,
      );

      await tester.tap(find.byKey(Key('library-toggle-note-favorite-$noteId')));
      await tester.pumpAndSettle();

      expect(
        _entryCardFinder(kind: LibraryCollectionItemKind.note, id: noteId),
        findsNothing,
      );
      expect(libraryBloc.state.notesById[noteId]?.isPinned, isFalse);
    },
  );

  testWidgets(
    'moves a note into trash and restores it from the dedicated surface',
    (WidgetTester tester) async {
      final LibraryBloc libraryBloc = await _pumpLibraryShell(
        tester,
        surfaceSize: const Size(1400, 960),
      );
      final String noteId = _noteIdByTitle(libraryBloc, 'Daily Review');

      await tester.ensureVisible(find.byKey(Key('library-trash-note-$noteId')));
      await tester.tap(find.byKey(Key('library-trash-note-$noteId')));
      await tester.pumpAndSettle();

      expect(find.textContaining('Moved to Trash'), findsOneWidget);

      await tester.tap(find.byKey(const Key('library-trash-button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('library-trash-disclosure')), findsOneWidget);
      expect(
        _entryCardFinder(kind: LibraryCollectionItemKind.note, id: noteId),
        findsOneWidget,
      );

      await tester.tap(find.byKey(Key('library-restore-note-$noteId')));
      await tester.pumpAndSettle();

      expect(libraryBloc.state.trashedNoteIds.contains(noteId), isFalse);
    },
  );

  testWidgets(
    'uses the settings default template for templated note creation',
    (WidgetTester tester) async {
      final LibraryBloc libraryBloc = await _pumpLibraryShell(
        tester,
        surfaceSize: const Size(1400, 960),
      );

      await tester.tap(find.byKey(const Key('library-settings-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings-template-dotted')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('library-create-fab')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('create-template-note-action')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('create-template-confirm-button')));
      await _pumpWorkspaceFrames(tester);

      expect(
        _statusPillFinder('workspace-template-pill', 'Dotted'),
        findsOneWidget,
      );
      expect(_statusPillFinder('workspace-cover-pill', 'Sand'), findsOneWidget);

      final String createdNoteId = _noteIdByTitle(
        libraryBloc,
        'Untitled Note 4',
      );
      expect(
        libraryBloc.state.notesById[createdNoteId]?.template,
        LibraryNoteTemplate.dotted,
      );
      expect(
        libraryBloc.state.notesById[createdNoteId]?.cover,
        LibraryNoteCover.sand,
      );
    },
  );

  testWidgets(
    'assigns a custom template and cover and preserves them after reopen',
    (WidgetTester tester) async {
      final LibraryBloc libraryBloc = await _pumpLibraryShell(
        tester,
        surfaceSize: const Size(1400, 960),
      );

      await tester.tap(find.byKey(const Key('library-create-fab')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('create-template-note-action')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('template-option-grid')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('cover-option-mint')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('create-template-confirm-button')));
      await _pumpWorkspaceFrames(tester);

      expect(
        _statusPillFinder('workspace-template-pill', 'Grid'),
        findsOneWidget,
      );
      expect(_statusPillFinder('workspace-cover-pill', 'Mint'), findsOneWidget);

      await tester.tap(find.byKey(const Key('workspace-back-button')));
      await _pumpWorkspaceFrames(tester);

      final String createdNoteId = _noteIdByTitle(
        libraryBloc,
        'Untitled Note 4',
      );
      await tester.tap(find.byKey(Key('library-recent-note-$createdNoteId')));
      await _pumpWorkspaceFrames(tester);

      expect(
        _statusPillFinder('workspace-template-pill', 'Grid'),
        findsOneWidget,
      );
      expect(_statusPillFinder('workspace-cover-pill', 'Mint'), findsOneWidget);
    },
  );

  testWidgets('collapses the sidebar into a drawer on compact widths', (
    WidgetTester tester,
  ) async {
    await _pumpLibraryShell(tester, surfaceSize: const Size(720, 960));

    expect(find.byKey(const Key('library-drawer-button')), findsOneWidget);
    expect(find.byKey(const Key('library-sidebar')), findsNothing);

    await tester.tap(find.byKey(const Key('library-drawer-button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('library-sidebar')), findsOneWidget);
  });

  testWidgets('returns to the library and reopens the saved note snapshot', (
    WidgetTester tester,
  ) async {
    final LibraryBloc libraryBloc = await _pumpLibraryShell(
      tester,
      surfaceSize: const Size(1400, 960),
    );
    final String noteId = _noteIdByTitle(libraryBloc, 'Daily Review');

    await tester.ensureVisible(find.byKey(Key('library-recent-note-$noteId')));
    await tester.tap(
      find.byKey(Key('library-recent-note-$noteId')),
      warnIfMissed: false,
    );
    await _pumpWorkspaceFrames(tester);
    await _drawCommittedStroke(
      tester: tester,
      canvasFinder: find.byKey(const Key('ink-canvas')),
    );

    expect(find.text('Strokes 1'), findsOneWidget);

    await tester.tap(find.byKey(const Key('workspace-back-button')));
    await _pumpWorkspaceFrames(tester);

    expect(find.byKey(const Key('library-sidebar')), findsOneWidget);

    await tester.ensureVisible(find.byKey(Key('library-recent-note-$noteId')));
    await tester.tap(
      find.byKey(Key('library-recent-note-$noteId')),
      warnIfMissed: false,
    );
    await _pumpWorkspaceFrames(tester);

    expect(find.text('Strokes 1'), findsOneWidget);
  });

  testWidgets('renames an open note and keeps note cards minimal', (
    WidgetTester tester,
  ) async {
    final LibraryBloc libraryBloc = await _pumpLibraryShell(
      tester,
      surfaceSize: const Size(1400, 960),
    );
    final String noteId = _noteIdByTitle(libraryBloc, 'Daily Review');

    await tester.ensureVisible(find.byKey(Key('library-recent-note-$noteId')));
    await tester.tap(
      find.byKey(Key('library-recent-note-$noteId')),
      warnIfMissed: false,
    );
    await _pumpWorkspaceFrames(tester);
    await _drawCommittedStroke(
      tester: tester,
      canvasFinder: find.byKey(const Key('ink-canvas')),
    );

    await tester.tap(find.byKey(const Key('document-title-rename-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('note-title-rename-field')),
      'Renamed Daily Review',
    );
    await tester.tap(find.byKey(const Key('note-title-rename-save-button')));
    await tester.pumpAndSettle();

    expect(find.text('Renamed Daily Review'), findsWidgets);
    expect(libraryBloc.state.notesById[noteId]?.title, 'Renamed Daily Review');

    await tester.tap(find.byKey(const Key('workspace-back-button')));
    await _pumpWorkspaceFrames(tester);

    expect(find.byKey(const Key('library-sidebar')), findsOneWidget);
    expect(find.text('Renamed Daily Review'), findsWidgets);
    expect(
      libraryBloc.state.notesById[noteId]?.previewText,
      contains('committed stroke'),
    );
    expect(find.textContaining('committed stroke'), findsNothing);
    expect(find.text('Updated note.'), findsNothing);

    await tester.tap(find.byKey(const Key('library-view-list-button')));
    await tester.pumpAndSettle();

    expect(find.text('Renamed Daily Review'), findsWidgets);
    expect(find.textContaining('committed stroke'), findsNothing);
    expect(find.text('Updated note.'), findsNothing);

    libraryBloc.add(const LibrarySearchSubmitted(query: 'committed stroke'));
    await tester.pumpAndSettle();

    expect(_hasSearchResult(libraryBloc, noteId), isTrue);

    libraryBloc.add(const LibrarySearchSubmitted(query: 'Updated note.'));
    await tester.pumpAndSettle();

    expect(_hasSearchResult(libraryBloc, noteId), isFalse);
  });

  testWidgets(
    'does not treat title rename as an editor-exit save acknowledgement',
    (WidgetTester tester) async {
      final DelayedSnapshotSaveLibraryBloc delayedLibraryBloc =
          DelayedSnapshotSaveLibraryBloc(now: () => DateTime(2026, 4, 9, 12));
      final LibraryBloc libraryBloc = await _pumpLibraryShell(
        tester,
        surfaceSize: const Size(1400, 960),
        libraryBloc: delayedLibraryBloc,
      );
      final String noteId = _noteIdByTitle(libraryBloc, 'Daily Review');

      await tester.ensureVisible(
        find.byKey(Key('library-recent-note-$noteId')),
      );
      await tester.tap(
        find.byKey(Key('library-recent-note-$noteId')),
        warnIfMissed: false,
      );
      await _pumpWorkspaceFrames(tester);

      await tester.tap(find.byKey(const Key('document-title-rename-button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('note-title-rename-field')),
        'Renamed While Save Is Pending',
      );
      await tester.tap(find.byKey(const Key('note-title-rename-save-button')));
      await tester.pumpAndSettle();

      expect(
        libraryBloc.state.notesById[noteId]?.title,
        'Renamed While Save Is Pending',
      );

      await _drawCommittedStroke(
        tester: tester,
        canvasFinder: find.byKey(const Key('ink-canvas')),
      );
      await tester.tap(find.byKey(const Key('workspace-back-button')));
      await tester.pump();

      expect(find.byKey(const Key('workspace-back-button')), findsOneWidget);

      delayedLibraryBloc.releaseSnapshotSave();
      await _pumpWorkspaceFrames(tester);

      expect(find.byKey(const Key('library-sidebar')), findsOneWidget);
      expect(
        libraryBloc.state.notesById[noteId]?.title,
        'Renamed While Save Is Pending',
      );
      expect(
        libraryBloc.state.notesById[noteId]?.previewText,
        contains('committed stroke'),
      );
    },
  );

  testWidgets(
    'waits for the snapshot save acknowledgement before returning to the library',
    (WidgetTester tester) async {
      final DelayedSnapshotSaveLibraryBloc delayedLibraryBloc =
          DelayedSnapshotSaveLibraryBloc(now: () => DateTime(2026, 4, 9, 12));
      final LibraryBloc libraryBloc = await _pumpLibraryShell(
        tester,
        surfaceSize: const Size(1400, 960),
        libraryBloc: delayedLibraryBloc,
      );
      final String noteId = _noteIdByTitle(libraryBloc, 'Daily Review');

      await tester.ensureVisible(
        find.byKey(Key('library-recent-note-$noteId')),
      );
      await tester.tap(
        find.byKey(Key('library-recent-note-$noteId')),
        warnIfMissed: false,
      );
      await _pumpWorkspaceFrames(tester);
      await _drawCommittedStroke(
        tester: tester,
        canvasFinder: find.byKey(const Key('ink-canvas')),
      );

      await tester.tap(find.byKey(const Key('workspace-back-button')));
      await tester.pump();

      expect(find.byKey(const Key('workspace-back-button')), findsOneWidget);

      delayedLibraryBloc.releaseSnapshotSave();
      await _pumpWorkspaceFrames(tester);

      expect(find.byKey(const Key('library-sidebar')), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(Key('library-recent-note-$noteId')),
      );
      await tester.tap(
        find.byKey(Key('library-recent-note-$noteId')),
        warnIfMissed: false,
      );
      await _pumpWorkspaceFrames(tester);

      expect(find.text('Strokes 1'), findsOneWidget);
    },
  );
}
