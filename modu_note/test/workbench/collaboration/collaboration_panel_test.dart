import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/workbench/collaboration/collaboration_chat_store.dart';
import 'package:modu_note/workbench/collaboration/collaboration_models.dart';
import 'package:modu_note/workbench/collaboration/collaboration_session_coordinator.dart';
import 'package:modu_note/workbench/collaboration/peer_transport.dart';
import 'package:modu_note/workbench/collaboration/signaling_client.dart';
import 'package:modu_note/workbench/collaboration/widgets/collaboration_panel.dart';

void main() {
  group('CollaborationPanel', () {
    testWidgets(
      'shows chat view with disabled composer when chat is unavailable',
      (WidgetTester tester) async {
        final CollaborationSessionCoordinator coordinator =
            CollaborationSessionCoordinator(
              signalingClient: _PanelSignalingClient(),
              transportFactory: _PanelTransportFactory(),
            );
        addTearDown(coordinator.dispose);

        await tester.pumpWidget(_panelApp(coordinator));
        await tester.tap(find.byKey(const Key('collaboration-chat-tab')));
        await tester.pump();

        expect(
          find.byKey(const Key('collaboration-chat-empty-state')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('collaboration-chat-unavailable-label')),
          findsOneWidget,
        );
        final IconButton sendButton = tester.widget<IconButton>(
          find.byKey(const Key('collaboration-chat-send-button')),
        );
        expect(sendButton.onPressed, isNull);
      },
    );

    testWidgets('clears unread count when opening chat view', (
      WidgetTester tester,
    ) async {
      final CollaborationSessionCoordinator coordinator =
          CollaborationSessionCoordinator(
            signalingClient: _PanelSignalingClient(),
            transportFactory: _PanelTransportFactory(),
          );
      addTearDown(coordinator.dispose);

      coordinator.chatStore.acceptRemote(
        CollaborationChatEntry(
          messageId: 'chat-1',
          roomId: 'room-1',
          senderPeerId: 'peer-host',
          senderRole: CollaborationPeerRole.host,
          body: 'remote message',
          sentAt: DateTime.utc(2026, 5, 25, 12),
          isLocal: false,
          deliveryState: CollaborationChatDeliveryState.received,
        ),
        visible: false,
      );

      await tester.pumpWidget(_panelApp(coordinator));

      expect(find.text('Chat 1'), findsOneWidget);

      await tester.tap(find.byKey(const Key('collaboration-chat-tab')));
      await tester.pumpAndSettle();

      expect(coordinator.chatStore.unreadCount, 0);
      expect(find.text('remote message'), findsOneWidget);
    });
  });
}

Widget _panelApp(CollaborationSessionCoordinator coordinator) {
  return MaterialApp(
    home: Scaffold(
      body: Center(
        child: SizedBox(
          width: 520,
          child: CollaborationPanel(coordinator: coordinator),
        ),
      ),
    ),
  );
}

class _PanelSignalingClient implements SignalingClient {
  @override
  Future<SignalingConnection> connect(
    CollaborationPeerCredentials credentials,
  ) {
    throw UnimplementedError();
  }

  @override
  Future<CollaborationPeerCredentials> createRoom({String? title}) {
    throw UnimplementedError();
  }

  @override
  Future<CollaborationRoomSnapshot> getRoom(String roomId) {
    throw UnimplementedError();
  }

  @override
  Future<CollaborationPeerCredentials> joinRoom({
    required String roomId,
    String? displayName,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<List<CollaborationRoomSnapshot>> listRooms() {
    throw UnimplementedError();
  }
}

class _PanelTransportFactory implements PeerTransportFactory {
  @override
  PeerTransport createTransport({required CollaborationPeerRole role}) {
    throw UnimplementedError();
  }
}
