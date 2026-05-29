import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/editor_core/domain/entities/ink_brush_style.dart';
import 'package:modu_note/editor_core/domain/entities/ink_stroke.dart';
import 'package:modu_note/editor_core/domain/entities/ink_stroke_point.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_event_scope.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_public_event.dart';
import 'package:modu_note/editor_core/session/ink_editor_controller.dart';
import 'package:modu_note/workbench/collaboration/collaboration_defaults.dart';
import 'package:modu_note/workbench/collaboration/collaboration_message_codec.dart';
import 'package:modu_note/workbench/collaboration/collaboration_models.dart';
import 'package:modu_note/workbench/collaboration/collaboration_session_coordinator.dart';
import 'package:modu_note/workbench/collaboration/peer_transport.dart';
import 'package:modu_note/workbench/collaboration/remote_collaboration_session_controller.dart';
import 'package:modu_note/workbench/collaboration/signaling_client.dart';
import 'package:modu_note/workbench/collaboration/widgets/remote_collaboration_workspace_page.dart';
import 'package:modu_note/workbench/collection/collection_models.dart';
import 'package:modu_note/workbench/collection/collection_repository.dart';
import 'package:modu_note/workbench/library/library_bloc.dart';
import 'package:modu_note/workbench/library/library_event.dart';
import 'package:modu_note/workbench/library/library_models.dart';
import 'package:modu_note/workbench/library/library_state.dart';

