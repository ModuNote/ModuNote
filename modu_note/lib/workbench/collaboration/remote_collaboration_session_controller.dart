import 'package:flutter/foundation.dart';
import 'package:modu_note/editor_core/domain/commands/ink_editor_command_result.dart';
import 'package:modu_note/editor_core/domain/entities/ink_note_document.dart';
import 'package:modu_note/editor_core/domain/entities/ink_page.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_public_event.dart';
import 'package:modu_note/editor_core/session/ink_editor_controller.dart';
import 'package:modu_note/workbench/collaboration/collaboration_models.dart';

/// Document readiness for a joined remote collaboration session.
enum RemoteCollaborationDocumentStatus {
  /// The client is connected but has not received a valid host snapshot.
  waitingSnapshot,

  /// A host snapshot has been applied and the remote document can render.
  ready,

  /// The remote document pipeline rejected a snapshot or command.
  error,
}

/// Immutable UI-facing state for the remote collaboration document.
class RemoteCollaborationDocumentState {
  /// Creates a remote document state snapshot.
  const RemoteCollaborationDocumentState({
    required this.status,
    this.controller,
    this.documentId,
    this.activePageId,
    this.currentRevision,
    this.error,
  });

  /// Initial waiting state before a snapshot is applied.
  static const RemoteCollaborationDocumentState waitingSnapshot =
      RemoteCollaborationDocumentState(
        status: RemoteCollaborationDocumentStatus.waitingSnapshot,
      );

  /// Current remote document readiness.
  final RemoteCollaborationDocumentStatus status;

  /// Session-local editor controller used to render the remote document.
  final InkEditorController? controller;

  /// Active remote document identifier.
  final String? documentId;

  /// Active remote page identifier.
  final String? activePageId;

  /// Latest accepted remote document revision.
  final int? currentRevision;

  /// Last structured document pipeline error.
  final CollaborationException? error;

  /// Whether a valid snapshot has been applied.
  bool get isReady {
    return status == RemoteCollaborationDocumentStatus.ready &&
        controller != null;
  }
}

/// Applies remote snapshots and commands into session-local editor state.
class RemoteCollaborationSessionController extends ChangeNotifier {
  /// Creates a remote collaboration session controller.
  RemoteCollaborationSessionController();

  RemoteCollaborationDocumentState _state =
      RemoteCollaborationDocumentState.waitingSnapshot;
  final Set<String> _acceptedCommandIds = <String>{};

  /// Current UI-facing remote document state.
  RemoteCollaborationDocumentState get state {
    return _state;
  }

  /// Applies the first or replacement host document snapshot.
  bool applySnapshot(CollaborationDocumentSnapshotEnvelope snapshot) {
    try {
      final InkNoteDocument document = snapshot.toDocument();
      if (!_containsPage(document: document, pageId: snapshot.activePageId)) {
        _setError(
          const CollaborationException(
            code: CollaborationErrorCode.wrongPage,
            message: 'Snapshot active page does not exist in the document.',
          ),
        );
        return false;
      }

      final InkEditorController controller = InkEditorController(
        initialDocument: document,
        rawTraceCaptureEnabled: true,
      );
      controller.selectPage(
        pageId: snapshot.activePageId,
        source: 'collaboration.snapshot',
      );
      _state.controller?.dispose();
      _acceptedCommandIds.clear();
      _state = RemoteCollaborationDocumentState(
        status: RemoteCollaborationDocumentStatus.ready,
        controller: controller,
        documentId: snapshot.documentId,
        activePageId: snapshot.activePageId,
        currentRevision: snapshot.revision,
      );
      notifyListeners();
      return true;
    } on CollaborationException catch (error) {
      _setError(error);
      return false;
    } catch (_) {
      _setError(
        const CollaborationException(
          code: CollaborationErrorCode.invalidPayload,
          message: 'Remote document snapshot could not be applied.',
        ),
      );
      return false;
    }
  }

  /// Applies one durable remote command after snapshot validation.
  bool applyCommand(CollaborationCommandEnvelope command) {
    final RemoteCollaborationDocumentState currentState = _state;
    final InkEditorController? controller = currentState.controller;
    if (controller == null || !currentState.isReady) {
      _setError(
        const CollaborationException(
          code: CollaborationErrorCode.missingSnapshot,
          message: 'Remote command arrived before a valid document snapshot.',
        ),
      );
      return false;
    }
    final InkEditorPublicEvent event;
    try {
      event = InkEditorPublicEvent.fromJson(command.payload);
    } catch (_) {
      _setError(
        const CollaborationException(
          code: CollaborationErrorCode.invalidPayload,
          message: 'Remote command payload is not a valid editor event.',
        ),
      );
      return false;
    }

    final CollaborationException? validationError = _validateCommand(
      command: command,
      currentState: currentState,
      event: event,
      document: controller.document,
    );
    if (validationError != null) {
      _setError(validationError);
      return false;
    }

    final InkEditorCommandResult result = controller.applyAuthoritativeEvent(
      event: event,
    );
    if (!result.isApplied) {
      _setError(
        CollaborationException(
          code: CollaborationErrorCode.invalidPayload,
          message: result.message ?? 'Remote command was rejected by editor.',
        ),
      );
      return false;
    }

    _acceptedCommandIds.add(command.commandId);
    _state = RemoteCollaborationDocumentState(
      status: RemoteCollaborationDocumentStatus.ready,
      controller: controller,
      documentId: currentState.documentId,
      activePageId: controller.activePageId,
      currentRevision: command.baseRevision,
    );
    notifyListeners();
    return true;
  }

