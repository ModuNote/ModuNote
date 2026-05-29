import 'dart:async';
import 'dart:ui';

import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/editor_core/domain/commands/ink_editor_command_result.dart';
import 'package:modu_note/editor_core/domain/entities/ink_brush_style.dart';
import 'package:modu_note/editor_core/domain/entities/ink_note_document.dart';
import 'package:modu_note/editor_core/domain/entities/ink_stroke.dart';
import 'package:modu_note/editor_core/domain/entities/ink_stroke_point.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_event_scope.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_public_event.dart';
import 'package:modu_note/editor_core/session/ink_editor_controller.dart';
import 'package:modu_note/workbench/collaboration/collaboration_chat_store.dart';
import 'package:modu_note/workbench/collaboration/collaboration_message_codec.dart';
import 'package:modu_note/workbench/collaboration/collaboration_models.dart';
import 'package:modu_note/workbench/collaboration/collaboration_session_coordinator.dart';
import 'package:modu_note/workbench/collaboration/peer_transport.dart';
import 'package:modu_note/workbench/collaboration/remote_collaboration_session_controller.dart';
import 'package:modu_note/workbench/collaboration/signaling_client.dart';

void main() {
  group('CollaborationSessionCoordinator', () {
    test('host creates an offer when a client joins presence', () async {
      final _FakeSignalingClient signalingClient = _FakeSignalingClient();
      final _FakePeerTransportFactory transportFactory =
          _FakePeerTransportFactory();
      final CollaborationSessionCoordinator coordinator =
          CollaborationSessionCoordinator(
            signalingClient: signalingClient,
            transportFactory: transportFactory,
          );

      await coordinator.startHostSession(title: 'Host note');
      expect(
        coordinator.state.status,
        CollaborationSessionStatus.waitingForClient,
      );

      signalingClient.lastConnection.add(
        CollaborationPeerPresence(
          type: 'peer.joined',
          messageId: 'presence-1',
          roomId: 'room-1',
          peer: const CollaborationPeerSnapshot(
            peerId: 'peer-client',
            role: CollaborationPeerRole.client,
            connected: true,
          ),
          sentAt: DateTime.utc(2026, 5, 21, 12),
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(transportFactory.lastTransport.createdOffer, isTrue);
      expect(signalingClient.lastConnection.sent, hasLength(1));
      expect(signalingClient.lastConnection.sent.single.type, 'signal.offer');
      expect(
        signalingClient.lastConnection.sent.single.toPeerId,
        'peer-client',
      );

      coordinator.dispose();
    });

    test(
      'client answers a host offer and sends it through signaling',
      () async {
        final _FakeSignalingClient signalingClient = _FakeSignalingClient();
        final _FakePeerTransportFactory transportFactory =
            _FakePeerTransportFactory();
        final CollaborationSessionCoordinator coordinator =
            CollaborationSessionCoordinator(
              signalingClient: signalingClient,
              transportFactory: transportFactory,
            );

        await coordinator.joinClientSession(roomId: 'room-1');
        expect(coordinator.state.status, CollaborationSessionStatus.signaling);

        signalingClient.lastConnection.add(
          ServerSignalingRelay(
            type: 'signal.offer',
            messageId: 'offer-1',
            roomId: 'room-1',
            fromPeerId: 'peer-host',
            toPeerId: 'peer-client',
            sentAt: DateTime.utc(2026, 5, 21, 12),
            payload: const <String, Object?>{
              'sdp': 'offer-sdp',
              'sdpType': 'offer',
            },
          ),
        );
        await Future<void>.delayed(Duration.zero);

        expect(transportFactory.lastTransport.createdAnswer, isTrue);
        expect(signalingClient.lastConnection.sent, hasLength(1));
        expect(
          signalingClient.lastConnection.sent.single.type,
          'signal.answer',
        );
        expect(
          signalingClient.lastConnection.sent.single.toPeerId,
          'peer-host',
        );

        coordinator.dispose();
      },
    );

    test(
      'local ICE candidates are addressed to the known remote peer',
      () async {
        final _FakeSignalingClient signalingClient = _FakeSignalingClient();
        final _FakePeerTransportFactory transportFactory =
            _FakePeerTransportFactory();
        final CollaborationSessionCoordinator coordinator =
            CollaborationSessionCoordinator(
              signalingClient: signalingClient,
              transportFactory: transportFactory,
            );

        await coordinator.startHostSession();
        signalingClient.lastConnection.add(
          CollaborationPeerPresence(
            type: 'peer.joined',
            messageId: 'presence-1',
            roomId: 'room-1',
            peer: const CollaborationPeerSnapshot(
              peerId: 'peer-client',
              role: CollaborationPeerRole.client,
              connected: true,
            ),
            sentAt: DateTime.utc(2026, 5, 21, 12),
          ),
        );
        await Future<void>.delayed(Duration.zero);

        transportFactory.lastTransport.addLocalIce(
          const CollaborationIceCandidatePayload(
            candidate: 'candidate-1',
            sdpMid: '0',
            sdpMLineIndex: 0,
          ),
        );
        await Future<void>.delayed(Duration.zero);

        expect(
          signalingClient.lastConnection.sent.last.type,
          'signal.iceCandidate',
        );
        expect(
          signalingClient.lastConnection.sent.last.toPeerId,
          'peer-client',
        );

        coordinator.dispose();
      },
    );

    test('peer leave presence clears the active remote peer', () async {
      final _FakeSignalingClient signalingClient = _FakeSignalingClient();
      final _FakePeerTransportFactory transportFactory =
          _FakePeerTransportFactory();
      final CollaborationSessionCoordinator coordinator =
          CollaborationSessionCoordinator(
            signalingClient: signalingClient,
            transportFactory: transportFactory,
          );

      await coordinator.startHostSession();
      signalingClient.lastConnection.add(
        CollaborationPeerPresence(
          type: 'peer.joined',
          messageId: 'presence-1',
          roomId: 'room-1',
          peer: const CollaborationPeerSnapshot(
            peerId: 'peer-client',
            role: CollaborationPeerRole.client,
            connected: true,
          ),
          sentAt: DateTime.utc(2026, 5, 21, 12),
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(coordinator.state.remotePeerId, 'peer-client');

      signalingClient.lastConnection.add(
        CollaborationPeerPresence(
          type: 'peer.left',
          messageId: 'presence-2',
          roomId: 'room-1',
          peer: const CollaborationPeerSnapshot(
            peerId: 'peer-client',
            role: CollaborationPeerRole.client,
            connected: false,
          ),
          sentAt: DateTime.utc(2026, 5, 21, 12, 1),
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(coordinator.state.remotePeerId, isNull);

      coordinator.dispose();
    });

    test(
      'dispose invalidates a delayed client join before transport creation',
      () async {
        final Completer<CollaborationPeerCredentials> joinRoomCompleter =
            Completer<CollaborationPeerCredentials>();
        final _FakeSignalingClient signalingClient = _FakeSignalingClient(
          joinRoomCompleter: joinRoomCompleter,
        );
        final _FakePeerTransportFactory transportFactory =
            _FakePeerTransportFactory();
        final CollaborationSessionCoordinator coordinator =
            CollaborationSessionCoordinator(
              signalingClient: signalingClient,
              transportFactory: transportFactory,
            );

        final Future<void> joinFuture = coordinator.joinClientSession(
          roomId: 'room-1',
        );
        await Future<void>.delayed(Duration.zero);

        expect(
          coordinator.state.status,
          CollaborationSessionStatus.joiningRoom,
        );

        coordinator.dispose();
        joinRoomCompleter.complete(
          _credentials(role: CollaborationPeerRole.client),
        );
        await joinFuture;

        expect(signalingClient.connectCallCount, 0);
        expect(transportFactory.transports, isEmpty);
      },
    );

    test(
      'dispose invalidates a delayed host room creation before transport creation',
      () async {
        final Completer<CollaborationPeerCredentials> createRoomCompleter =
            Completer<CollaborationPeerCredentials>();
        final _FakeSignalingClient signalingClient = _FakeSignalingClient(
          createRoomCompleter: createRoomCompleter,
        );
        final _FakePeerTransportFactory transportFactory =
            _FakePeerTransportFactory();
        final CollaborationSessionCoordinator coordinator =
            CollaborationSessionCoordinator(
              signalingClient: signalingClient,
              transportFactory: transportFactory,
            );

        final Future<void> startFuture = coordinator.startHostSession();
        await Future<void>.delayed(Duration.zero);

        expect(
          coordinator.state.status,
          CollaborationSessionStatus.creatingRoom,
        );

        coordinator.dispose();
        createRoomCompleter.complete(
          _credentials(role: CollaborationPeerRole.host),
        );
        await startFuture;

        expect(signalingClient.connectCallCount, 0);
        expect(transportFactory.transports, isEmpty);
      },
    );

    test(
      'dispose closes transport and signaling connection when connect completes late',
      () async {
        final Completer<SignalingConnection> connectCompleter =
            Completer<SignalingConnection>();
        final _FakeSignalingClient signalingClient = _FakeSignalingClient(
          connectCompleter: connectCompleter,
        );
        final _FakePeerTransportFactory transportFactory =
            _FakePeerTransportFactory();
        final CollaborationSessionCoordinator coordinator =
            CollaborationSessionCoordinator(
              signalingClient: signalingClient,
              transportFactory: transportFactory,
            );

        final Future<void> joinFuture = coordinator.joinClientSession(
          roomId: 'room-1',
        );
        await Future<void>.delayed(Duration.zero);

        expect(signalingClient.connectCallCount, 1);
        expect(transportFactory.transports, hasLength(1));

        coordinator.dispose();
        final _FakeSignalingConnection lateConnection =
            _FakeSignalingConnection();
        connectCompleter.complete(lateConnection);
        await joinFuture;

        expect(lateConnection.closed, isTrue);
        expect(transportFactory.transports.single.closed, isTrue);
      },
    );

    test(
      'dispose closes host transport and signaling connection when connect completes late',
      () async {
        final Completer<SignalingConnection> connectCompleter =
            Completer<SignalingConnection>();
        final _FakeSignalingClient signalingClient = _FakeSignalingClient(
          connectCompleter: connectCompleter,
        );
        final _FakePeerTransportFactory transportFactory =
            _FakePeerTransportFactory();
        final CollaborationSessionCoordinator coordinator =
            CollaborationSessionCoordinator(
              signalingClient: signalingClient,
              transportFactory: transportFactory,
            );

        final Future<void> startFuture = coordinator.startHostSession();
        await Future<void>.delayed(Duration.zero);

        expect(signalingClient.connectCallCount, 1);
        expect(transportFactory.transports, hasLength(1));

        coordinator.dispose();
        final _FakeSignalingConnection lateConnection =
            _FakeSignalingConnection();
        connectCompleter.complete(lateConnection);
        await startFuture;

        expect(lateConnection.closed, isTrue);
        expect(transportFactory.transports.single.closed, isTrue);
      },
    );

    test('stop prevents a delayed host offer from being sent', () async {
      final Completer<CollaborationSdpPayload> createOfferCompleter =
          Completer<CollaborationSdpPayload>();
      final _FakeSignalingClient signalingClient = _FakeSignalingClient();
      final _FakePeerTransportFactory transportFactory =
          _FakePeerTransportFactory(createOfferCompleter: createOfferCompleter);
      final CollaborationSessionCoordinator coordinator =
          CollaborationSessionCoordinator(
            signalingClient: signalingClient,
            transportFactory: transportFactory,
          );

      await coordinator.startHostSession();
      final _FakeSignalingConnection hostConnection =
          signalingClient.lastConnection;
      hostConnection.add(
        CollaborationPeerPresence(
          type: 'peer.joined',
          messageId: 'presence-1',
          roomId: 'room-1',
          peer: const CollaborationPeerSnapshot(
            peerId: 'peer-client',
            role: CollaborationPeerRole.client,
            connected: true,
          ),
          sentAt: DateTime.utc(2026, 5, 21, 12),
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(transportFactory.lastTransport.createdOffer, isTrue);

      await coordinator.stop();
      createOfferCompleter.complete(
        const CollaborationSdpPayload(sdp: 'offer-sdp', sdpType: 'offer'),
      );
      await Future<void>.delayed(Duration.zero);

      expect(hostConnection.sent, isEmpty);

      coordinator.dispose();
    });

    test('stop prevents a delayed client answer from being sent', () async {
      final Completer<CollaborationSdpPayload> createAnswerCompleter =
          Completer<CollaborationSdpPayload>();
      final _FakeSignalingClient signalingClient = _FakeSignalingClient();
      final _FakePeerTransportFactory transportFactory =
          _FakePeerTransportFactory(
            createAnswerCompleter: createAnswerCompleter,
          );
      final CollaborationSessionCoordinator coordinator =
          CollaborationSessionCoordinator(
            signalingClient: signalingClient,
            transportFactory: transportFactory,
          );

      await coordinator.joinClientSession(roomId: 'room-1');
      final _FakeSignalingConnection clientConnection =
          signalingClient.lastConnection;
      clientConnection.add(
        ServerSignalingRelay(
          type: 'signal.offer',
          messageId: 'offer-1',
          roomId: 'room-1',
          fromPeerId: 'peer-host',
          toPeerId: 'peer-client',
          sentAt: DateTime.utc(2026, 5, 21, 12),
          payload: const <String, Object?>{
            'sdp': 'offer-sdp',
            'sdpType': 'offer',
          },
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(transportFactory.lastTransport.createdAnswer, isTrue);

      await coordinator.stop();
      createAnswerCompleter.complete(
        const CollaborationSdpPayload(sdp: 'answer-sdp', sdpType: 'answer'),
      );
      await Future<void>.delayed(Duration.zero);

      expect(clientConnection.sent, isEmpty);

      coordinator.dispose();
    });

    test('detachEditor stops forwarding editor realtime events', () async {
      final _FakeSignalingClient signalingClient = _FakeSignalingClient();
      final _FakePeerTransportFactory transportFactory =
          _FakePeerTransportFactory();
      final CollaborationSessionCoordinator coordinator =
          CollaborationSessionCoordinator(
            signalingClient: signalingClient,
            transportFactory: transportFactory,
          );
      final InkEditorController controller = InkEditorController(
        rawTraceCaptureEnabled: true,
      );
      addTearDown(controller.dispose);

      await coordinator.startHostSession();
      coordinator.attachEditor(controller);

      controller.handlePointerDown(
        pointerId: 1,
        kind: PointerDeviceKind.stylus,
        localPosition: Offset.zero,
        timeStamp: Duration.zero,
      );
      await Future<void>.delayed(Duration.zero);

      expect(transportFactory.lastTransport.sentRealtime, hasLength(1));

      coordinator.detachEditor();
      controller.handlePointerMove(
        pointerId: 1,
        kind: PointerDeviceKind.stylus,
        localPosition: const Offset(8, 8),
        timeStamp: const Duration(milliseconds: 8),
        pressure: 1,
        tilt: 0,
        orientation: 0,
      );
      await Future<void>.delayed(Duration.zero);

      expect(transportFactory.lastTransport.sentRealtime, hasLength(1));

      coordinator.dispose();
    });

    test('host sends a document snapshot when command lane opens', () async {
      final _FakeSignalingClient signalingClient = _FakeSignalingClient();
      final _FakePeerTransportFactory transportFactory =
          _FakePeerTransportFactory();
      final CollaborationSessionCoordinator coordinator =
          CollaborationSessionCoordinator(
            signalingClient: signalingClient,
            transportFactory: transportFactory,
          );
      final InkEditorController controller = InkEditorController(
        rawTraceCaptureEnabled: true,
      );
      addTearDown(controller.dispose);

      await coordinator.startHostSession();
      coordinator.attachEditor(controller);
      transportFactory.lastTransport.emitReadiness(
        const CollaborationLaneReadiness(
          previewReady: true,
          commandReady: true,
          chatReady: false,
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(transportFactory.lastTransport.sentCommand, hasLength(1));
      final Object decoded = const CollaborationMessageCodec()
          .decodePeerMessage(transportFactory.lastTransport.sentCommand.single);
      expect(decoded, isA<CollaborationDocumentSnapshotEnvelope>());

      coordinator.dispose();
    });

    test('host refreshes snapshots across restarted peer sessions', () async {
      final _FakeSignalingClient signalingClient = _FakeSignalingClient();
      final _FakePeerTransportFactory transportFactory =
          _FakePeerTransportFactory();
      final CollaborationSessionCoordinator coordinator =
          CollaborationSessionCoordinator(
            signalingClient: signalingClient,
            transportFactory: transportFactory,
          );
      final InkEditorController controller = InkEditorController(
        rawTraceCaptureEnabled: true,
      );
      addTearDown(controller.dispose);
      coordinator.attachEditor(controller);

      await coordinator.startHostSession();
      transportFactory.lastTransport.emitReadiness(
        const CollaborationLaneReadiness(
          previewReady: true,
          commandReady: true,
          chatReady: false,
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(transportFactory.transports.single.sentCommand, hasLength(1));

      await coordinator.stop();
      await coordinator.startHostSession();
      transportFactory.lastTransport.emitReadiness(
        const CollaborationLaneReadiness(
          previewReady: true,
          commandReady: true,
          chatReady: false,
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(transportFactory.transports, hasLength(2));
      expect(transportFactory.transports.last.sentCommand, hasLength(1));

      coordinator.dispose();
    });

    test('host reports snapshot send failures', () async {
      final _FakeSignalingClient signalingClient = _FakeSignalingClient();
      final _FakePeerTransportFactory transportFactory =
          _FakePeerTransportFactory();
      final CollaborationSessionCoordinator coordinator =
          CollaborationSessionCoordinator(
            signalingClient: signalingClient,
            transportFactory: transportFactory,
          );
      final InkEditorController controller = InkEditorController(
        rawTraceCaptureEnabled: true,
      );
      addTearDown(controller.dispose);

      await coordinator.startHostSession();
      coordinator.attachEditor(controller);
      transportFactory.lastTransport.failCommandSend = true;
      transportFactory.lastTransport.emitReadiness(
        const CollaborationLaneReadiness(
          previewReady: true,
          commandReady: true,
          chatReady: false,
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(coordinator.state.status, CollaborationSessionStatus.error);
      expect(
        coordinator.state.error?.code,
        CollaborationErrorCode.transportFailure,
      );

      transportFactory.lastTransport.failCommandSend = false;
      transportFactory.lastTransport.emitReadiness(
        const CollaborationLaneReadiness(
          previewReady: true,
          commandReady: true,
          chatReady: false,
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(coordinator.state.status, CollaborationSessionStatus.error);
      expect(
        coordinator.state.error?.code,
        CollaborationErrorCode.transportFailure,
      );

      coordinator.dispose();
    });

    test(
      'client applies remote document snapshot into remote session',
      () async {
        final _FakeSignalingClient signalingClient = _FakeSignalingClient();
        final _FakePeerTransportFactory transportFactory =
            _FakePeerTransportFactory();
        final RemoteCollaborationSessionController remoteController =
            RemoteCollaborationSessionController();
        addTearDown(remoteController.dispose);
        final CollaborationSessionCoordinator coordinator =
            CollaborationSessionCoordinator(
              signalingClient: signalingClient,
              transportFactory: transportFactory,
              remoteSessionController: remoteController,
            );
        final InkEditorController hostController = InkEditorController();
        addTearDown(hostController.dispose);
        final CollaborationDocumentSnapshotEnvelope snapshot =
            CollaborationDocumentSnapshotEnvelope.fromDocument(
              messageId: 'snapshot-message-1',
              snapshotId: 'snapshot-1',
              document: hostController.document,
              activePageId: hostController.activePageId,
              revision: hostController.documentRevision,
              sentAt: DateTime.utc(2026, 5, 27, 12),
            );

        await coordinator.joinClientSession(roomId: 'room-1');
        transportFactory.lastTransport.addCommandMessage(
          const CollaborationMessageCodec().encodeDocumentSnapshot(snapshot),
        );
        await Future<void>.delayed(Duration.zero);

        expect(
          remoteController.state.status,
          RemoteCollaborationDocumentStatus.ready,
        );
        expect(
          remoteController.state.controller?.document,
          hostController.document,
        );

        coordinator.dispose();
      },
    );

    test('host applies client commands into the attached editor', () async {
      final _FakeSignalingClient signalingClient = _FakeSignalingClient();
      final _FakePeerTransportFactory transportFactory =
          _FakePeerTransportFactory();
      final CollaborationSessionCoordinator coordinator =
          CollaborationSessionCoordinator(
            signalingClient: signalingClient,
            transportFactory: transportFactory,
          );
      final InkEditorController hostController = InkEditorController();
      addTearDown(hostController.dispose);
      coordinator.attachEditor(hostController);

      await coordinator.startHostSession();

      final CollaborationCommandEnvelope command = _strokeCommand(
        commandId: 'client-command-1',
        originPeerId: 'peer-client',
        documentId: hostController.document.id,
        pageId: hostController.activePageId,
        revision: 1,
      );
      transportFactory.lastTransport.addCommandMessage(
        const CollaborationMessageCodec().encodeCommandEnvelope(command),
      );
      await Future<void>.delayed(Duration.zero);

      expect(hostController.currentPage.strokes, hasLength(1));
      final InkEditorCommandResult remoteUndoResult = hostController.undo();
      expect(remoteUndoResult.isApplied, isFalse);
      expect(hostController.currentPage.strokes, hasLength(1));
      expect(transportFactory.lastTransport.sentCommand, hasLength(1));
      final Object accepted = const CollaborationMessageCodec()
          .decodePeerCommandMessage(
            transportFactory.lastTransport.sentCommand.single,
          );
      expect(accepted, isA<CollaborationCommandEnvelope>());
      expect(
        (accepted as CollaborationCommandEnvelope).originPeerId,
        'peer-client',
      );

      transportFactory.lastTransport.addCommandMessage(
        const CollaborationMessageCodec().encodeCommandEnvelope(command),
      );
      await Future<void>.delayed(Duration.zero);

      expect(hostController.currentPage.strokes, hasLength(1));
      expect(coordinator.state.status, isNot(CollaborationSessionStatus.error));
      expect(
        coordinator.state.diagnostic?.message,
        'Duplicate remote command was ignored.',
      );

      coordinator.dispose();
    });

    test('host fails conflicting duplicate command ids', () async {
      final _FakeSignalingClient signalingClient = _FakeSignalingClient();
      final _FakePeerTransportFactory transportFactory =
          _FakePeerTransportFactory();
      final CollaborationSessionCoordinator coordinator =
          CollaborationSessionCoordinator(
            signalingClient: signalingClient,
            transportFactory: transportFactory,
          );
      final InkEditorController hostController = InkEditorController();
      addTearDown(hostController.dispose);
      coordinator.attachEditor(hostController);

      await coordinator.startHostSession();

      final CollaborationCommandEnvelope command = _strokeCommand(
        commandId: 'conflicting-command',
        originPeerId: 'peer-client',
        documentId: hostController.document.id,
        pageId: hostController.activePageId,
        revision: 1,
      );
      transportFactory.lastTransport.addCommandMessage(
        const CollaborationMessageCodec().encodeCommandEnvelope(command),
      );
      await Future<void>.delayed(Duration.zero);

      final CollaborationCommandEnvelope conflict = _strokeCommand(
        commandId: 'conflicting-command',
        originPeerId: 'peer-other',
        documentId: hostController.document.id,
        pageId: hostController.activePageId,
        revision: 1,
      );
      transportFactory.lastTransport.addCommandMessage(
        const CollaborationMessageCodec().encodeCommandEnvelope(conflict),
      );
      await Future<void>.delayed(Duration.zero);

      expect(coordinator.state.status, CollaborationSessionStatus.error);
      expect(
        coordinator.state.error?.message,
        'Conflicting duplicate remote command was rejected.',
      );

      coordinator.dispose();
    });

    test(
      'client acknowledges accepted local commands without reapplying them',
      () async {
        final _FakeSignalingClient signalingClient = _FakeSignalingClient();
        final _FakePeerTransportFactory transportFactory =
            _FakePeerTransportFactory();
        final RemoteCollaborationSessionController remoteController =
            RemoteCollaborationSessionController();
        addTearDown(remoteController.dispose);
        final CollaborationSessionCoordinator coordinator =
            CollaborationSessionCoordinator(
              signalingClient: signalingClient,
              transportFactory: transportFactory,
              remoteSessionController: remoteController,
            );
        final InkEditorController hostController = InkEditorController();
        addTearDown(hostController.dispose);
        final CollaborationDocumentSnapshotEnvelope snapshot =
            CollaborationDocumentSnapshotEnvelope.fromDocument(
              messageId: 'snapshot-message-1',
              snapshotId: 'snapshot-1',
              document: hostController.document,
              activePageId: hostController.activePageId,
              revision: hostController.documentRevision,
              sentAt: DateTime.utc(2026, 5, 27, 12),
            );

        await coordinator.joinClientSession(roomId: 'room-1');
        transportFactory.lastTransport.addCommandMessage(
          const CollaborationMessageCodec().encodeDocumentSnapshot(snapshot),
        );
        await Future<void>.delayed(Duration.zero);
        final InkEditorController clientController =
            remoteController.state.controller!;
        coordinator.attachEditor(clientController);

        clientController.handlePointerDown(
          pointerId: 1,
          kind: PointerDeviceKind.stylus,
          localPosition: const Offset(10, 10),
          timeStamp: Duration.zero,
        );
        clientController.handlePointerUp(
          pointerId: 1,
          kind: PointerDeviceKind.stylus,
          localPosition: const Offset(20, 20),
          timeStamp: const Duration(milliseconds: 8),
          pressure: 1,
          tilt: 0,
          orientation: 0,
        );
        await Future<void>.delayed(Duration.zero);

        expect(clientController.currentPage.strokes, hasLength(1));
        expect(transportFactory.lastTransport.sentCommand, hasLength(1));
        final InkEditorCommandResult pendingUndoResult = clientController
            .undo();
        expect(pendingUndoResult.isApplied, isFalse);
        expect(clientController.currentPage.strokes, hasLength(1));

        transportFactory.lastTransport.addCommandMessage(
          transportFactory.lastTransport.sentCommand.single,
        );
        await Future<void>.delayed(Duration.zero);

        expect(clientController.currentPage.strokes, hasLength(1));
        expect(
          coordinator.state.status,
          isNot(CollaborationSessionStatus.error),
        );
        final InkEditorCommandResult localUndoResult = clientController.undo();
        await Future<void>.delayed(Duration.zero);
        expect(localUndoResult.isApplied, isTrue);
        expect(clientController.currentPage.strokes, isEmpty);
        expect(transportFactory.lastTransport.sentCommand, hasLength(2));

        final InkEditorCommandResult pendingRedoResult = clientController
            .redo();
        expect(pendingRedoResult.isApplied, isFalse);
        expect(clientController.currentPage.strokes, isEmpty);

        transportFactory.lastTransport.addCommandMessage(
          transportFactory.lastTransport.sentCommand.last,
        );
        await Future<void>.delayed(Duration.zero);

        final InkEditorCommandResult acceptedRedoResult = clientController
            .redo();
        await Future<void>.delayed(Duration.zero);
        expect(acceptedRedoResult.isApplied, isTrue);
        expect(clientController.currentPage.strokes, hasLength(1));

        coordinator.dispose();
      },
    );

    test(
      'client applies host commands while a local command is pending',
      () async {
        final _FakeSignalingClient signalingClient = _FakeSignalingClient();
        final _FakePeerTransportFactory transportFactory =
            _FakePeerTransportFactory();
        final RemoteCollaborationSessionController remoteController =
            RemoteCollaborationSessionController();
        addTearDown(remoteController.dispose);
        final CollaborationSessionCoordinator coordinator =
            CollaborationSessionCoordinator(
              signalingClient: signalingClient,
              transportFactory: transportFactory,
              remoteSessionController: remoteController,
            );
        final InkEditorController hostController = InkEditorController();
        addTearDown(hostController.dispose);
        final CollaborationDocumentSnapshotEnvelope snapshot =
            CollaborationDocumentSnapshotEnvelope.fromDocument(
              messageId: 'snapshot-message-1',
              snapshotId: 'snapshot-1',
              document: hostController.document,
              activePageId: hostController.activePageId,
              revision: hostController.documentRevision,
              sentAt: DateTime.utc(2026, 5, 27, 12),
            );

        await coordinator.joinClientSession(roomId: 'room-1');
        transportFactory.lastTransport.addCommandMessage(
          const CollaborationMessageCodec().encodeDocumentSnapshot(snapshot),
        );
        await Future<void>.delayed(Duration.zero);
        final InkEditorController clientController =
            remoteController.state.controller!;
        coordinator.attachEditor(clientController);

        clientController.handlePointerDown(
          pointerId: 1,
          kind: PointerDeviceKind.stylus,
          localPosition: const Offset(10, 10),
          timeStamp: Duration.zero,
        );
        clientController.handlePointerUp(
          pointerId: 1,
          kind: PointerDeviceKind.stylus,
          localPosition: const Offset(20, 20),
          timeStamp: const Duration(milliseconds: 8),
          pressure: 1,
          tilt: 0,
          orientation: 0,
        );
        await Future<void>.delayed(Duration.zero);

        final CollaborationCommandEnvelope hostCommand = _strokeCommand(
          commandId: 'host-command-while-client-pending',
          originPeerId: 'peer-host',
          documentId: clientController.document.id,
          pageId: clientController.activePageId,
          revision: 1,
        );
        transportFactory.lastTransport.addCommandMessage(
          const CollaborationMessageCodec().encodeCommandEnvelope(hostCommand),
        );
        await Future<void>.delayed(Duration.zero);

        expect(
          coordinator.state.status,
          isNot(CollaborationSessionStatus.error),
        );
        expect(clientController.currentPage.strokes, hasLength(2));

        coordinator.dispose();
      },
    );

    test(
      'client rejects mismatched host echoes for pending local commands',
      () async {
        final _FakeSignalingClient signalingClient = _FakeSignalingClient();
        final _FakePeerTransportFactory transportFactory =
            _FakePeerTransportFactory();
        final RemoteCollaborationSessionController remoteController =
            RemoteCollaborationSessionController();
        addTearDown(remoteController.dispose);
        final CollaborationSessionCoordinator coordinator =
            CollaborationSessionCoordinator(
              signalingClient: signalingClient,
              transportFactory: transportFactory,
              remoteSessionController: remoteController,
            );
        final InkEditorController hostController = InkEditorController();
        addTearDown(hostController.dispose);
        final CollaborationDocumentSnapshotEnvelope snapshot =
            CollaborationDocumentSnapshotEnvelope.fromDocument(
              messageId: 'snapshot-message-1',
              snapshotId: 'snapshot-1',
              document: hostController.document,
              activePageId: hostController.activePageId,
              revision: hostController.documentRevision,
              sentAt: DateTime.utc(2026, 5, 27, 12),
            );

        await coordinator.joinClientSession(roomId: 'room-1');
        transportFactory.lastTransport.addCommandMessage(
          const CollaborationMessageCodec().encodeDocumentSnapshot(snapshot),
        );
        await Future<void>.delayed(Duration.zero);
        final InkEditorController clientController =
            remoteController.state.controller!;
        coordinator.attachEditor(clientController);

        clientController.handlePointerDown(
          pointerId: 1,
          kind: PointerDeviceKind.stylus,
          localPosition: const Offset(10, 10),
          timeStamp: Duration.zero,
        );
        clientController.handlePointerUp(
          pointerId: 1,
          kind: PointerDeviceKind.stylus,
          localPosition: const Offset(20, 20),
          timeStamp: const Duration(milliseconds: 8),
          pressure: 1,
          tilt: 0,
          orientation: 0,
        );
        await Future<void>.delayed(Duration.zero);

        final Object sentCommand = const CollaborationMessageCodec()
            .decodePeerCommandMessage(
              transportFactory.lastTransport.sentCommand.single,
            );
        final CollaborationCommandEnvelope pendingCommand =
            sentCommand as CollaborationCommandEnvelope;
        final CollaborationCommandEnvelope mismatchedEcho =
            CollaborationCommandEnvelope(
              messageId: 'mismatched-echo',
              commandId: pendingCommand.commandId,
              originPeerId: pendingCommand.originPeerId,
              interactionId: pendingCommand.interactionId,
              finalizesInteractionId: pendingCommand.finalizesInteractionId,
              documentId: 'wrong-document',
              pageId: pendingCommand.pageId,
              baseRevision: pendingCommand.baseRevision,
              payload: pendingCommand.payload,
            );

        transportFactory.lastTransport.addCommandMessage(
          const CollaborationMessageCodec().encodeCommandEnvelope(
            mismatchedEcho,
          ),
        );
        await Future<void>.delayed(Duration.zero);

        expect(coordinator.state.status, CollaborationSessionStatus.error);
        expect(
          coordinator.state.error?.message,
          'Accepted local command metadata does not match pending command.',
        );
        final InkEditorCommandResult undoResult = clientController.undo();
        expect(undoResult.isApplied, isFalse);

        coordinator.dispose();
      },
    );

    test(
      'client validates self-origin duplicates after local command acceptance',
      () async {
        final _FakeSignalingClient signalingClient = _FakeSignalingClient();
        final _FakePeerTransportFactory transportFactory =
            _FakePeerTransportFactory();
        final RemoteCollaborationSessionController remoteController =
            RemoteCollaborationSessionController();
        addTearDown(remoteController.dispose);
        final CollaborationSessionCoordinator coordinator =
            CollaborationSessionCoordinator(
              signalingClient: signalingClient,
              transportFactory: transportFactory,
              remoteSessionController: remoteController,
            );
        final InkEditorController hostController = InkEditorController();
        addTearDown(hostController.dispose);
        final CollaborationDocumentSnapshotEnvelope snapshot =
            CollaborationDocumentSnapshotEnvelope.fromDocument(
              messageId: 'snapshot-message-1',
              snapshotId: 'snapshot-1',
              document: hostController.document,
              activePageId: hostController.activePageId,
              revision: hostController.documentRevision,
              sentAt: DateTime.utc(2026, 5, 27, 12),
            );

        await coordinator.joinClientSession(roomId: 'room-1');
        transportFactory.lastTransport.addCommandMessage(
          const CollaborationMessageCodec().encodeDocumentSnapshot(snapshot),
        );
        await Future<void>.delayed(Duration.zero);
        final InkEditorController clientController =
            remoteController.state.controller!;
        coordinator.attachEditor(clientController);

        clientController.handlePointerDown(
          pointerId: 1,
          kind: PointerDeviceKind.stylus,
          localPosition: const Offset(10, 10),
          timeStamp: Duration.zero,
        );
        clientController.handlePointerUp(
          pointerId: 1,
          kind: PointerDeviceKind.stylus,
          localPosition: const Offset(20, 20),
          timeStamp: const Duration(milliseconds: 8),
          pressure: 1,
          tilt: 0,
          orientation: 0,
        );
        await Future<void>.delayed(Duration.zero);

        final Object sentCommand = const CollaborationMessageCodec()
            .decodePeerCommandMessage(
              transportFactory.lastTransport.sentCommand.single,
            );
        final CollaborationCommandEnvelope acceptedEcho =
            sentCommand as CollaborationCommandEnvelope;
        transportFactory.lastTransport.addCommandMessage(
          const CollaborationMessageCodec().encodeCommandEnvelope(acceptedEcho),
        );
        await Future<void>.delayed(Duration.zero);

        transportFactory.lastTransport.addCommandMessage(
          const CollaborationMessageCodec().encodeCommandEnvelope(acceptedEcho),
        );
        await Future<void>.delayed(Duration.zero);

        expect(
          coordinator.state.status,
          isNot(CollaborationSessionStatus.error),
        );
        expect(
          coordinator.state.diagnostic?.message,
          'Duplicate remote command was ignored.',
        );

        final CollaborationCommandEnvelope conflictingEcho =
            CollaborationCommandEnvelope(
              messageId: 'conflicting-accepted-echo',
              commandId: acceptedEcho.commandId,
              originPeerId: acceptedEcho.originPeerId,
              interactionId: acceptedEcho.interactionId,
              finalizesInteractionId: acceptedEcho.finalizesInteractionId,
              documentId: 'wrong-document',
              pageId: acceptedEcho.pageId,
              baseRevision: acceptedEcho.baseRevision,
              payload: acceptedEcho.payload,
            );
        transportFactory.lastTransport.addCommandMessage(
          const CollaborationMessageCodec().encodeCommandEnvelope(
            conflictingEcho,
          ),
        );
        await Future<void>.delayed(Duration.zero);

        expect(coordinator.state.status, CollaborationSessionStatus.error);
        expect(
          coordinator.state.error?.message,
          'Conflicting duplicate remote command was rejected.',
        );

        coordinator.dispose();
      },
    );

    test(
      'client resync rejects matching pending commands with a diagnostic',
      () async {
        final _FakeSignalingClient signalingClient = _FakeSignalingClient();
        final _FakePeerTransportFactory transportFactory =
            _FakePeerTransportFactory();
        final RemoteCollaborationSessionController remoteController =
            RemoteCollaborationSessionController();
        addTearDown(remoteController.dispose);
        final CollaborationSessionCoordinator coordinator =
            CollaborationSessionCoordinator(
              signalingClient: signalingClient,
              transportFactory: transportFactory,
              remoteSessionController: remoteController,
            );
        final InkEditorController hostController = InkEditorController();
        addTearDown(hostController.dispose);
        final CollaborationDocumentSnapshotEnvelope snapshot =
            CollaborationDocumentSnapshotEnvelope.fromDocument(
              messageId: 'snapshot-message-1',
              snapshotId: 'snapshot-1',
              document: hostController.document,
              activePageId: hostController.activePageId,
              revision: hostController.documentRevision,
              sentAt: DateTime.utc(2026, 5, 27, 12),
            );

        await coordinator.joinClientSession(roomId: 'room-1');
        transportFactory.lastTransport.addCommandMessage(
          const CollaborationMessageCodec().encodeDocumentSnapshot(snapshot),
        );
        await Future<void>.delayed(Duration.zero);
        final InkEditorController clientController =
            remoteController.state.controller!;
        coordinator.attachEditor(clientController);

        clientController.handlePointerDown(
          pointerId: 1,
          kind: PointerDeviceKind.stylus,
          localPosition: const Offset(10, 10),
          timeStamp: Duration.zero,
        );
        clientController.handlePointerUp(
          pointerId: 1,
          kind: PointerDeviceKind.stylus,
          localPosition: const Offset(20, 20),
          timeStamp: const Duration(milliseconds: 8),
          pressure: 1,
          tilt: 0,
          orientation: 0,
        );
        await Future<void>.delayed(Duration.zero);

        final Object sentCommand = const CollaborationMessageCodec()
            .decodePeerCommandMessage(
              transportFactory.lastTransport.sentCommand.single,
            );
        final String commandId =
            (sentCommand as CollaborationCommandEnvelope).commandId;
        final CollaborationDocumentResyncEnvelope resync =
            CollaborationDocumentResyncEnvelope(
              messageId: 'resync-1',
              rejectedCommandIds: <String>[commandId],
              snapshot: snapshot,
              reason: 'Local edit could not be merged.',
              sentAt: DateTime.utc(2026, 5, 27, 12, 1),
            );

        transportFactory.lastTransport.addCommandMessage(
          const CollaborationMessageCodec().encodeDocumentResync(resync),
        );
        await Future<void>.delayed(Duration.zero);

        expect(
          coordinator.state.status,
          isNot(CollaborationSessionStatus.error),
        );
        expect(
          coordinator.state.diagnostic?.message,
          'Local edit could not be merged.',
        );
        expect(remoteController.state.controller?.currentPage.strokes, isEmpty);

        coordinator.dispose();
      },
    );

    test('host rejects stale client commands with a document resync', () async {
      final _FakeSignalingClient signalingClient = _FakeSignalingClient();
      final _FakePeerTransportFactory transportFactory =
          _FakePeerTransportFactory();
      final CollaborationSessionCoordinator coordinator =
          CollaborationSessionCoordinator(
            signalingClient: signalingClient,
            transportFactory: transportFactory,
          );
      final InkEditorController hostController = InkEditorController();
      addTearDown(hostController.dispose);
      coordinator.attachEditor(hostController);

      await coordinator.startHostSession();

      final CollaborationCommandEnvelope staleCommand = _strokeCommand(
        commandId: 'stale-client-command',
        originPeerId: 'peer-client',
        documentId: hostController.document.id,
        pageId: hostController.activePageId,
        revision: 2,
      );
      transportFactory.lastTransport.addCommandMessage(
        const CollaborationMessageCodec().encodeCommandEnvelope(staleCommand),
      );
      await Future<void>.delayed(Duration.zero);

      expect(hostController.currentPage.strokes, isEmpty);
      expect(transportFactory.lastTransport.sentCommand, hasLength(1));
      final Object decoded = const CollaborationMessageCodec()
          .decodePeerCommandMessage(
            transportFactory.lastTransport.sentCommand.single,
          );
      expect(decoded, isA<CollaborationDocumentResyncEnvelope>());
      final CollaborationDocumentResyncEnvelope resync =
          decoded as CollaborationDocumentResyncEnvelope;
      expect(resync.rejectedCommandIds, <String>['stale-client-command']);
      expect(resync.snapshot.revision, hostController.documentRevision);

      coordinator.dispose();
    });

    test(
      'rejected command lane snapshots mark coordinator and remote document error',
      () async {
        final _FakeSignalingClient signalingClient = _FakeSignalingClient();
        final _FakePeerTransportFactory transportFactory =
            _FakePeerTransportFactory();
        final RemoteCollaborationSessionController remoteController =
            RemoteCollaborationSessionController();
        addTearDown(remoteController.dispose);
        final CollaborationSessionCoordinator coordinator =
            CollaborationSessionCoordinator(
              signalingClient: signalingClient,
              transportFactory: transportFactory,
              remoteSessionController: remoteController,
            );
        final InkNoteDocument document = InkNoteDocument.empty(
          documentId: 'doc-1',
          firstPageId: 'page-1',
        );
        final CollaborationDocumentSnapshotEnvelope invalidSnapshot =
            CollaborationDocumentSnapshotEnvelope.fromDocument(
              messageId: 'snapshot-message-invalid',
              snapshotId: 'snapshot-invalid',
              document: document,
              activePageId: 'page-missing',
              revision: 0,
              sentAt: DateTime.utc(2026, 5, 27, 12),
            );

        await coordinator.joinClientSession(roomId: 'room-1');
        transportFactory.lastTransport.addCommandMessage(
          const CollaborationMessageCodec().encodeDocumentSnapshot(
            invalidSnapshot,
          ),
        );
        await Future<void>.delayed(Duration.zero);

        expect(coordinator.state.status, CollaborationSessionStatus.error);
        expect(coordinator.state.error?.code, CollaborationErrorCode.wrongPage);
        expect(
          remoteController.state.status,
          RemoteCollaborationDocumentStatus.error,
        );
        expect(
          remoteController.state.error?.code,
          CollaborationErrorCode.wrongPage,
        );

        coordinator.dispose();
      },
    );

    test(
      'malformed command lane payload marks remote document error after snapshot',
      () async {
        final _FakeSignalingClient signalingClient = _FakeSignalingClient();
        final _FakePeerTransportFactory transportFactory =
            _FakePeerTransportFactory();
        final RemoteCollaborationSessionController remoteController =
            RemoteCollaborationSessionController();
        addTearDown(remoteController.dispose);
        final CollaborationSessionCoordinator coordinator =
            CollaborationSessionCoordinator(
              signalingClient: signalingClient,
              transportFactory: transportFactory,
              remoteSessionController: remoteController,
            );
        final InkEditorController hostController = InkEditorController();
        addTearDown(hostController.dispose);
        final CollaborationDocumentSnapshotEnvelope snapshot =
            CollaborationDocumentSnapshotEnvelope.fromDocument(
              messageId: 'snapshot-message-1',
              snapshotId: 'snapshot-1',
              document: hostController.document,
              activePageId: hostController.activePageId,
              revision: hostController.documentRevision,
              sentAt: DateTime.utc(2026, 5, 27, 12),
            );

        await coordinator.joinClientSession(roomId: 'room-1');
        transportFactory.lastTransport.addCommandMessage(
          const CollaborationMessageCodec().encodeDocumentSnapshot(snapshot),
        );
        await Future<void>.delayed(Duration.zero);

        expect(
          remoteController.state.status,
          RemoteCollaborationDocumentStatus.ready,
        );

        transportFactory.lastTransport.addCommandMessage('{not-json');
        await Future<void>.delayed(Duration.zero);

        expect(coordinator.state.status, CollaborationSessionStatus.error);
        expect(
          remoteController.state.status,
          RemoteCollaborationDocumentStatus.error,
        );
        expect(
          remoteController.state.error?.code,
          CollaborationErrorCode.invalidPayload,
        );

        coordinator.dispose();
      },
    );

    test(
      'command lane stream errors mark remote document error after snapshot',
      () async {
        final _FakeSignalingClient signalingClient = _FakeSignalingClient();
        final _FakePeerTransportFactory transportFactory =
            _FakePeerTransportFactory();
        final RemoteCollaborationSessionController remoteController =
            RemoteCollaborationSessionController();
        addTearDown(remoteController.dispose);
        final CollaborationSessionCoordinator coordinator =
            CollaborationSessionCoordinator(
              signalingClient: signalingClient,
              transportFactory: transportFactory,
              remoteSessionController: remoteController,
            );
        final InkEditorController hostController = InkEditorController();
        addTearDown(hostController.dispose);
        final CollaborationDocumentSnapshotEnvelope snapshot =
            CollaborationDocumentSnapshotEnvelope.fromDocument(
              messageId: 'snapshot-message-1',
              snapshotId: 'snapshot-1',
              document: hostController.document,
              activePageId: hostController.activePageId,
              revision: hostController.documentRevision,
              sentAt: DateTime.utc(2026, 5, 27, 12),
            );

        await coordinator.joinClientSession(roomId: 'room-1');
        transportFactory.lastTransport.addCommandMessage(
          const CollaborationMessageCodec().encodeDocumentSnapshot(snapshot),
        );
        await Future<void>.delayed(Duration.zero);

        transportFactory.lastTransport.addCommandError(
          const CollaborationException(
            code: CollaborationErrorCode.invalidPayload,
            message: 'bad command stream',
          ),
        );
        await Future<void>.delayed(Duration.zero);

        expect(coordinator.state.status, CollaborationSessionStatus.error);
        expect(
          remoteController.state.status,
          RemoteCollaborationDocumentStatus.error,
        );
        expect(
          remoteController.state.error?.code,
          CollaborationErrorCode.invalidPayload,
        );

        coordinator.dispose();
      },
    );

    test('keeps drawing connected while chat lane is unavailable', () async {
      final _FakeSignalingClient signalingClient = _FakeSignalingClient();
      final _FakePeerTransportFactory transportFactory =
          _FakePeerTransportFactory();
      final CollaborationSessionCoordinator coordinator =
          CollaborationSessionCoordinator(
            signalingClient: signalingClient,
            transportFactory: transportFactory,
          );

      await coordinator.joinClientSession(roomId: 'room-1');
      transportFactory.lastTransport.emitReadiness(
        const CollaborationLaneReadiness(
          previewReady: true,
          commandReady: true,
          chatReady: false,
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(coordinator.state.status, CollaborationSessionStatus.connected);
      expect(coordinator.state.chatReady, isFalse);

      coordinator.dispose();
    });

    test('sends chat messages as sent locally over chat lane', () async {
      final _FakeSignalingClient signalingClient = _FakeSignalingClient();
      final _FakePeerTransportFactory transportFactory =
          _FakePeerTransportFactory();
      final CollaborationSessionCoordinator coordinator =
          CollaborationSessionCoordinator(
            signalingClient: signalingClient,
            transportFactory: transportFactory,
          );

      await coordinator.joinClientSession(roomId: 'room-1');
      transportFactory.lastTransport.emitReadiness(
        const CollaborationLaneReadiness(
          previewReady: true,
          commandReady: true,
          chatReady: true,
        ),
      );
      await Future<void>.delayed(Duration.zero);

      await coordinator.sendChatMessage('hello');

      expect(transportFactory.lastTransport.sentChat, hasLength(1));
      expect(coordinator.chatStore.messages, hasLength(1));
      expect(
        coordinator.chatStore.messages.single.deliveryState,
        CollaborationChatDeliveryState.sentLocally,
      );

      coordinator.dispose();
    });

    test(
      'rejects spoofed remote chat sender metadata without closing session',
      () async {
        final _FakeSignalingClient signalingClient = _FakeSignalingClient();
        final _FakePeerTransportFactory transportFactory =
            _FakePeerTransportFactory();
        final CollaborationSessionCoordinator coordinator =
            CollaborationSessionCoordinator(
              signalingClient: signalingClient,
              transportFactory: transportFactory,
            );
        const CollaborationMessageCodec codec = CollaborationMessageCodec();

        await coordinator.joinClientSession(roomId: 'room-1');
        transportFactory.lastTransport.emitReadiness(
          const CollaborationLaneReadiness(
            previewReady: true,
            commandReady: true,
            chatReady: true,
          ),
        );
        await Future<void>.delayed(Duration.zero);

        transportFactory.lastTransport.addChatMessage(
          codec.encodeChatMessage(
            CollaborationChatMessageEnvelope(
              messageId: 'chat-1',
              roomId: 'room-1',
              senderPeerId: 'peer-client',
              body: 'spoofed',
              sentAt: DateTime.utc(2026, 5, 21, 12),
            ),
          ),
        );
        await Future<void>.delayed(Duration.zero);

        expect(coordinator.chatStore.messages, isEmpty);
        expect(coordinator.state.status, CollaborationSessionStatus.connected);

        coordinator.dispose();
      },
    );

    test('accepts remote chat and clears chat state on stop', () async {
      final _FakeSignalingClient signalingClient = _FakeSignalingClient();
      final _FakePeerTransportFactory transportFactory =
          _FakePeerTransportFactory();
      final CollaborationSessionCoordinator coordinator =
          CollaborationSessionCoordinator(
            signalingClient: signalingClient,
            transportFactory: transportFactory,
          );
      const CollaborationMessageCodec codec = CollaborationMessageCodec();

      await coordinator.joinClientSession(roomId: 'room-1');
      transportFactory.lastTransport.emitReadiness(
        const CollaborationLaneReadiness(
          previewReady: true,
          commandReady: true,
          chatReady: true,
        ),
      );
      await Future<void>.delayed(Duration.zero);

      transportFactory.lastTransport.addChatMessage(
        codec.encodeChatMessage(
          CollaborationChatMessageEnvelope(
            messageId: 'chat-1',
            roomId: 'room-1',
            senderPeerId: 'peer-host',
            body: 'remote hello',
            sentAt: DateTime.utc(2026, 5, 21, 12),
          ),
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(coordinator.chatStore.messages, hasLength(1));
      expect(coordinator.chatStore.unreadCount, 1);
      expect(
        coordinator.chatStore.messages.single.senderRole,
        CollaborationPeerRole.host,
      );

      await coordinator.stop();

      expect(coordinator.chatStore.messages, isEmpty);
      expect(coordinator.chatStore.unreadCount, 0);

      coordinator.dispose();
    });

    test('peer-scoped chat IDs prevent local and remote collision', () async {
      final _FakeSignalingClient signalingClient = _FakeSignalingClient();
      final _FakePeerTransportFactory transportFactory =
          _FakePeerTransportFactory();
      final CollaborationSessionCoordinator coordinator =
          CollaborationSessionCoordinator(
            signalingClient: signalingClient,
            transportFactory: transportFactory,
          );
      const CollaborationMessageCodec codec = CollaborationMessageCodec();

      await coordinator.joinClientSession(roomId: 'room-1');
      transportFactory.lastTransport.emitReadiness(
        const CollaborationLaneReadiness(
          previewReady: true,
          commandReady: true,
          chatReady: true,
        ),
      );
      await Future<void>.delayed(Duration.zero);

      await coordinator.sendChatMessage('local hello');

      transportFactory.lastTransport.addChatMessage(
        codec.encodeChatMessage(
          CollaborationChatMessageEnvelope(
            messageId: 'peer-host:collaboration:chat:1',
            roomId: 'room-1',
            senderPeerId: 'peer-host',
            body: 'remote hello',
            sentAt: DateTime.utc(2026, 5, 21, 12),
          ),
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(coordinator.chatStore.messages, hasLength(2));
      expect(
        coordinator.chatStore.messages.map(
          (CollaborationChatEntry entry) => entry.messageId,
        ),
        containsAll(<String>[
          'peer-client:collaboration:chat:1',
          'peer-host:collaboration:chat:1',
        ]),
      );

      coordinator.dispose();
    });

    test(
      'rejects malformed remote chat payload without stream failure',
      () async {
        final _FakeSignalingClient signalingClient = _FakeSignalingClient();
        final _FakePeerTransportFactory transportFactory =
            _FakePeerTransportFactory();
        final CollaborationSessionCoordinator coordinator =
            CollaborationSessionCoordinator(
              signalingClient: signalingClient,
              transportFactory: transportFactory,
            );

        await coordinator.joinClientSession(roomId: 'room-1');
        transportFactory.lastTransport.emitReadiness(
          const CollaborationLaneReadiness(
            previewReady: true,
            commandReady: true,
            chatReady: true,
          ),
        );
        await Future<void>.delayed(Duration.zero);

        transportFactory.lastTransport.addChatMessage('{not-json');
        await Future<void>.delayed(Duration.zero);

        expect(coordinator.chatStore.messages, isEmpty);
        expect(coordinator.state.status, CollaborationSessionStatus.connected);

        coordinator.dispose();
      },
    );

    test(
      'drops malformed realtime payload without closing the session',
      () async {
        final _FakeSignalingClient signalingClient = _FakeSignalingClient();
        final _FakePeerTransportFactory transportFactory =
            _FakePeerTransportFactory();
        final CollaborationSessionCoordinator coordinator =
            CollaborationSessionCoordinator(
              signalingClient: signalingClient,
              transportFactory: transportFactory,
            );

        await coordinator.joinClientSession(roomId: 'room-1');
        transportFactory.lastTransport.emitReadiness(
          const CollaborationLaneReadiness(
            previewReady: true,
            commandReady: true,
            chatReady: true,
          ),
        );
        await Future<void>.delayed(Duration.zero);

        transportFactory.lastTransport.addRealtimeMessage('{not-json');
        await Future<void>.delayed(Duration.zero);

        expect(coordinator.remotePreviewStore.latestSamples, isEmpty);
        expect(coordinator.state.status, CollaborationSessionStatus.connected);

        coordinator.dispose();
      },
    );

    test(
      'fails malformed command lane payload with structured error',
      () async {
        final _FakeSignalingClient signalingClient = _FakeSignalingClient();
        final _FakePeerTransportFactory transportFactory =
            _FakePeerTransportFactory();
        final CollaborationSessionCoordinator coordinator =
            CollaborationSessionCoordinator(
              signalingClient: signalingClient,
              transportFactory: transportFactory,
            );

        await coordinator.joinClientSession(roomId: 'room-1');
        transportFactory.lastTransport.emitReadiness(
          const CollaborationLaneReadiness(
            previewReady: true,
            commandReady: true,
            chatReady: true,
          ),
        );
        await Future<void>.delayed(Duration.zero);

        transportFactory.lastTransport.addCommandMessage('{not-json');
        await Future<void>.delayed(Duration.zero);

        expect(coordinator.state.status, CollaborationSessionStatus.error);
        expect(
          coordinator.state.error?.code,
          CollaborationErrorCode.invalidPayload,
        );

        coordinator.dispose();
      },
    );

    test('ignores typing send failures', () async {
      final _FakeSignalingClient signalingClient = _FakeSignalingClient();
      final _FakePeerTransportFactory transportFactory =
          _FakePeerTransportFactory();
      final CollaborationSessionCoordinator coordinator =
          CollaborationSessionCoordinator(
            signalingClient: signalingClient,
            transportFactory: transportFactory,
          );

      await coordinator.joinClientSession(roomId: 'room-1');
      transportFactory.lastTransport.emitReadiness(
        const CollaborationLaneReadiness(
          previewReady: true,
          commandReady: true,
          chatReady: true,
        ),
      );
      await Future<void>.delayed(Duration.zero);
      transportFactory.lastTransport.failChatSend = true;

      await coordinator.sendChatTyping(isTyping: true);

      expect(coordinator.state.status, CollaborationSessionStatus.connected);
      expect(coordinator.chatStore.messages, isEmpty);

      coordinator.dispose();
    });
  });
}

class _FakeSignalingClient implements SignalingClient {
  _FakeSignalingClient({
    this.createRoomCompleter,
    this.joinRoomCompleter,
    this.connectCompleter,
  });

  final Completer<CollaborationPeerCredentials>? createRoomCompleter;
  final Completer<CollaborationPeerCredentials>? joinRoomCompleter;
  final Completer<SignalingConnection>? connectCompleter;
  _FakeSignalingConnection lastConnection = _FakeSignalingConnection();
  int connectCallCount = 0;

  @override
  Future<CollaborationPeerCredentials> createRoom({String? title}) async {
    final Completer<CollaborationPeerCredentials>? completer =
        createRoomCompleter;
    if (completer != null) {
      return completer.future;
    }
    return _credentials(role: CollaborationPeerRole.host);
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
    final Completer<CollaborationPeerCredentials>? completer =
        joinRoomCompleter;
    if (completer != null) {
      return completer.future;
    }
    return _credentials(role: CollaborationPeerRole.client);
  }

  @override
  Future<List<CollaborationRoomSnapshot>> listRooms() async {
    return <CollaborationRoomSnapshot>[_room()];
  }

  @override
  Future<SignalingConnection> connect(
    CollaborationPeerCredentials credentials,
  ) async {
    connectCallCount += 1;
    final Completer<SignalingConnection>? completer = connectCompleter;
    if (completer != null) {
      final SignalingConnection connection = await completer.future;
      if (connection is _FakeSignalingConnection) {
        lastConnection = connection;
      }
      return connection;
    }
    lastConnection = _FakeSignalingConnection();
    return lastConnection;
  }
}

class _FakeSignalingConnection implements SignalingConnection {
  final StreamController<CollaborationSignalingMessage> _messages =
      StreamController<CollaborationSignalingMessage>.broadcast();
  final List<ClientSignalingEnvelope> sent = <ClientSignalingEnvelope>[];
  bool closed = false;

  @override
  Stream<CollaborationSignalingMessage> get messages {
    return _messages.stream;
  }

  void add(CollaborationSignalingMessage message) {
    _messages.add(message);
  }

  @override
  Future<void> close() async {
    if (closed) {
      return;
    }
    closed = true;
    await _messages.close();
  }

  @override
  Future<void> send(ClientSignalingEnvelope envelope) async {
    sent.add(envelope);
  }
}

class _FakePeerTransportFactory implements PeerTransportFactory {
  _FakePeerTransportFactory({
    this.createOfferCompleter,
    this.createAnswerCompleter,
  });

  final Completer<CollaborationSdpPayload>? createOfferCompleter;
  final Completer<CollaborationSdpPayload>? createAnswerCompleter;
  _FakePeerTransport lastTransport = _FakePeerTransport();
  final List<_FakePeerTransport> transports = <_FakePeerTransport>[];

  @override
  PeerTransport createTransport({required CollaborationPeerRole role}) {
    lastTransport = _FakePeerTransport(
      createOfferCompleter: createOfferCompleter,
      createAnswerCompleter: createAnswerCompleter,
    );
    transports.add(lastTransport);
    return lastTransport;
  }
}

class _FakePeerTransport implements PeerTransport {
  _FakePeerTransport({this.createOfferCompleter, this.createAnswerCompleter});

  final Completer<CollaborationSdpPayload>? createOfferCompleter;
  final Completer<CollaborationSdpPayload>? createAnswerCompleter;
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

  bool createdOffer = false;
  bool createdAnswer = false;
  bool closed = false;
  final List<String> sentRealtime = <String>[];
  final List<String> sentCommand = <String>[];
  final List<String> sentChat = <String>[];
  bool failCommandSend = false;
  bool failChatSend = false;

  @override
  Stream<CollaborationIceCandidatePayload> get localIceCandidates {
    return _localIceCandidates.stream;
  }

  @override
  Stream<String> get commandMessages {
    return _commandMessages.stream;
  }

  @override
  Stream<String> get chatMessages {
    return _chatMessages.stream;
  }

  @override
  Stream<CollaborationLaneReadiness> get readyStates {
    return _readyStates.stream;
  }

  @override
  Stream<String> get realtimeMessages {
    return _realtimeMessages.stream;
  }

  void addLocalIce(CollaborationIceCandidatePayload candidate) {
    _localIceCandidates.add(candidate);
  }

  void addChatMessage(String message) {
    _chatMessages.add(message);
  }

  void addCommandMessage(String message) {
    _commandMessages.add(message);
  }

  void addCommandError(Object error) {
    _commandMessages.addError(error);
  }

  void addRealtimeMessage(String message) {
    _realtimeMessages.add(message);
  }

  void emitReadiness(CollaborationLaneReadiness readiness) {
    _readyStates.add(readiness);
  }

  @override
  Future<void> acceptAnswer(CollaborationSdpPayload answer) async {}

  @override
  Future<void> addRemoteIceCandidate(
    CollaborationIceCandidatePayload candidate,
  ) async {}

  @override
  Future<void> close() async {
    if (closed) {
      return;
    }
    closed = true;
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
    createdAnswer = true;
    final Completer<CollaborationSdpPayload>? completer = createAnswerCompleter;
    if (completer != null) {
      return completer.future;
    }
    return const CollaborationSdpPayload(sdp: 'answer-sdp', sdpType: 'answer');
  }

  @override
  Future<CollaborationSdpPayload> createOffer() async {
    createdOffer = true;
    final Completer<CollaborationSdpPayload>? completer = createOfferCompleter;
    if (completer != null) {
      return completer.future;
    }
    return const CollaborationSdpPayload(sdp: 'offer-sdp', sdpType: 'offer');
  }

  @override
  Future<void> sendCommand(String message) async {
    if (failCommandSend) {
      throw const CollaborationException(
        code: CollaborationErrorCode.transportFailure,
        message: 'Command send failed.',
      );
    }
    sentCommand.add(message);
  }

  @override
  Future<void> sendChat(String message) async {
    if (failChatSend) {
      throw const CollaborationException(
        code: CollaborationErrorCode.transportFailure,
        message: 'Chat send failed.',
      );
    }
    sentChat.add(message);
  }

  @override
  Future<void> sendRealtime(String message) async {
    sentRealtime.add(message);
  }
}

CollaborationCommandEnvelope _strokeCommand({
  required String commandId,
  required String originPeerId,
  required String documentId,
  required String pageId,
  required int revision,
}) {
  final InkStroke stroke = InkStroke(
    id: 'stroke-$commandId',
    createdAt: DateTime.utc(2026, 5, 27, 12),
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
    brushStyle: const InkBrushStyle.pen(),
  );
  final InkEditorPublicEvent event = InkEditorPublicEvent(
    eventId: commandId,
    eventName: 'stroke.committed',
    eventVersion: 1,
    eventScope: InkEditorEventScope.document,
    entityIds: <String, String>{'documentId': documentId, 'pageId': pageId},
    occurredAt: DateTime.utc(2026, 5, 27, 12),
    source: 'collaboration.remote',
    documentRevision: revision,
    payload: <String, Object?>{'stroke': stroke.toJson()},
  );
  return CollaborationCommandEnvelope(
    messageId: 'message-$commandId',
    commandId: commandId,
    originPeerId: originPeerId,
    interactionId: 'interaction-$commandId',
    finalizesInteractionId: 'interaction-$commandId',
    documentId: documentId,
    pageId: pageId,
    baseRevision: revision,
    payload: event.toJson(),
  );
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
  final DateTime now = DateTime.utc(2026, 5, 21, 12);
  return CollaborationRoomSnapshot(
    roomId: 'room-1',
    status: CollaborationRoomStatus.ready,
    hostPeerId: 'peer-host',
    clientPeerId: 'peer-client',
    peers: const <CollaborationPeerSnapshot>[
      CollaborationPeerSnapshot(
        peerId: 'peer-host',
        role: CollaborationPeerRole.host,
        connected: true,
      ),
      CollaborationPeerSnapshot(
        peerId: 'peer-client',
        role: CollaborationPeerRole.client,
        connected: true,
      ),
    ],
    createdAt: now,
    updatedAt: now,
  );
}
