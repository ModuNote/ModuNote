import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/editor_core/domain/entities/ink_brush_style.dart';
import 'package:modu_note/editor_core/domain/entities/ink_note_document.dart';
import 'package:modu_note/editor_core/domain/entities/ink_page.dart';
import 'package:modu_note/editor_core/domain/entities/ink_stroke.dart';
import 'package:modu_note/editor_core/domain/entities/ink_stroke_point.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_event_scope.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_public_event.dart';
import 'package:modu_note/workbench/collaboration/collaboration_models.dart';
import 'package:modu_note/workbench/collaboration/remote_collaboration_session_controller.dart';

void main() {
  group('RemoteCollaborationSessionController', () {
    test('applies snapshot into a session-local document', () {
      final RemoteCollaborationSessionController controller =
          RemoteCollaborationSessionController();
      addTearDown(controller.dispose);

      final bool applied = controller.applySnapshot(_snapshot());

      expect(applied, isTrue);
      expect(controller.state.status, RemoteCollaborationDocumentStatus.ready);
      expect(controller.state.controller?.document.id, 'doc-1');
      expect(controller.state.currentRevision, 0);
    });

    test('rejects command before snapshot without accepting command id', () {
      final RemoteCollaborationSessionController controller =
          RemoteCollaborationSessionController();
      addTearDown(controller.dispose);

      final bool rejectedBeforeSnapshot = controller.applyCommand(
        _command(commandId: 'cmd-1', revision: 1),
      );
      final bool snapshotApplied = controller.applySnapshot(_snapshot());
      final bool appliedAfterSnapshot = controller.applyCommand(
        _command(commandId: 'cmd-1', revision: 1),
      );

      expect(rejectedBeforeSnapshot, isFalse);
      expect(controller.state.error?.code, isNull);
      expect(snapshotApplied, isTrue);
      expect(appliedAfterSnapshot, isTrue);
      expect(controller.state.controller?.currentPage.strokes, hasLength(1));
    });

    test('rejects duplicate command ids after successful apply', () {
      final RemoteCollaborationSessionController controller =
          RemoteCollaborationSessionController();
      addTearDown(controller.dispose);

      controller.applySnapshot(_snapshot());

      final bool firstApply = controller.applyCommand(
        _command(commandId: 'cmd-1', revision: 1),
      );
      final bool secondApply = controller.applyCommand(
        _command(commandId: 'cmd-1', revision: 2),
      );

      expect(firstApply, isTrue);
      expect(secondApply, isFalse);
      expect(
        controller.state.error?.code,
        CollaborationErrorCode.duplicateCommand,
      );
      expect(controller.state.controller?.currentPage.strokes, hasLength(1));
    });

    test('rejects stale and wrong-document commands', () {
      final RemoteCollaborationSessionController controller =
          RemoteCollaborationSessionController();
      addTearDown(controller.dispose);

      controller.applySnapshot(_snapshot());

      final bool staleApply = controller.applyCommand(
        _command(commandId: 'cmd-stale', revision: 0),
      );
      expect(staleApply, isFalse);
      expect(
        controller.state.error?.code,
        CollaborationErrorCode.staleRevision,
      );

      controller.applySnapshot(_snapshot());
      final bool wrongDocumentApply = controller.applyCommand(
        _command(
          commandId: 'cmd-wrong-document',
          revision: 1,
          documentId: 'doc-other',
        ),
      );
      expect(wrongDocumentApply, isFalse);
      expect(
        controller.state.error?.code,
        CollaborationErrorCode.wrongDocument,
      );
    });

    test('rejects command envelope and event revision mismatches', () {
      final RemoteCollaborationSessionController controller =
          RemoteCollaborationSessionController();
      addTearDown(controller.dispose);

      controller.applySnapshot(_snapshot());

      final bool mismatchedApply = controller.applyCommand(
        _command(
          commandId: 'cmd-revision-mismatch',
          revision: 1,
          eventRevision: 100,
        ),
      );

      expect(mismatchedApply, isFalse);
      expect(
        controller.state.error?.code,
        CollaborationErrorCode.staleRevision,
      );
      expect(controller.state.currentRevision, 0);
      expect(controller.state.controller?.documentRevision, 0);

      final bool snapshotApplied = controller.applySnapshot(_snapshot());
      final bool retryApplied = controller.applyCommand(
        _command(commandId: 'cmd-revision-mismatch', revision: 1),
      );

      expect(snapshotApplied, isTrue);
      expect(retryApplied, isTrue);
      expect(controller.state.currentRevision, 1);
    });

    test('applies commands for existing inactive pages', () {
      final RemoteCollaborationSessionController controller =
          RemoteCollaborationSessionController();
      addTearDown(controller.dispose);

      controller.applySnapshot(_snapshot(document: _twoPageDocument()));

      final bool applied = controller.applyCommand(
        _command(commandId: 'cmd-page-2', revision: 1, pageId: 'page-2'),
      );

      final InkPage pageTwo = controller.state.controller!.document.pages
          .firstWhere((InkPage page) => page.id == 'page-2');
      expect(applied, isTrue);
      expect(controller.state.activePageId, 'page-1');
      expect(pageTwo.strokes, hasLength(1));
    });

    test('rejects commands for missing pages when event requires a page', () {
      final RemoteCollaborationSessionController controller =
          RemoteCollaborationSessionController();
      addTearDown(controller.dispose);

      controller.applySnapshot(_snapshot());

      final bool applied = controller.applyCommand(
        _command(commandId: 'cmd-missing-page', revision: 1, pageId: 'page-2'),
      );

      expect(applied, isFalse);
      expect(controller.state.error?.code, CollaborationErrorCode.wrongPage);
      expect(controller.state.controller?.document.pages, hasLength(1));
    });

    test('applies page creation commands before the page exists', () {
      final RemoteCollaborationSessionController controller =
          RemoteCollaborationSessionController();
      addTearDown(controller.dispose);

      controller.applySnapshot(_snapshot());

      final bool applied = controller.applyCommand(
        _pageCreatedCommand(commandId: 'cmd-create-page', revision: 1),
      );

      expect(applied, isTrue);
      expect(
        controller.state.controller?.document.pages.map(
          (InkPage page) => page.id,
        ),
        contains('page-2'),
      );
      expect(controller.state.currentRevision, 1);
    });

    test('clear returns the controller to waiting snapshot state', () {
      final RemoteCollaborationSessionController controller =
          RemoteCollaborationSessionController();
      addTearDown(controller.dispose);

      controller.applySnapshot(_snapshot());
      controller.applyCommand(_command(commandId: 'cmd-1', revision: 1));

      controller.clear();

      expect(
        controller.state.status,
        RemoteCollaborationDocumentStatus.waitingSnapshot,
      );
      expect(controller.state.controller, isNull);
      expect(
        controller.applyCommand(_command(commandId: 'cmd-1', revision: 1)),
        isFalse,
      );
    });
  });
}