void main() {
  group('RemoteCollaborationWorkspacePage', () {
    test('requires injected coordinators to share a remote controller', () {
      final CollaborationSessionCoordinator coordinator =
          createDefaultCollaborationCoordinator();
      addTearDown(coordinator.dispose);

      expect(
        () => RemoteCollaborationWorkspacePage(
          roomId: 'room-1',
          coordinator: coordinator,
        ),
        throwsAssertionError,
      );
    });

    test('accepts paired injected coordinator and remote controller', () {
      final RemoteCollaborationSessionController remoteController =
          RemoteCollaborationSessionController();
      final CollaborationSessionCoordinator coordinator =
          createDefaultCollaborationCoordinator(
            remoteSessionController: remoteController,
          );
      addTearDown(coordinator.dispose);
      addTearDown(remoteController.dispose);

      expect(
        () => RemoteCollaborationWorkspacePage(
          roomId: 'room-1',
          coordinator: coordinator,
          remoteSessionController: remoteController,
        ),
        returnsNormally,
      );
    });

    test('rejects mismatched injected coordinator and remote controller', () {
      final RemoteCollaborationSessionController coordinatorController =
          RemoteCollaborationSessionController();
      final RemoteCollaborationSessionController renderController =
          RemoteCollaborationSessionController();
      addTearDown(coordinatorController.dispose);
      addTearDown(renderController.dispose);
      final CollaborationSessionCoordinator coordinator =
          createDefaultCollaborationCoordinator(
            remoteSessionController: coordinatorController,
          );
      addTearDown(coordinator.dispose);

      expect(
        () => RemoteCollaborationWorkspacePage(
          roomId: 'room-1',
          coordinator: coordinator,
          remoteSessionController: renderController,
        ),
        throwsAssertionError,
      );
    });

    testWidgets('shows waiting snapshot state before host document arrives', (
      WidgetTester tester,
    ) async {
      final RemoteCollaborationSessionController remoteController =
          RemoteCollaborationSessionController();
      addTearDown(remoteController.dispose);
      final CollaborationSessionCoordinator coordinator =
          CollaborationSessionCoordinator(
            signalingClient: _FakeSignalingClient(),
            transportFactory: _FakePeerTransportFactory(),
            remoteSessionController: remoteController,
          );
      addTearDown(coordinator.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: RemoteCollaborationWorkspacePage(
            roomId: 'room-1',
            coordinator: coordinator,
            remoteSessionController: remoteController,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Waiting for host document.'), findsOneWidget);
      expect(
        find.byKey(const Key('remote-collaboration-editable-workspace')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('remote-collaboration-save-copy-button')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('remote-collaboration-import-button')),
        findsNothing,
      );
    });

    testWidgets(
      'enables local persistence only after a valid remote snapshot',
      (WidgetTester tester) async {
        final _RecordingCollectionRepository repository =
            _RecordingCollectionRepository();
        final LibraryBloc libraryBloc = LibraryBloc(
          collectionRepository: repository,
          now: () => DateTime.utc(2026, 5, 27, 12),
        );
        addTearDown(libraryBloc.close);
        libraryBloc.add(const LibraryStarted());
        await _drainWidgetAsyncWork(tester);
        final RemoteCollaborationSessionController remoteController =
            RemoteCollaborationSessionController();
        addTearDown(remoteController.dispose);
        final CollaborationSessionCoordinator coordinator =
            CollaborationSessionCoordinator(
              signalingClient: _FakeSignalingClient(),
              transportFactory: _FakePeerTransportFactory(),
              remoteSessionController: remoteController,
            );
        addTearDown(coordinator.dispose);
        final InkEditorController hostController = InkEditorController();
        addTearDown(hostController.dispose);

        await tester.pumpWidget(
          BlocProvider<LibraryBloc>.value(
            value: libraryBloc,
            child: MaterialApp(
              home: RemoteCollaborationWorkspacePage(
                roomId: 'room-1',
                coordinator: coordinator,
                remoteSessionController: remoteController,
              ),
            ),
          ),
        );
        await tester.pump();

        final Finder saveCopyButton = find.byKey(
          const Key('remote-collaboration-save-copy-button'),
        );
        final Finder importButton = find.byKey(
          const Key('remote-collaboration-import-button'),
        );
        expect(saveCopyButton, findsNothing);
        expect(importButton, findsNothing);
        expect(repository.saveCount, 0);

        remoteController.applySnapshot(
          CollaborationDocumentSnapshotEnvelope.fromDocument(
            messageId: 'snapshot-message-1',
            snapshotId: 'snapshot-1',
            document: hostController.document,
            activePageId: hostController.activePageId,
            revision: hostController.documentRevision,
            sentAt: DateTime.utc(2026, 5, 27, 12),
          ),
        );
        await tester.pump();

        expect(repository.saveCount, 0);
        expect(
          find.byKey(const Key('remote-collaboration-editable-workspace')),
          findsOneWidget,
        );
        expect(saveCopyButton, findsNothing);
        expect(importButton, findsNothing);

        await _openCollaborationPanel(tester);

        expect(find.text('Room code'), findsOneWidget);
        expect(find.text('room-1'), findsOneWidget);
        expect(find.text('Peer'), findsOneWidget);
        expect(
          find.byKey(const Key('collaboration-create-room-button')),
          findsNothing,
        );
        expect(
          tester.widget<OutlinedButton>(saveCopyButton).onPressed,
          isNotNull,
        );
        expect(tester.widget<FilledButton>(importButton).onPressed, isNotNull);
      },
    );

    testWidgets('keeps the remote canvas visible in a compact viewport', (
      WidgetTester tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final RemoteCollaborationSessionController remoteController =
          RemoteCollaborationSessionController();
      addTearDown(remoteController.dispose);
      final CollaborationSessionCoordinator coordinator =
          CollaborationSessionCoordinator(
            signalingClient: _FakeSignalingClient(),
            transportFactory: _FakePeerTransportFactory(),
            remoteSessionController: remoteController,
          );
      addTearDown(coordinator.dispose);
      final InkEditorController hostController = InkEditorController();
      addTearDown(hostController.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: RemoteCollaborationWorkspacePage(
            roomId: 'room-compact-1234567890',
            coordinator: coordinator,
            remoteSessionController: remoteController,
          ),
        ),
      );
      await tester.pump();
      remoteController.applySnapshot(
        CollaborationDocumentSnapshotEnvelope.fromDocument(
          messageId: 'snapshot-message-1',
          snapshotId: 'snapshot-1',
          document: hostController.document,
          activePageId: hostController.activePageId,
          revision: hostController.documentRevision,
          sentAt: DateTime.utc(2026, 5, 27, 12),
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const Key('remote-collaboration-editable-workspace')),
        findsOneWidget,
      );
    });

    testWidgets('shows session error status instead of stale ready canvas', (
      WidgetTester tester,
    ) async {
      final RemoteCollaborationSessionController remoteController =
          RemoteCollaborationSessionController();
      addTearDown(remoteController.dispose);
      final CollaborationSessionCoordinator coordinator =
          CollaborationSessionCoordinator(
            signalingClient: _FailingSignalingClient(),
            transportFactory: _FakePeerTransportFactory(),
            remoteSessionController: remoteController,
          );
      addTearDown(coordinator.dispose);
      final InkEditorController hostController = InkEditorController();
      addTearDown(hostController.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: RemoteCollaborationWorkspacePage(
            roomId: 'room-1',
            coordinator: coordinator,
            remoteSessionController: remoteController,
          ),
        ),
      );
      await tester.pump();
      remoteController.applySnapshot(
        CollaborationDocumentSnapshotEnvelope.fromDocument(
          messageId: 'snapshot-message-1',
          snapshotId: 'snapshot-1',
          document: hostController.document,
          activePageId: hostController.activePageId,
          revision: hostController.documentRevision,
          sentAt: DateTime.utc(2026, 5, 27, 12),
        ),
      );
      await tester.pump();

      await tester.pump(const Duration(milliseconds: 1));

      expect(find.text('Remote session failed.'), findsOneWidget);
      expect(
        find.byKey(const Key('remote-collaboration-editable-workspace')),
        findsNothing,
      );
    });

    testWidgets('shows closed status instead of stale ready canvas', (
      WidgetTester tester,
    ) async {
      final RemoteCollaborationSessionController remoteController =
          RemoteCollaborationSessionController();
      addTearDown(remoteController.dispose);
      final _StatefulFakeCoordinator coordinator = _StatefulFakeCoordinator(
        remoteSessionController: remoteController,
      );
      addTearDown(coordinator.dispose);
      final InkEditorController hostController = InkEditorController();
      addTearDown(hostController.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: RemoteCollaborationWorkspacePage(
            roomId: 'room-1',
            coordinator: coordinator,
            remoteSessionController: remoteController,
          ),
        ),
      );
      await tester.pump();
      remoteController.applySnapshot(
        CollaborationDocumentSnapshotEnvelope.fromDocument(
          messageId: 'snapshot-message-1',
          snapshotId: 'snapshot-1',
          document: hostController.document,
          activePageId: hostController.activePageId,
          revision: hostController.documentRevision,
          sentAt: DateTime.utc(2026, 5, 27, 12),
        ),
      );
      await tester.pump();

      expect(
        find.byKey(const Key('remote-collaboration-editable-workspace')),
        findsOneWidget,
      );

      coordinator.setState(
        const CollaborationSessionState(
          status: CollaborationSessionStatus.closed,
        ),
      );
      await tester.pump();

      expect(find.text('Remote session closed.'), findsOneWidget);
      expect(
        find.byKey(const Key('remote-collaboration-editable-workspace')),
        findsNothing,
      );
    });

    testWidgets(
      'renders realtime preview until the durable command finalizes it',
      (WidgetTester tester) async {
        final RemoteCollaborationSessionController remoteController =
            RemoteCollaborationSessionController();
        addTearDown(remoteController.dispose);
        final _FakePeerTransportFactory transportFactory =
            _FakePeerTransportFactory();
        final CollaborationSessionCoordinator coordinator =
            CollaborationSessionCoordinator(
              signalingClient: _FakeSignalingClient(),
              transportFactory: transportFactory,
              remoteSessionController: remoteController,
            );
        addTearDown(coordinator.dispose);
        final InkEditorController hostController = InkEditorController();
        addTearDown(hostController.dispose);
        const CollaborationMessageCodec codec = CollaborationMessageCodec();

        await tester.pumpWidget(
          MaterialApp(
            home: RemoteCollaborationWorkspacePage(
              roomId: 'room-1',
              coordinator: coordinator,
              remoteSessionController: remoteController,
            ),
          ),
        );
        await tester.pumpAndSettle();
        remoteController.applySnapshot(
          CollaborationDocumentSnapshotEnvelope.fromDocument(
            messageId: 'snapshot-message-1',
            snapshotId: 'snapshot-1',
            document: hostController.document,
            activePageId: hostController.activePageId,
            revision: hostController.documentRevision,
            sentAt: DateTime.utc(2026, 5, 27, 12),
          ),
        );
        await tester.pump();

        expect(
          find.byKey(const Key('remote-collaboration-preview-overlay')),
          findsNothing,
        );

        transportFactory.lastTransport.addRealtimeMessage(
          codec.encodePreviewSample(
            CollaborationPreviewSample(
              messageId: 'preview-wrong-document',
              interactionId: 'interaction-wrong-document',
              seq: 1,
              documentId: 'other-document',
              pageId: hostController.activePageId,
              x: 18,
              y: 24,
              sentAt: DateTime.utc(2026, 5, 27, 12),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 1));

        expect(
          find.byKey(const Key('remote-collaboration-preview-overlay')),
          findsNothing,
        );

        transportFactory.lastTransport.addRealtimeMessage(
          codec.encodePreviewSample(
            CollaborationPreviewSample(
              messageId: 'preview-wrong-page',
              interactionId: 'interaction-wrong-page',
              seq: 1,
              documentId: hostController.document.id,
              pageId: 'other-page',
              x: 20,
              y: 28,
              sentAt: DateTime.utc(2026, 5, 27, 12),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 1));

        expect(
          find.byKey(const Key('remote-collaboration-preview-overlay')),
          findsNothing,
        );

        transportFactory.lastTransport.addRealtimeMessage(
          codec.encodePreviewSample(
            CollaborationPreviewSample(
              messageId: 'preview-1',
              interactionId: 'interaction-1',
              seq: 1,
              documentId: hostController.document.id,
              pageId: hostController.activePageId,
              x: 24,
              y: 32,
              sentAt: DateTime.utc(2026, 5, 27, 12),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 1));

        expect(
          coordinator.remotePreviewStore.latestSamples,
          contains('interaction-1'),
        );
        expect(
          find.byKey(const Key('remote-collaboration-preview-overlay')),
          findsOneWidget,
        );

        transportFactory.lastTransport.addCommandMessage(
          codec.encodeCommandEnvelope(
            _strokeCommand(
              documentId: hostController.document.id,
              pageId: hostController.activePageId,
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 1));

        expect(
          find.byKey(const Key('remote-collaboration-preview-overlay')),
          findsNothing,
        );
        expect(
          coordinator.remotePreviewStore.latestSamples,
          isNot(contains('interaction-1')),
        );
      },
    );

    testWidgets(
      'keeps remote traffic session-local until Save copy or Import is tapped',
      (WidgetTester tester) async {
        final _RecordingCollectionRepository repository =
            _RecordingCollectionRepository();
        final LibraryBloc libraryBloc = LibraryBloc(
          collectionRepository: repository,
          now: () => DateTime.utc(2026, 5, 27, 12),
        );
        addTearDown(libraryBloc.close);
        libraryBloc.add(const LibraryStarted());
        await _drainWidgetAsyncWork(tester);
        final RemoteCollaborationSessionController remoteController =
            RemoteCollaborationSessionController();
        addTearDown(remoteController.dispose);
        final _FakePeerTransportFactory transportFactory =
            _FakePeerTransportFactory();
        final CollaborationSessionCoordinator coordinator =
            CollaborationSessionCoordinator(
              signalingClient: _FakeSignalingClient(),
              transportFactory: transportFactory,
              remoteSessionController: remoteController,
            );
        addTearDown(coordinator.dispose);
        final InkEditorController hostController = InkEditorController();
        addTearDown(hostController.dispose);
        const CollaborationMessageCodec codec = CollaborationMessageCodec();

        await tester.pumpWidget(
          BlocProvider<LibraryBloc>.value(
            value: libraryBloc,
            child: MaterialApp(
              home: RemoteCollaborationWorkspacePage(
                roomId: 'room-1',
                coordinator: coordinator,
                remoteSessionController: remoteController,
              ),
            ),
          ),
        );
        await tester.pump();
        remoteController.applySnapshot(
          CollaborationDocumentSnapshotEnvelope.fromDocument(
            messageId: 'snapshot-message-1',
            snapshotId: 'snapshot-1',
            document: hostController.document,
            activePageId: hostController.activePageId,
            revision: hostController.documentRevision,
            sentAt: DateTime.utc(2026, 5, 27, 12),
          ),
        );
        await tester.pump();

        transportFactory.lastTransport.addRealtimeMessage(
          codec.encodePreviewSample(
            CollaborationPreviewSample(
              messageId: 'preview-1',
              interactionId: 'interaction-1',
              seq: 1,
              documentId: hostController.document.id,
              pageId: hostController.activePageId,
              x: 24,
              y: 32,
              sentAt: DateTime.utc(2026, 5, 27, 12),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 1));
        transportFactory.lastTransport.addCommandMessage(
          codec.encodeCommandEnvelope(
            _strokeCommand(
              documentId: hostController.document.id,
              pageId: hostController.activePageId,
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 1));

        expect(repository.saveCount, 0);
        expect(libraryBloc.state.notesById, isEmpty);

        await _openCollaborationPanel(tester);

        await _tapRemotePersistenceAction(
          tester,
          const Key('remote-collaboration-save-copy-button'),
        );
        await tester.pump();
        await _drainWidgetAsyncWork(tester);

        expect(repository.saveCount, 1);
        final LibraryNoteEntry savedCopy =
            libraryBloc.state.notesById.values.single;
        expect(
          savedCopy.restoreSnapshot.document.metadata,
          containsPair(libraryRemoteSourceRoomIdMetadataKey, 'room-1'),
        );
        expect(
          savedCopy.restoreSnapshot.document.metadata,
          containsPair(
            libraryRemotePersistenceIntentMetadataKey,
            LibraryRemoteNotePersistenceIntent.saveCopy.metadataValue,
          ),
        );
        expect(
          savedCopy.restoreSnapshot.document.id,
          isNot(hostController.document.id),
        );
        expect(
          savedCopy.restoreSnapshot.document.pages.single.strokes,
          hasLength(1),
        );
        expect(libraryBloc.state.navigationRequest, isNull);

        await _tapRemotePersistenceAction(
          tester,
          const Key('remote-collaboration-import-button'),
        );
        await tester.pump();
        await _drainWidgetAsyncWork(tester);

        expect(repository.saveCount, 2);
        expect(libraryBloc.state.notesById, hasLength(2));
        expect(libraryBloc.state.navigationRequest, isNotNull);
        final LibraryNoteEntry importedCopy =
            libraryBloc.state.notesById.values.last;
        expect(
          importedCopy.restoreSnapshot.document.metadata,
          containsPair(
            libraryRemotePersistenceIntentMetadataKey,
            LibraryRemoteNotePersistenceIntent.import.metadataValue,
          ),
        );
      },
    );

    testWidgets(
      'keeps persistence actions disabled while a save request is in flight',
      (WidgetTester tester) async {
        final Completer<void> saveGate = Completer<void>();
        final _RecordingCollectionRepository repository =
            _RecordingCollectionRepository(saveGate: saveGate);
        final LibraryBloc libraryBloc = LibraryBloc(
          collectionRepository: repository,
          now: () => DateTime.utc(2026, 5, 27, 12),
        );
        addTearDown(libraryBloc.close);
        libraryBloc.add(const LibraryStarted());
        await _drainWidgetAsyncWork(tester);
        final RemoteCollaborationSessionController remoteController =
            RemoteCollaborationSessionController();
        addTearDown(remoteController.dispose);
        final CollaborationSessionCoordinator coordinator =
            CollaborationSessionCoordinator(
              signalingClient: _FakeSignalingClient(),
              transportFactory: _FakePeerTransportFactory(),
              remoteSessionController: remoteController,
            );
        addTearDown(coordinator.dispose);
        final InkEditorController hostController = InkEditorController();
        addTearDown(hostController.dispose);

        await tester.pumpWidget(
          BlocProvider<LibraryBloc>.value(
            value: libraryBloc,
            child: MaterialApp(
              home: RemoteCollaborationWorkspacePage(
                roomId: 'room-1',
                coordinator: coordinator,
                remoteSessionController: remoteController,
              ),
            ),
          ),
        );
        await tester.pump();
        remoteController.applySnapshot(
          CollaborationDocumentSnapshotEnvelope.fromDocument(
            messageId: 'snapshot-message-1',
            snapshotId: 'snapshot-1',
            document: hostController.document,
            activePageId: hostController.activePageId,
            revision: hostController.documentRevision,
            sentAt: DateTime.utc(2026, 5, 27, 12),
          ),
        );
        await tester.pump();

        await _openCollaborationPanel(tester);

        final Finder saveCopyButton = find.byKey(
          const Key('remote-collaboration-save-copy-button'),
        );
        final Finder importButton = find.byKey(
          const Key('remote-collaboration-import-button'),
        );
        await tester.ensureVisible(saveCopyButton);
        await tester.pump();
        await tester.tap(saveCopyButton);
        await tester.pump();
        await _drainWidgetAsyncWork(tester);

        expect(repository.saveCount, 1);
        expect(tester.widget<OutlinedButton>(saveCopyButton).onPressed, isNull);
        expect(tester.widget<FilledButton>(importButton).onPressed, isNull);

        await tester.ensureVisible(saveCopyButton);
        await tester.pump();
        await tester.tap(saveCopyButton);
        await tester.ensureVisible(importButton);
        await tester.pump();
        await tester.tap(importButton);
        await tester.pump();
        expect(repository.saveCount, 1);

        saveGate.complete();
        await _drainWidgetAsyncWork(tester);

        expect(repository.saveCount, 1);
        expect(
          tester.widget<OutlinedButton>(saveCopyButton).onPressed,
          isNotNull,
        );
        expect(tester.widget<FilledButton>(importButton).onPressed, isNotNull);
        expect(
          find.text('Saved a copy of the remote session.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'shows failure and keeps the library unchanged when persistence fails',
      (WidgetTester tester) async {
        final _RecordingCollectionRepository repository =
            _RecordingCollectionRepository(failSaves: true);
        final LibraryBloc libraryBloc = LibraryBloc(
          collectionRepository: repository,
          now: () => DateTime.utc(2026, 5, 27, 12),
        );
        addTearDown(libraryBloc.close);
        libraryBloc.add(const LibraryStarted());
        await _drainWidgetAsyncWork(tester);
        final RemoteCollaborationSessionController remoteController =
            RemoteCollaborationSessionController();
        addTearDown(remoteController.dispose);
        final CollaborationSessionCoordinator coordinator =
            CollaborationSessionCoordinator(
              signalingClient: _FakeSignalingClient(),
              transportFactory: _FakePeerTransportFactory(),
              remoteSessionController: remoteController,
            );
        addTearDown(coordinator.dispose);
        final InkEditorController hostController = InkEditorController();
        addTearDown(hostController.dispose);

        await tester.pumpWidget(
          BlocProvider<LibraryBloc>.value(
            value: libraryBloc,
            child: MaterialApp(
              home: RemoteCollaborationWorkspacePage(
                roomId: 'room-1',
                coordinator: coordinator,
                remoteSessionController: remoteController,
              ),
            ),
          ),
        );
        await tester.pump();
        remoteController.applySnapshot(
          CollaborationDocumentSnapshotEnvelope.fromDocument(
            messageId: 'snapshot-message-1',
            snapshotId: 'snapshot-1',
            document: hostController.document,
            activePageId: hostController.activePageId,
            revision: hostController.documentRevision,
            sentAt: DateTime.utc(2026, 5, 27, 12),
          ),
        );
        await tester.pump();

        await _openCollaborationPanel(tester);

        await _tapRemotePersistenceAction(
          tester,
          const Key('remote-collaboration-save-copy-button'),
        );
        await tester.pump();
        await _drainWidgetAsyncWork(tester);

        expect(repository.saveCount, 1);
        expect(libraryBloc.state.notesById, isEmpty);
      },
    );

    testWidgets(
      'shows error status instead of ready canvas after remote document error',
      (WidgetTester tester) async {
        final RemoteCollaborationSessionController remoteController =
            RemoteCollaborationSessionController();
        addTearDown(remoteController.dispose);
        final CollaborationSessionCoordinator coordinator =
            CollaborationSessionCoordinator(
              signalingClient: _FakeSignalingClient(),
              transportFactory: _FakePeerTransportFactory(),
              remoteSessionController: remoteController,
            );
        addTearDown(coordinator.dispose);
        final InkEditorController hostController = InkEditorController();
        addTearDown(hostController.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: RemoteCollaborationWorkspacePage(
              roomId: 'room-1',
              coordinator: coordinator,
              remoteSessionController: remoteController,
            ),
          ),
        );
        await tester.pump();

        remoteController.applySnapshot(
          CollaborationDocumentSnapshotEnvelope.fromDocument(
            messageId: 'snapshot-message-1',
            snapshotId: 'snapshot-1',
            document: hostController.document,
            activePageId: hostController.activePageId,
            revision: hostController.documentRevision,
            sentAt: DateTime.utc(2026, 5, 27, 12),
          ),
        );
        await tester.pump();

        expect(
          find.byKey(const Key('remote-collaboration-editable-workspace')),
          findsOneWidget,
        );

        remoteController.markError(
          const CollaborationException(
            code: CollaborationErrorCode.invalidPayload,
            message: 'Remote command lane payload could not be decoded.',
          ),
        );
        await tester.pump();

        expect(
          find.byKey(const Key('remote-collaboration-editable-workspace')),
          findsNothing,
        );
        expect(find.text('Remote document is out of sync.'), findsOneWidget);
      },
    );
  });
}

/// Opens the document-first collaboration panel in a remote workspace test.
Future<void> _openCollaborationPanel(WidgetTester tester) async {
  final Finder collaborationButton = find.byKey(
    const Key('document-collaboration-panel-button'),
  );
  for (int index = 0; index < 8; index += 1) {
    if (tester.any(collaborationButton)) {
      break;
    }
    await tester.pump();
  }
  expect(collaborationButton, findsOneWidget);
  await tester.tap(collaborationButton);
  await tester.pump();
}

/// Scrolls to and taps a remote persistence action.
Future<void> _tapRemotePersistenceAction(WidgetTester tester, Key key) async {
  final Finder action = find.byKey(key);
  await tester.ensureVisible(action);
  await tester.pump();
  await tester.tap(action);
}

/// Drains asynchronous bloc and stream work queued by widget tests.
Future<void> _drainWidgetAsyncWork(WidgetTester tester) async {
  for (int index = 0; index < 8; index += 1) {
    await tester.pump();
  }
}

/// Fake coordinator whose state can be driven directly by widget tests.
class _StatefulFakeCoordinator extends CollaborationSessionCoordinator {
  /// Creates a stateful fake coordinator.
  _StatefulFakeCoordinator({
    required RemoteCollaborationSessionController remoteSessionController,
  }) : super(
         signalingClient: _FakeSignalingClient(),
         transportFactory: _FakePeerTransportFactory(),
         remoteSessionController: remoteSessionController,
       );

  CollaborationSessionState _state = const CollaborationSessionState(
    status: CollaborationSessionStatus.connected,
  );

  @override
  CollaborationSessionState get state {
    return _state;
  }

  /// Replaces the visible collaboration session state.
  void setState(CollaborationSessionState state) {
    _state = state;
    notifyListeners();
  }

  @override
  Future<void> joinClientSession({required String roomId}) async {}
}

class _FakeSignalingClient implements SignalingClient {
  @override
  Future<CollaborationPeerCredentials> createRoom({String? title}) async {
    return _credentials(role: CollaborationPeerRole.host);
  }

  @override
  Future<SignalingConnection> connect(
    CollaborationPeerCredentials credentials,
  ) async {
    return _FakeSignalingConnection();
  }

  @override
  Future<CollaborationRoomSnapshot> getRoom(String roomId) async {
    return _room();
  }

  @override
  Future<CollaborationPeerCredentials> joinRoom({
    required String roomId,
    String? displayName,
  }) async {
    return _credentials(role: CollaborationPeerRole.client);
  }

  @override
  Future<List<CollaborationRoomSnapshot>> listRooms() async {
    return <CollaborationRoomSnapshot>[_room()];
  }
}

/// Fake signaling client that rejects room joins.
class _FailingSignalingClient extends _FakeSignalingClient {
  @override
  Future<CollaborationPeerCredentials> joinRoom({
    required String roomId,
    String? displayName,
  }) async {
    throw const CollaborationException(
      code: CollaborationErrorCode.networkFailure,
      message: 'Failed to join collaboration session.',
    );
  }
}

/// Records collection persistence calls made by remote workspace actions.
class _RecordingCollectionRepository implements CollectionRepository {
  /// Creates a recording collection repository.
  _RecordingCollectionRepository({this.saveGate, this.failSaves = false})
    : _snapshot = _snapshotFromState(
        const LibraryState.initial().copyWith(
          lifecycleStatus: LibraryLifecycleStatus.ready,
        ),
      );

  CollectionSnapshot _snapshot;

  /// Optional gate used to hold save requests open.
  final Completer<void>? saveGate;

  /// Whether save requests should throw after any configured gate opens.
  final bool failSaves;

  /// Number of times the library loaded the collection snapshot.
  int loadCount = 0;

  /// Number of times the library persisted a collection snapshot.
  int saveCount = 0;

  /// Most recent state passed to [saveLibraryState].
  LibraryState? lastSavedState;

  @override
  Future<CollectionSnapshot> loadSnapshot() async {
    loadCount += 1;
    return _snapshot;
  }

  @override
  Future<CollectionMutationResult> saveLibraryState(LibraryState state) async {
    saveCount += 1;
    lastSavedState = state;
    final Completer<void>? gate = saveGate;
    if (gate != null) {
      await gate.future;
    }
    if (failSaves) {
      throw StateError('collection write failed');
    }
    _snapshot = _snapshotFromState(state, revision: _snapshot.revision + 1);
    return CollectionMutationResult(snapshot: _snapshot);
  }
}

class _FakeSignalingConnection implements SignalingConnection {
  final StreamController<CollaborationSignalingMessage> _messages =
      StreamController<CollaborationSignalingMessage>.broadcast();

  @override
  Stream<CollaborationSignalingMessage> get messages {
    return _messages.stream;
  }

  @override
  Future<void> close() async {
    await _messages.close();
  }

  @override
  Future<void> send(ClientSignalingEnvelope envelope) async {}
}

/// Converts one library state into an in-memory repository snapshot.
CollectionSnapshot _snapshotFromState(LibraryState state, {int revision = 0}) {
  return CollectionSnapshot(
    collectionId: 'test-collection',
    revision: revision,
    foldersById: state.foldersById,
    notesById: state.notesById,
    trashedFolderIds: state.trashedFolderIds,
    trashedNoteIds: state.trashedNoteIds,
    settings: state.settings,
    diagnostics: const <CollectionDiagnostic>[],
  );
}

class _FakePeerTransportFactory implements PeerTransportFactory {
  /// Last fake transport created by this factory.
  _FakePeerTransport lastTransport = _FakePeerTransport();

  @override
  PeerTransport createTransport({required CollaborationPeerRole role}) {
    lastTransport = _FakePeerTransport();
    return lastTransport;
  }
}

class _FakePeerTransport implements PeerTransport {
  final StreamController<CollaborationIceCandidatePayload> _localIceCandidates =
      StreamController<CollaborationIceCandidatePayload>.broadcast();
  final StreamController<String> _realtimeMessages =
      StreamController<String>.broadcast();
  final StreamController<String> _commandMessages =
      StreamController<String>.broadcast();
  final StreamController<String> _chatMessages =
      StreamController<String>.broadcast();
  final StreamController<CollaborationLaneReadiness> _readyStates =
      StreamController<CollaborationLaneReadiness>.broadcast();

  @override
  Stream<CollaborationIceCandidatePayload> get localIceCandidates {
    return _localIceCandidates.stream;
  }

  @override
  Stream<String> get chatMessages {
    return _chatMessages.stream;
  }

  @override
  Stream<String> get commandMessages {
    return _commandMessages.stream;
  }

  @override
  Stream<CollaborationLaneReadiness> get readyStates {
    return _readyStates.stream;
  }

  @override
  Stream<String> get realtimeMessages {
    return _realtimeMessages.stream;
  }

  /// Adds an inbound reliable command lane message.
  void addCommandMessage(String message) {
    _commandMessages.add(message);
  }

  /// Adds an inbound unreliable realtime lane message.
  void addRealtimeMessage(String message) {
    _realtimeMessages.add(message);
  }

  @override
  Future<void> acceptAnswer(CollaborationSdpPayload answer) async {}

  @override
  Future<void> addRemoteIceCandidate(
    CollaborationIceCandidatePayload candidate,
  ) async {}

  @override
  Future<void> close() async {
    await _localIceCandidates.close();
    await _realtimeMessages.close();
    await _commandMessages.close();
    await _chatMessages.close();
    await _readyStates.close();
  }

  @override
  Future<CollaborationSdpPayload> createAnswer(
    CollaborationSdpPayload offer,
  ) async {
    return const CollaborationSdpPayload(sdp: 'answer-sdp', sdpType: 'answer');
  }

  @override
  Future<CollaborationSdpPayload> createOffer() async {
    return const CollaborationSdpPayload(sdp: 'offer-sdp', sdpType: 'offer');
  }

  @override
  Future<void> sendChat(String message) async {}

  @override
  Future<void> sendCommand(String message) async {}

  @override
  Future<void> sendRealtime(String message) async {}
}

CollaborationPeerCredentials _credentials({
  required CollaborationPeerRole role,
}) {
  return CollaborationPeerCredentials(
    room: _room(),
    peerId: role == CollaborationPeerRole.host ? 'peer-host' : 'peer-client',
    role: role,
    peerToken: 'redacted-token',
  );
}

CollaborationRoomSnapshot _room() {
  return CollaborationRoomSnapshot(
    roomId: 'room-1',
    status: CollaborationRoomStatus.ready,
    hostPeerId: 'peer-host',
    clientPeerId: null,
    peers: const <CollaborationPeerSnapshot>[
      CollaborationPeerSnapshot(
        peerId: 'peer-host',
        role: CollaborationPeerRole.host,
        connected: true,
      ),
    ],
    createdAt: DateTime.utc(2026, 5, 27, 12),
    updatedAt: DateTime.utc(2026, 5, 27, 12),
  );
}

/// Creates a deterministic stroke command that finalizes interaction-1.
CollaborationCommandEnvelope _strokeCommand({
  required String documentId,
  required String pageId,
}) {
  final InkStroke stroke = InkStroke(
    id: 'stroke-command-1',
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
    eventId: 'command-1',
    eventName: 'stroke.committed',
    eventVersion: 1,
    eventScope: InkEditorEventScope.document,
    entityIds: <String, String>{'documentId': documentId, 'pageId': pageId},
    occurredAt: DateTime.utc(2026, 5, 27, 12),
    source: 'collaboration.remote',
    documentRevision: 1,
    payload: <String, Object?>{'stroke': stroke.toJson()},
  );
  return CollaborationCommandEnvelope(
    messageId: 'message-command-1',
    commandId: 'command-1',
    originPeerId: 'peer-host',
    interactionId: 'interaction-1',
    finalizesInteractionId: 'interaction-1',
    documentId: documentId,
    pageId: pageId,
    baseRevision: 1,
    payload: event.toJson(),
  );
}