  /// Clears the remote session document and returns to waiting state.
  void clear() {
    _state.controller?.dispose();
    _acceptedCommandIds.clear();
    _state = RemoteCollaborationDocumentState.waitingSnapshot;
    notifyListeners();
  }

  /// Marks the remote document pipeline as failed without clearing the document.
  void markError(CollaborationException error) {
    _setError(error);
  }

  @override
  void dispose() {
    _state.controller?.dispose();
    super.dispose();
  }

  CollaborationException? _validateCommand({
    required CollaborationCommandEnvelope command,
    required RemoteCollaborationDocumentState currentState,
    required InkEditorPublicEvent event,
    required InkNoteDocument document,
  }) {
    if (_acceptedCommandIds.contains(command.commandId)) {
      return const CollaborationException(
        code: CollaborationErrorCode.duplicateCommand,
        message: 'Duplicate remote command was rejected.',
      );
    }
    if (command.documentId != currentState.documentId) {
      return const CollaborationException(
        code: CollaborationErrorCode.wrongDocument,
        message: 'Remote command targeted a different document.',
      );
    }
    if (!_eventMetadataMatchesCommand(command: command, event: event)) {
      return const CollaborationException(
        code: CollaborationErrorCode.invalidPayload,
        message: 'Remote command metadata does not match its editor event.',
      );
    }
    if (event.documentRevision == null ||
        event.documentRevision != command.baseRevision) {
      return const CollaborationException(
        code: CollaborationErrorCode.staleRevision,
        message:
            'Remote command envelope revision does not match editor event.',
      );
    }
    final int expectedRevision = (currentState.currentRevision ?? 0) + 1;
    if (command.baseRevision != expectedRevision) {
      return const CollaborationException(
        code: CollaborationErrorCode.staleRevision,
        message: 'Remote command revision is not the next accepted revision.',
      );
    }
    final String targetPageId = _targetPageId(command: command, event: event);
    if (_requiresExistingPage(event) &&
        targetPageId.isNotEmpty &&
        !_containsPage(document: document, pageId: targetPageId)) {
      return const CollaborationException(
        code: CollaborationErrorCode.wrongPage,
        message: 'Remote command targeted a page that is not in the document.',
      );
    }
    return null;
  }

  /// Returns whether command envelope metadata agrees with its editor event.
  bool _eventMetadataMatchesCommand({
    required CollaborationCommandEnvelope command,
    required InkEditorPublicEvent event,
  }) {
    final String? eventDocumentId = event.entityIds['documentId'];
    if (eventDocumentId != null && eventDocumentId != command.documentId) {
      return false;
    }
    final String? eventPageId = event.entityIds['pageId'];
    return command.pageId.isEmpty ||
        eventPageId == null ||
        eventPageId == command.pageId;
  }

  /// Resolves the page identifier that should be validated for the command.
  String _targetPageId({
    required CollaborationCommandEnvelope command,
    required InkEditorPublicEvent event,
  }) {
    if (command.pageId.isNotEmpty) {
      return command.pageId;
    }
    return event.entityIds['pageId'] ?? '';
  }

  /// Returns whether this event type must reference a page that already exists.
  bool _requiresExistingPage(InkEditorPublicEvent event) {
    return switch (event.eventName) {
      'page.created' => false,
      'page.reordered' => false,
      'document.metadata.updated' => false,
      'document.saved' => false,
      'pdf.exported' => false,
      _ => true,
    };
  }

  /// Returns whether the document currently contains the supplied page.
  bool _containsPage({
    required InkNoteDocument document,
    required String pageId,
  }) {
    return document.pages.any((InkPage page) {
      return page.id == pageId;
    });
  }

  /// Stores a structured remote document error for UI and diagnostics.
  void _setError(CollaborationException error) {
    _state = RemoteCollaborationDocumentState(
      status: RemoteCollaborationDocumentStatus.error,
      controller: _state.controller,
      documentId: _state.documentId,
      activePageId: _state.activePageId,
      currentRevision: _state.currentRevision,
      error: error,
    );
    notifyListeners();
  }
}