CollaborationDocumentSnapshotEnvelope _snapshot({InkNoteDocument? document}) {
  final InkNoteDocument snapshotDocument =
      document ??
      InkNoteDocument.empty(documentId: 'doc-1', firstPageId: 'page-1');
  return CollaborationDocumentSnapshotEnvelope.fromDocument(
    messageId: 'snapshot-message-1',
    snapshotId: 'snapshot-1',
    document: snapshotDocument,
    activePageId: 'page-1',
    revision: 0,
    sentAt: DateTime.utc(2026, 5, 27, 12),
  );
}

InkNoteDocument _twoPageDocument() {
  return InkNoteDocument(
    id: 'doc-1',
    schemaVersion: 1,
    pages: <InkPage>[
      InkPage(id: 'page-1', strokes: const <InkStroke>[]),
      InkPage(id: 'page-2', strokes: const <InkStroke>[]),
    ],
  );
}

CollaborationCommandEnvelope _command({
  required String commandId,
  required int revision,
  String documentId = 'doc-1',
  String pageId = 'page-1',
  int? eventRevision,
}) {
  final InkStroke stroke = InkStroke(
    id: 'stroke-$commandId',
    createdAt: DateTime.utc(2026, 5, 27, 12),
    brushStyle: const InkBrushStyle.pen(),
    points: const <InkStrokePoint>[
      InkStrokePoint(
        x: 10,
        y: 10,
        timeOffset: Duration.zero,
        pressure: 1,
        tilt: 0,
        orientation: 0,
      ),
      InkStrokePoint(
        x: 24,
        y: 32,
        timeOffset: Duration(milliseconds: 8),
        pressure: 1,
        tilt: 0,
        orientation: 0,
      ),
    ],
  );
  final InkEditorPublicEvent event = InkEditorPublicEvent(
    eventId: commandId,
    eventName: 'stroke.committed',
    eventVersion: 1,
    eventScope: InkEditorEventScope.document,
    entityIds: <String, String>{'documentId': documentId, 'pageId': pageId},
    occurredAt: DateTime.utc(2026, 5, 27, 12),
    source: 'collaboration.remote',
    documentRevision: eventRevision ?? revision,
    payload: <String, Object?>{'stroke': stroke.toJson()},
  );
  return CollaborationCommandEnvelope(
    messageId: 'message-$commandId',
    commandId: commandId,
    originPeerId: 'peer-host',
    interactionId: 'interaction-1',
    finalizesInteractionId: 'interaction-1',
    documentId: documentId,
    pageId: pageId,
    baseRevision: revision,
    payload: event.toJson(),
  );
}

CollaborationCommandEnvelope _pageCreatedCommand({
  required String commandId,
  required int revision,
}) {
  final InkPage page = InkPage(id: 'page-2', strokes: const <InkStroke>[]);
  final InkEditorPublicEvent event = InkEditorPublicEvent(
    eventId: commandId,
    eventName: 'page.created',
    eventVersion: 1,
    eventScope: InkEditorEventScope.document,
    entityIds: const <String, String>{
      'documentId': 'doc-1',
      'pageId': 'page-2',
    },
    occurredAt: DateTime.utc(2026, 5, 27, 12),
    source: 'collaboration.remote',
    documentRevision: revision,
    payload: <String, Object?>{
      'page': page.toJson(),
      'pageOrder': const <String>['page-1', 'page-2'],
    },
  );
  return CollaborationCommandEnvelope(
    messageId: 'message-$commandId',
    commandId: commandId,
    originPeerId: 'peer-host',
    interactionId: 'interaction-1',
    finalizesInteractionId: null,
    documentId: 'doc-1',
    pageId: 'page-2',
    baseRevision: revision,
    payload: event.toJson(),
  );
}
