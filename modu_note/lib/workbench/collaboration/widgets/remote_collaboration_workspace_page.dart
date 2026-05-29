import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:modu_note/editor_core/session/ink_editor_controller.dart';
import 'package:modu_note/workbench/collaboration/collaboration_defaults.dart';
import 'package:modu_note/workbench/collaboration/collaboration_models.dart';
import 'package:modu_note/workbench/collaboration/collaboration_session_coordinator.dart';
import 'package:modu_note/workbench/collaboration/widgets/collaboration_panel.dart';
import 'package:modu_note/workbench/collaboration/remote_collaboration_session_controller.dart';
import 'package:modu_note/workbench/library/library_bloc.dart';
import 'package:modu_note/workbench/library/library_event.dart';
import 'package:modu_note/workbench/library/library_models.dart';
import 'package:modu_note/workbench/library/library_state.dart';
import 'package:modu_note/workbench/library/widgets/library_visual_tokens.dart';
import 'package:modu_note/workbench/workspace/widgets/blank_note_workspace_screen.dart';
import 'package:modu_note/workbench/workspace/workspace_bloc.dart';
import 'package:modu_note/workbench/workspace/workspace_event.dart';
import 'package:modu_note/workbench/workspace/workspace_session_factory.dart';
import 'package:modu_note/workbench/workspace/workspace_session_handle.dart';

/// Route that owns a client-side remote collaboration workspace session.
class RemoteCollaborationWorkspacePage extends StatefulWidget {
  /// Creates a remote collaboration workspace page.
  RemoteCollaborationWorkspacePage({
    required this.roomId,
    super.key,
    this.coordinator,
    this.remoteSessionController,
  }) : assert(
         coordinator == null ||
             (remoteSessionController != null &&
                 identical(
                   coordinator.remoteSessionController,
                   remoteSessionController,
                 )),
         'Injected coordinators must be paired with the same remote session '
         'controller used for rendering.',
       );

  /// Creates a route for a client remote collaboration workspace.
  static Route<void> route({required String roomId}) {
    return MaterialPageRoute<void>(
      builder: (BuildContext context) {
        return RemoteCollaborationWorkspacePage(roomId: roomId);
      },
    );
  }

  /// Room identifier entered by the joining client.
  final String roomId;

  /// Optional coordinator override used by tests.
  final CollaborationSessionCoordinator? coordinator;

  /// Optional remote document controller override used by tests.
  final RemoteCollaborationSessionController? remoteSessionController;

  @override
  State<RemoteCollaborationWorkspacePage> createState() {
    return _RemoteCollaborationWorkspacePageState();
  }
}

