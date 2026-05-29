import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:modu_note/editor_core/domain/entities/ink_note_document.dart';
import 'package:modu_note/editor_core/session/ink_editor_controller.dart';
import 'package:modu_note/workbench/library/library_bloc.dart';
import 'package:modu_note/workbench/library/library_event.dart';
import 'package:modu_note/workbench/library/library_models.dart';
import 'package:modu_note/workbench/library/library_state.dart';
import 'package:modu_note/workbench/workspace/widgets/blank_note_workspace_screen.dart';
import 'package:modu_note/workbench/workspace/workspace_bloc.dart';
import 'package:modu_note/workbench/workspace/workspace_event.dart';
import 'package:modu_note/workbench/workspace/workspace_session_factory.dart';

/// Dedicated editor route opened from the library shell.
class LibraryNoteEditorPage extends StatelessWidget {
  /// Creates the editor route for one library note.
  const LibraryNoteEditorPage({
    required this.noteId,
    required this.noteTitle,
    required this.restoreSnapshot,
    required this.workspaceSessionFactory,
    super.key,
  });

  /// Stable library identifier of the opened note.
  final String noteId;

  /// User-visible title rendered by the editor chrome.
  final String noteTitle;

  /// Runtime-local restore snapshot used to seed the editor route.
  final LibraryNoteRestoreSnapshot restoreSnapshot;

  /// Workspace-session factory used by the route-scoped workspace host.
  final WorkspaceSessionFactory workspaceSessionFactory;

  /// Creates a route-scoped editor page.
  static Route<void> route({
    required LibraryBloc libraryBloc,
    required String noteId,
    required String noteTitle,
    required LibraryNoteRestoreSnapshot restoreSnapshot,
    required WorkspaceSessionFactory workspaceSessionFactory,
  }) {
    return MaterialPageRoute<void>(
      builder: (BuildContext context) {
        return BlocProvider<LibraryBloc>.value(
          value: libraryBloc,
          child: LibraryNoteEditorPage(
            noteId: noteId,
            noteTitle: noteTitle,
            restoreSnapshot: restoreSnapshot,
            workspaceSessionFactory: workspaceSessionFactory,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider<WorkspaceBloc>(
      create: (BuildContext context) {
        final WorkspaceBloc workspaceBloc = WorkspaceBloc(
          sessionFactory: workspaceSessionFactory,
        );
        workspaceBloc.add(
          WorkspaceStarted(
            sessionSeed: restoreSnapshot.toWorkspaceSessionSeed(),
          ),
        );
        return workspaceBloc;
      },
      child: _LibraryNoteEditorView(noteId: noteId, noteTitle: noteTitle),
    );
  }
}

class _LibraryNoteEditorView extends StatefulWidget {
  const _LibraryNoteEditorView({required this.noteId, required this.noteTitle});

  final String noteId;
  final String noteTitle;

  @override
  State<_LibraryNoteEditorView> createState() => _LibraryNoteEditorViewState();
}

class _LibraryNoteEditorViewState extends State<_LibraryNoteEditorView> {
  bool _popInFlight = false;
  late String _noteTitle;

  @override
  void initState() {
    super.initState();
    _noteTitle = widget.noteTitle;
  }

  Future<void> _saveAndPop() async {
    if (_popInFlight || !mounted) {
      return;
    }
    _popInFlight = true;

    final WorkspaceBloc workspaceBloc = context.read<WorkspaceBloc>();
    final LibraryBloc libraryBloc = context.read<LibraryBloc>();
    final LibraryNoteRestoreSnapshot? restoreSnapshot = _buildRestoreSnapshot(
      workspaceBloc,
    );
    final bool canPersistSnapshot =
        restoreSnapshot != null &&
        libraryBloc.state.notesById.containsKey(widget.noteId);
    if (!canPersistSnapshot) {
      Navigator.of(context).pop();
      return;
    }

    libraryBloc.add(
      LibraryNoteSnapshotSaved(
        noteId: widget.noteId,
        restoreSnapshot: restoreSnapshot,
      ),
    );
  }

  LibraryNoteRestoreSnapshot? _buildRestoreSnapshot(
    WorkspaceBloc workspaceBloc,
  ) {
    final WorkspaceStateSnapshot snapshot = WorkspaceStateSnapshot.fromBloc(
      workspaceBloc,
    );
    if (!snapshot.isReady) {
      return null;
    }
    return LibraryNoteRestoreSnapshot(
      document: snapshot.document!,
      selectedTool: snapshot.uiState!.selectedTool,
      selectedBrushStyle: snapshot.uiState!.selectedBrushStyle,
      selectedEraserMode: snapshot.uiState!.selectedEraserMode,
    );
  }

  /// Pops the editor route once the library bloc confirms the save handoff.
  void _handleSnapshotSaveAcknowledgement(
    BuildContext context,
    LibraryState state,
  ) {
    final LibraryNoteSnapshotSaveAcknowledgement? acknowledgement =
        state.snapshotSaveAcknowledgement;
    if (!_popInFlight ||
        acknowledgement == null ||
        acknowledgement.noteId != widget.noteId) {
      return;
    }

    context.read<LibraryBloc>().add(
      LibraryNoteSnapshotSaveAcknowledgementConsumed(
        sequence: acknowledgement.sequence,
      ),
    );
    if (!mounted) {
      return;
    }
    Navigator.of(context).pop();
  }

  /// Updates the visible editor title and persists title metadata.
  void _handleTitleChanged(String nextTitle) {
    setState(() {
      _noteTitle = nextTitle;
    });

    context.read<LibraryBloc>().add(
      LibraryNoteTitleChanged(noteId: widget.noteId, title: nextTitle),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<LibraryBloc, LibraryState>(
      listenWhen: (LibraryState previous, LibraryState current) {
        return previous.snapshotSaveAcknowledgement?.sequence !=
            current.snapshotSaveAcknowledgement?.sequence;
      },
      listener: (BuildContext context, LibraryState state) {
        _handleSnapshotSaveAcknowledgement(context, state);
      },
      child: PopScope<void>(
        canPop: false,
        onPopInvokedWithResult: (bool didPop, void result) {
          if (didPop) {
            return;
          }
          _saveAndPop();
        },
        child: BlankNoteWorkspaceScreen(
          title: _noteTitle,
          contextLabel: 'Library Note',
          onTitleChanged: _handleTitleChanged,
          useDocumentFirstShell: true,
          onBackRequested: () {
            _saveAndPop();
          },
        ),
      ),
    );
  }
}

/// Read-only snapshot extracted from the active workspace bloc.
class WorkspaceStateSnapshot {
  /// Creates a workspace state snapshot.
  const WorkspaceStateSnapshot({required this.document, required this.uiState});

  /// Extracts a workspace snapshot from the current bloc state.
  factory WorkspaceStateSnapshot.fromBloc(WorkspaceBloc workspaceBloc) {
    return WorkspaceStateSnapshot(
      document: workspaceBloc.state.activeSessionHandle?.controller.document,
      uiState: workspaceBloc.state.shellSnapshot,
    );
  }

  /// Active document carried by the workspace host.
  final InkNoteDocument? document;

  /// Low-frequency UI state mirrored from the workspace host.
  final InkEditorUiState? uiState;

  /// Returns whether the workspace currently has a restorable editor session.
  bool get isReady {
    return document != null && uiState != null;
  }
}
