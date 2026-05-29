import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/editor_core/domain/entities/ink_note_document.dart';
import 'package:modu_note/workbench/collaboration/collaboration_message_codec.dart';
import 'package:modu_note/workbench/collaboration/collaboration_models.dart';

void main() {
  group('CollaborationMessageCodec', () {
    const CollaborationMessageCodec codec = CollaborationMessageCodec();

    test(
      'encodes client signaling envelopes without server-stamped fields',
      () {
        final ClientSignalingEnvelope envelope = ClientSignalingEnvelope(
          type: 'signal.offer',
          messageId: 'msg-1',
          toPeerId: 'peer-client',
          payload: const <String, Object?>{
            'sdp': 'offer-sdp',
            'sdpType': 'offer',
          },
        );

        final Map<String, Object?> json = codec.decodeJson(
          codec.encodeClientSignalingEnvelope(envelope),
        );

        expect(json['protocolVersion'], 1);
        expect(json['type'], 'signal.offer');
        expect(json['toPeerId'], 'peer-client');
        expect(json.containsKey('roomId'), isFalse);
        expect(json.containsKey('fromPeerId'), isFalse);
        expect(json.containsKey('sentAt'), isFalse);
      },
    );

    test('decodes server-stamped signaling relays', () {
      final CollaborationSignalingMessage message = codec
          .decodeServerSignalingJson(<String, Object?>{
            'protocolVersion': 1,
            'type': 'signal.answer',
            'messageId': 'msg-answer',
            'roomId': 'room-1',
            'fromPeerId': 'peer-client',
            'toPeerId': 'peer-host',
            'sentAt': '2026-05-21T12:00:00.000Z',
            'payload': <String, Object?>{
              'sdp': 'answer-sdp',
              'sdpType': 'answer',
            },
          });

      expect(message, isA<ServerSignalingRelay>());
      final ServerSignalingRelay relay = message as ServerSignalingRelay;
      expect(relay.fromPeerId, 'peer-client');
      expect(relay.payload['sdpType'], 'answer');
    });

    test('rejects missing or unsupported protocol versions', () {
      expect(
        () => codec.decodeServerSignalingJson(<String, Object?>{
          'protocolVersion': 2,
          'type': 'peer.joined',
          'messageId': 'presence-1',
          'roomId': 'room-1',
          'peer': <String, Object?>{
            'peerId': 'peer-client',
            'role': 'client',
            'connected': true,
          },
          'sentAt': '2026-05-21T12:00:00.000Z',
        }),
        throwsA(
          isA<CollaborationException>().having(
            (CollaborationException error) => error.code,
            'code',
            CollaborationErrorCode.unsupportedProtocolVersion,
          ),
        ),
      );
    });

    test('keeps preview and command messages on peer DataChannel shapes', () {
      final CollaborationPreviewSample sample = CollaborationPreviewSample(
        messageId: 'preview-1',
        interactionId: 'interaction-1',
        seq: 3,
        documentId: 'doc-1',
        pageId: 'page-1',
        x: 12,
        y: 18,
        pressure: 0.5,
        sentAt: DateTime.utc(2026, 5, 21, 12),
      );
      final Object decodedPreview = codec.decodePeerMessage(
        codec.encodePreviewSample(sample),
      );

      expect(decodedPreview, isA<CollaborationPreviewSample>());

      final CollaborationCommandEnvelope command = CollaborationCommandEnvelope(
        messageId: 'command-1',
        commandId: 'cmd-1',
        originPeerId: 'peer-client',
        interactionId: 'interaction-1',
        finalizesInteractionId: 'interaction-1',
        documentId: 'doc-1',
        pageId: 'page-1',
        baseRevision: 4,
        payload: const <String, Object?>{'eventName': 'stroke.committed'},
      );
      final Object decodedCommand = codec.decodePeerMessage(
        codec.encodeCommandEnvelope(command),
      );

      expect(decodedCommand, isA<CollaborationCommandEnvelope>());
      expect(
        (decodedCommand as CollaborationCommandEnvelope).finalizesInteractionId,
        'interaction-1',
      );
    });

    test('round trips document snapshots over peer command lane shape', () {
      final InkNoteDocument document = InkNoteDocument.empty(
        documentId: 'doc-1',
        firstPageId: 'page-1',
      );
      final CollaborationDocumentSnapshotEnvelope snapshot =
          CollaborationDocumentSnapshotEnvelope.fromDocument(
            messageId: 'snapshot-message-1',
            snapshotId: 'snapshot-1',
            document: document,
            activePageId: 'page-1',
            revision: 4,
            sentAt: DateTime.utc(2026, 5, 27, 12),
          );

      final Object decoded = codec.decodePeerMessage(
        codec.encodeDocumentSnapshot(snapshot),
      );

      expect(decoded, isA<CollaborationDocumentSnapshotEnvelope>());
      final CollaborationDocumentSnapshotEnvelope decodedSnapshot =
          decoded as CollaborationDocumentSnapshotEnvelope;
      expect(decodedSnapshot.documentPayloadVersion, 1);
      expect(decodedSnapshot.toDocument(), document);
    });

    test('round trips document resync over peer command lane shape', () {
      final InkNoteDocument document = InkNoteDocument.empty(
        documentId: 'doc-1',
        firstPageId: 'page-1',
      );
      final CollaborationDocumentSnapshotEnvelope snapshot =
          CollaborationDocumentSnapshotEnvelope.fromDocument(
            messageId: 'snapshot-message-1',
            snapshotId: 'snapshot-1',
            document: document,
            activePageId: 'page-1',
            revision: 4,
            sentAt: DateTime.utc(2026, 5, 27, 12),
          );
      final CollaborationDocumentResyncEnvelope resync =
          CollaborationDocumentResyncEnvelope(
            messageId: 'resync-1',
            rejectedCommandIds: const <String>['cmd-stale'],
            snapshot: snapshot,
            reason: 'stale revision',
            sentAt: DateTime.utc(2026, 5, 27, 12, 1),
          );

      final Object decoded = codec.decodePeerCommandMessage(
        codec.encodeDocumentResync(resync),
      );

      expect(decoded, isA<CollaborationDocumentResyncEnvelope>());
      final CollaborationDocumentResyncEnvelope decodedResync =
          decoded as CollaborationDocumentResyncEnvelope;
      expect(decodedResync.rejectedCommandIds, <String>['cmd-stale']);
      expect(decodedResync.snapshot.toDocument(), document);
    });

    test('rejects malformed document resync envelopes', () {
      final InkNoteDocument document = InkNoteDocument.empty(
        documentId: 'doc-1',
        firstPageId: 'page-1',
      );
      final CollaborationDocumentSnapshotEnvelope snapshot =
          CollaborationDocumentSnapshotEnvelope.fromDocument(
            messageId: 'snapshot-message-1',
            snapshotId: 'snapshot-1',
            document: document,
            activePageId: 'page-1',
            revision: 4,
            sentAt: DateTime.utc(2026, 5, 27, 12),
          );

      expect(
        () => codec.decodePeerCommandMessage(
          codec.encodeJson(<String, Object?>{
            'protocolVersion': 1,
            'type': 'document.resync',
            'messageId': 'resync-1',
            'rejectedCommandIds': const <String>[],
            'snapshot': snapshot.toJson(),
            'reason': 'stale revision',
            'sentAt': '2026-05-27T12:01:00.000Z',
          }),
        ),
        throwsA(
          isA<CollaborationException>().having(
            (CollaborationException error) => error.code,
            'code',
            CollaborationErrorCode.invalidPayload,
          ),
        ),
      );
      expect(
        () => codec.decodePeerCommandMessage(
          codec.encodeJson(<String, Object?>{
            'protocolVersion': 1,
            'type': 'document.resync',
            'messageId': 'resync-1',
            'rejectedCommandIds': const <String>['cmd-stale'],
            'snapshot': snapshot.toJson(),
            'reason': '  ',
            'sentAt': '2026-05-27T12:01:00.000Z',
          }),
        ),
        throwsA(
          isA<CollaborationException>().having(
            (CollaborationException error) => error.code,
            'code',
            CollaborationErrorCode.invalidPayload,
          ),
        ),
      );
    });

    test('rejects unsupported document snapshot payload versions', () {
      expect(
        () => codec.decodePeerMessage(
          codec.encodeJson(<String, Object?>{
            'protocolVersion': 1,
            'type': 'document.snapshot',
            'messageId': 'snapshot-message-1',
            'snapshotId': 'snapshot-1',
            'documentId': 'doc-1',
            'activePageId': 'page-1',
            'revision': 4,
            'documentPayloadVersion': 2,
            'payload': <String, Object?>{'document': <String, Object?>{}},
            'sentAt': '2026-05-27T12:00:00.000Z',
          }),
        ),
        throwsA(
          isA<CollaborationException>().having(
            (CollaborationException error) => error.code,
            'code',
            CollaborationErrorCode.unsupportedDocumentPayloadVersion,
          ),
        ),
      );
    });

    test('rejects missing document snapshot payload versions', () {
      expect(
        () => codec.decodePeerMessage(
          codec.encodeJson(<String, Object?>{
            'protocolVersion': 1,
            'type': 'document.snapshot',
            'messageId': 'snapshot-message-1',
            'snapshotId': 'snapshot-1',
            'documentId': 'doc-1',
            'activePageId': 'page-1',
            'revision': 4,
            'payload': <String, Object?>{'document': <String, Object?>{}},
            'sentAt': '2026-05-27T12:00:00.000Z',
          }),
        ),
        throwsA(
          isA<CollaborationException>().having(
            (CollaborationException error) => error.code,
            'code',
            CollaborationErrorCode.unsupportedDocumentPayloadVersion,
          ),
        ),
      );
    });

    test('rejects peer messages on the wrong DataChannel lane', () {
      final InkNoteDocument document = InkNoteDocument.empty(
        documentId: 'doc-1',
        firstPageId: 'page-1',
      );
      final CollaborationDocumentSnapshotEnvelope snapshot =
          CollaborationDocumentSnapshotEnvelope.fromDocument(
            messageId: 'snapshot-message-1',
            snapshotId: 'snapshot-1',
            document: document,
            activePageId: 'page-1',
            revision: 4,
            sentAt: DateTime.utc(2026, 5, 27, 12),
          );
      final CollaborationPreviewSample sample = CollaborationPreviewSample(
        messageId: 'preview-1',
        interactionId: 'interaction-1',
        seq: 1,
        documentId: 'doc-1',
        pageId: 'page-1',
        x: 10,
        y: 10,
        pressure: 1,
        sentAt: DateTime.utc(2026, 5, 27, 12),
      );

      expect(
        () => codec.decodePeerRealtimeMessage(
          codec.encodeDocumentSnapshot(snapshot),
        ),
        throwsA(
          isA<CollaborationException>().having(
            (CollaborationException error) => error.code,
            'code',
            CollaborationErrorCode.unsupportedMessageType,
          ),
        ),
      );
      expect(
        () => codec.decodePeerCommandMessage(codec.encodePreviewSample(sample)),
        throwsA(
          isA<CollaborationException>().having(
            (CollaborationException error) => error.code,
            'code',
            CollaborationErrorCode.unsupportedMessageType,
          ),
        ),
      );
    });

    test('round trips chat messages without sender role on the wire', () {
      final CollaborationChatMessageEnvelope message =
          CollaborationChatMessageEnvelope(
            messageId: 'chat-1',
            roomId: 'room-1',
            senderPeerId: 'peer-host',
            body: 'Check this part',
            sentAt: DateTime.utc(2026, 5, 25, 12),
          );

      final Map<String, Object?> encoded = codec.decodeJson(
        codec.encodeChatMessage(message),
      );
      final Object decoded = codec.decodePeerMessage(
        codec.encodeChatMessage(message),
      );

      expect(encoded.containsKey('senderRole'), isFalse);
      expect(decoded, isA<CollaborationChatMessageEnvelope>());
      expect(
        (decoded as CollaborationChatMessageEnvelope).body,
        'Check this part',
      );
    });

    test('round trips chat typing indicators', () {
      final CollaborationChatTypingEnvelope typing =
          CollaborationChatTypingEnvelope(
            messageId: 'typing-1',
            roomId: 'room-1',
            senderPeerId: 'peer-client',
            isTyping: true,
            sentAt: DateTime.utc(2026, 5, 25, 12),
          );

      final Object decoded = codec.decodePeerMessage(
        codec.encodeChatTyping(typing),
      );

      expect(decoded, isA<CollaborationChatTypingEnvelope>());
      expect((decoded as CollaborationChatTypingEnvelope).isTyping, isTrue);
    });

    test('rejects invalid chat body payloads', () {
      expect(
        () => codec.encodeChatMessage(
          CollaborationChatMessageEnvelope(
            messageId: 'chat-1',
            roomId: 'room-1',
            senderPeerId: 'peer-host',
            body: '   ',
            sentAt: DateTime.utc(2026, 5, 25, 12),
          ),
        ),
        throwsA(
          isA<CollaborationException>().having(
            (CollaborationException error) => error.code,
            'code',
            CollaborationErrorCode.invalidPayload,
          ),
        ),
      );
    });
  });
}