class _RemoteCollaborationWorkspacePageState
    extends State<RemoteCollaborationWorkspacePage> {
  late final CollaborationSessionCoordinator _coordinator;
  late final RemoteCollaborationSessionController _remoteSessionController;
  late final bool _ownsCoordinator;
  late final bool _ownsRemoteSessionController;
  int _nextPersistenceRequestId = 0;
  int? _pendingPersistenceRequestId;
  int _lastDiagnosticSequence = 0;

  @override
  void initState() {
    super.initState();
    _ownsCoordinator = widget.coordinator == null;
    _ownsRemoteSessionController = widget.remoteSessionController == null;
    _remoteSessionController =
        widget.remoteSessionController ??
        RemoteCollaborationSessionController();
    _coordinator =
        widget.coordinator ??
        createDefaultCollaborationCoordinator(
          remoteSessionController: _remoteSessionController,
        );
    _coordinator.joinClientSession(roomId: widget.roomId);
  }

  @override
  void dispose() {
    if (_ownsCoordinator) {
      _coordinator.dispose();
    }
    if (_ownsRemoteSessionController) {
      _remoteSessionController.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final LibraryBloc? libraryBloc = _libraryBlocFromContext(context);
    final Widget scaffold = _buildScaffold(
      context,
      canPersistToLibrary: libraryBloc != null,
    );
    if (libraryBloc == null) {
      return scaffold;
    }
    return BlocListener<LibraryBloc, LibraryState>(
      bloc: libraryBloc,
      listenWhen: (LibraryState previous, LibraryState current) {
        return previous.remotePersistenceResult?.requestId !=
            current.remotePersistenceResult?.requestId;
      },
      listener: _handleRemotePersistenceResult,
      child: scaffold,
    );
  }

  /// Returns the ambient library bloc when this route is library-hosted.
  LibraryBloc? _libraryBlocFromContext(BuildContext context) {
    try {
      return context.read<LibraryBloc>();
    } catch (_) {
      return null;
    }
  }

  /// Builds the remote collaboration route scaffold.
  Widget _buildScaffold(
    BuildContext context, {
    required bool canPersistToLibrary,
  }) {
    return Scaffold(
      backgroundColor: LibraryVisualTokens.workbench,
      appBar: AppBar(
        backgroundColor: LibraryVisualTokens.workbenchPanel,
        foregroundColor: LibraryVisualTokens.ink,
        leading: IconButton(
          key: const Key('remote-collaboration-back-button'),
          tooltip: 'Leave session',
          onPressed: () {
            Navigator.of(context).pop();
          },
          icon: const Icon(Icons.arrow_back),
        ),
        title: const Text('Remote collaboration'),
      ),
      body: SafeArea(
        child: AnimatedBuilder(
          animation: Listenable.merge(<Listenable>[
            _coordinator,
            _remoteSessionController,
          ]),
          builder: (BuildContext context, Widget? child) {
            final CollaborationSessionState state = _coordinator.state;
            _showCollaborationDiagnosticIfNeeded(context, state);
            final RemoteCollaborationDocumentState remoteDocumentState =
                _remoteSessionController.state;
            final bool canPersistRemoteCopy =
                canPersistToLibrary &&
                remoteDocumentState.isReady &&
                _pendingPersistenceRequestId == null;
            return LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final _RemoteWorkspaceLayout layout =
                    _RemoteWorkspaceLayout.fromConstraints(constraints);
                return Padding(
                  padding: layout.outerPadding,
                  child: _RemoteWorkspaceSurface(
                    layout: layout,
                    sessionState: state,
                    remoteDocumentState: remoteDocumentState,
                    coordinator: _coordinator,
                    roomId: widget.roomId,
                    clientControls: remoteDocumentState.isReady
                        ? CollaborationClientSessionControls(
                            roomId: widget.roomId,
                            canPersistRemoteCopy: canPersistRemoteCopy,
                            onSaveCopyPressed: canPersistRemoteCopy
                                ? () {
                                    _persistRemoteCopy(
                                      LibraryRemoteNotePersistenceIntent
                                          .saveCopy,
                                    );
                                  }
                                : null,
                            onImportPressed: canPersistRemoteCopy
                                ? () {
                                    _persistRemoteCopy(
                                      LibraryRemoteNotePersistenceIntent.import,
                                    );
                                  }
                                : null,
                          )
                        : null,
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  /// Shows the latest non-fatal collaboration diagnostic once.
  void _showCollaborationDiagnosticIfNeeded(
    BuildContext context,
    CollaborationSessionState state,
  ) {
    final CollaborationException? diagnostic = state.diagnostic;
    if (diagnostic == null ||
        state.diagnosticSequence == _lastDiagnosticSequence) {
      return;
    }
    _lastDiagnosticSequence = state.diagnosticSequence;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(diagnostic.message)));
    });
  }

  /// Persists the latest valid remote document only after an explicit action.
  void _persistRemoteCopy(LibraryRemoteNotePersistenceIntent intent) {
    final LibraryNoteRestoreSnapshot? restoreSnapshot =
        _restoreSnapshotForCurrentRemoteState();
    if (restoreSnapshot == null || _pendingPersistenceRequestId != null) {
      return;
    }
    _nextPersistenceRequestId += 1;
    final int requestId = _nextPersistenceRequestId;
    setState(() {
      _pendingPersistenceRequestId = requestId;
    });
    context.read<LibraryBloc>().add(
      LibraryRemoteNotePersisted(
        requestId: requestId,
        restoreSnapshot: restoreSnapshot,
        sourceRoomId: widget.roomId,
        intent: intent,
      ),
    );
  }

  /// Handles success or failure after the library bloc finishes persistence.
  void _handleRemotePersistenceResult(
    BuildContext context,
    LibraryState state,
  ) {
    final LibraryRemotePersistenceResult? result =
        state.remotePersistenceResult;
    if (result == null || result.requestId != _pendingPersistenceRequestId) {
      return;
    }
    setState(() {
      _pendingPersistenceRequestId = null;
    });
    final bool didSucceed =
        result.status == LibraryRemotePersistenceStatus.success;
    final String message = didSucceed
        ? _successMessageForIntent(result.intent)
        : result.message ?? 'Remote session could not be saved.';
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
    context.read<LibraryBloc>().add(
      LibraryRemotePersistenceResultConsumed(requestId: result.requestId),
    );
  }

  /// Returns the user-facing success message for one persistence action.
  String _successMessageForIntent(LibraryRemoteNotePersistenceIntent intent) {
    return switch (intent) {
      LibraryRemoteNotePersistenceIntent.import =>
        'Imported remote session into your library.',
      LibraryRemoteNotePersistenceIntent.saveCopy =>
        'Saved a copy of the remote session.',
    };
  }

  /// Builds a library restore payload from the current remote canvas.
  LibraryNoteRestoreSnapshot? _restoreSnapshotForCurrentRemoteState() {
    final RemoteCollaborationDocumentState remoteState =
        _remoteSessionController.state;
    final InkEditorController? controller = remoteState.controller;
    if (!remoteState.isReady || controller == null) {
      return null;
    }
    return LibraryNoteRestoreSnapshot(
      document: controller.document,
      selectedTool: controller.selectedTool,
      selectedBrushStyle: controller.selectedBrushStyle,
      selectedEraserMode: controller.selectedEraserMode,
    );
  }
}

/// Responsive dimensions for the remote workspace route.
class _RemoteWorkspaceLayout {
  /// Creates a remote workspace layout token set.
  const _RemoteWorkspaceLayout({
    required this.outerPadding,
    required this.statusPadding,
  });

  /// Creates layout tokens from the available route constraints.
  factory _RemoteWorkspaceLayout.fromConstraints(BoxConstraints constraints) {
    final bool isCompact =
        constraints.maxWidth < 700 || constraints.maxHeight < 620;
    if (isCompact) {
      return const _RemoteWorkspaceLayout(
        outerPadding: EdgeInsets.all(12),
        statusPadding: EdgeInsets.all(20),
      );
    }
    return const _RemoteWorkspaceLayout(
      outerPadding: EdgeInsets.all(24),
      statusPadding: EdgeInsets.all(32),
    );
  }

  /// Outer route padding around the workspace.
  final EdgeInsets outerPadding;

  /// Padding around connection and document status copy.
  final EdgeInsets statusPadding;
}

/// Remote workspace surface that renders the connected host document.
class _RemoteWorkspaceSurface extends StatelessWidget {
  /// Creates a remote workspace surface.
  const _RemoteWorkspaceSurface({
    required this.layout,
    required this.sessionState,
    required this.remoteDocumentState,
    required this.coordinator,
    required this.roomId,
    required this.clientControls,
  });

  /// Responsive dimensions for this route.
  final _RemoteWorkspaceLayout layout;

  /// Current collaboration session state.
  final CollaborationSessionState sessionState;

  /// Current remote document state.
  final RemoteCollaborationDocumentState remoteDocumentState;

  /// Active collaboration session coordinator.
  final CollaborationSessionCoordinator coordinator;

  /// Room identifier shown by the editable note shell.
  final String roomId;

  /// Optional client controls forwarded into the editable note shell.
  final CollaborationClientSessionControls? clientControls;

  @override
  Widget build(BuildContext context) {
    final bool shouldShowStatus =
        remoteDocumentState.status == RemoteCollaborationDocumentStatus.error ||
        sessionState.status == CollaborationSessionStatus.error ||
        sessionState.status == CollaborationSessionStatus.closed ||
        !remoteDocumentState.isReady;
    return DecoratedBox(
      key: const Key('remote-collaboration-workspace'),
      decoration: BoxDecoration(
        color: LibraryVisualTokens.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: LibraryVisualTokens.border),
      ),
      child: shouldShowStatus
          ? _RemoteWorkspaceStatus(
              layout: layout,
              sessionState: sessionState,
              remoteDocumentState: remoteDocumentState,
            )
          : _RemoteEditableWorkspace(
              key: ValueKey<InkEditorController>(
                remoteDocumentState.controller!,
              ),
              controller: remoteDocumentState.controller!,
              coordinator: coordinator,
              roomId: roomId,
              clientControls: clientControls,
            ),
    );
  }
}

/// Editable joined-client workspace that reuses the normal note shell.
class _RemoteEditableWorkspace extends StatelessWidget {
  /// Creates an editable remote workspace shell.
  const _RemoteEditableWorkspace({
    required this.controller,
    required this.coordinator,
    required this.roomId,
    required this.clientControls,
    super.key,
  });

  /// Session-local editor controller seeded by the host snapshot.
  final InkEditorController controller;

  /// Active collaboration coordinator attached to the editor shell.
  final CollaborationSessionCoordinator coordinator;

  /// Collaboration room identifier.
  final String roomId;

  /// Client controls shown from the on-demand collaboration panel.
  final CollaborationClientSessionControls? clientControls;

  @override
  Widget build(BuildContext context) {
    return BlocProvider<WorkspaceBloc>(
      create: (BuildContext context) {
        return WorkspaceBloc(
          sessionFactory: createDefaultWorkspaceSession,
          initialSessionHandle: WorkspaceSessionHandle.borrowed(
            controller: controller,
            eventRuntime: controller.eventRuntime,
          ),
        )..add(const WorkspaceStarted());
      },
      child: BlankNoteWorkspaceScreen(
        key: const Key('remote-collaboration-editable-workspace'),
        title: 'Remote collaboration',
        contextLabel: 'Room $roomId',
        collaborationCoordinator: coordinator,
        collaborationClientControls: clientControls,
        useDocumentFirstShell: true,
      ),
    );
  }
}

/// Empty, waiting, disconnected, and error state for the remote workspace.
class _RemoteWorkspaceStatus extends StatelessWidget {
  /// Creates a remote workspace status panel.
  const _RemoteWorkspaceStatus({
    required this.layout,
    required this.sessionState,
    required this.remoteDocumentState,
  });

  /// Responsive dimensions for this route.
  final _RemoteWorkspaceLayout layout;

  /// Current collaboration session state.
  final CollaborationSessionState sessionState;

  /// Current remote document state.
  final RemoteCollaborationDocumentState remoteDocumentState;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: layout.statusPadding,
      child: Center(
        child: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Icon(
                  Icons.draw_outlined,
                  size: 40,
                  color: LibraryVisualTokens.accent,
                ),
                const SizedBox(height: 12),
                Text(
                  _title,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: LibraryVisualTokens.ink,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _body,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: LibraryVisualTokens.mutedInk,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String get _title {
    if (remoteDocumentState.status == RemoteCollaborationDocumentStatus.error) {
      return 'Remote document is out of sync.';
    }
    if (sessionState.status == CollaborationSessionStatus.closed) {
      return 'Remote session closed.';
    }
    if (sessionState.status == CollaborationSessionStatus.error) {
      return 'Remote session failed.';
    }
    return 'Waiting for host document.';
  }

  String get _body {
    final CollaborationException? documentError = remoteDocumentState.error;
    if (documentError != null) {
      return documentError.message;
    }
    final CollaborationException? sessionError = sessionState.error;
    if (sessionError != null) {
      return sessionError.message;
    }
    return 'Connected clients stay separate from local notes until a copy is saved.';
  }
}
