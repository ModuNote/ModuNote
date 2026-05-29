import 'dart:convert';

import 'package:modu_note/editor_core/infrastructure/persistence/ink_json.dart';
import 'package:modu_note/workbench/collaboration/collaboration_models.dart';

/// JSON codec for collaboration signaling and peer DataChannel envelopes.
class CollaborationMessageCodec {
  /// Creates a collaboration message codec.
  const CollaborationMessageCodec();

  /// Encodes a JSON map as a compact transport string.
  String encodeJson(JsonMap json) {
    return jsonEncode(json);
  }

  /// Decodes a transport string into a JSON map.
  JsonMap decodeJson(String value) {
    final Object? decoded;
    try {
      decoded = jsonDecode(value);
    } on FormatException {
      throw const CollaborationException(
        code: CollaborationErrorCode.invalidPayload,
        message: 'Collaboration payload must be valid JSON.',
      );
    }
    if (decoded is! Map<Object?, Object?>) {
      throw const CollaborationException(
        code: CollaborationErrorCode.invalidPayload,
        message: 'Collaboration payload must be a JSON object.',
      );
    }
    return Map<String, Object?>.from(decoded);
  }

  /// Encodes a client-sent signaling envelope.
  String encodeClientSignalingEnvelope(ClientSignalingEnvelope envelope) {
    _validateProtocolVersion(envelope.protocolVersion);
    _validateSignalingType(envelope.type);
    return encodeJson(envelope.toJson());
  }

  /// Decodes a server-sent signaling, presence, or error envelope.
  CollaborationSignalingMessage decodeServerSignalingMessage(String value) {
    return decodeServerSignalingJson(decodeJson(value));
  }

  /// Decodes a server-sent signaling, presence, or error JSON envelope.
  CollaborationSignalingMessage decodeServerSignalingJson(JsonMap json) {
    _validateProtocolVersion(jsonInt(json['protocolVersion']));
    final String type = jsonString(json['type']);
    return switch (type) {
      'signal.offer' ||
      'signal.answer' ||
      'signal.iceCandidate' => ServerSignalingRelay(
        type: type,
        messageId: jsonString(json['messageId']),
        roomId: jsonString(json['roomId']),
        fromPeerId: jsonString(json['fromPeerId']),
        toPeerId: jsonString(json['toPeerId']),
        sentAt: DateTime.parse(jsonString(json['sentAt'])),
        payload: jsonMap(json['payload']),
      ),
      'peer.joined' || 'peer.left' => CollaborationPeerPresence(
        type: type,
        messageId: jsonString(json['messageId']),
        roomId: jsonString(json['roomId']),
        peer: CollaborationPeerSnapshot.fromJson(jsonMap(json['peer'])),
        sentAt: DateTime.parse(jsonString(json['sentAt'])),
      ),
      'error' => CollaborationErrorEnvelope(
        messageId: jsonString(json['messageId']),
        roomId: json['roomId'] as String?,
        code: CollaborationErrorCode.fromJson(json['code']),
        message: jsonString(json['message']),
        sentAt: DateTime.parse(jsonString(json['sentAt'])),
      ),
      _ => throw CollaborationException(
        code: CollaborationErrorCode.unsupportedMessageType,
        message: 'Unsupported signaling message type: $type.',
      ),
    };
  }

  /// Encodes a realtime preview sample for the unreliable peer lane.
  String encodePreviewSample(CollaborationPreviewSample sample) {
    _validateProtocolVersion(sample.protocolVersion);
    return encodeJson(sample.toJson());
  }

  /// Encodes a durable command for the reliable peer lane.
  String encodeCommandEnvelope(CollaborationCommandEnvelope command) {
    _validateProtocolVersion(command.protocolVersion);
    return encodeJson(command.toJson());
  }

  /// Encodes a document snapshot for the reliable peer command lane.
  String encodeDocumentSnapshot(
    CollaborationDocumentSnapshotEnvelope snapshot,
  ) {
    _validateProtocolVersion(snapshot.protocolVersion);
    _validateDocumentPayloadVersion(snapshot.documentPayloadVersion);
    return encodeJson(snapshot.toJson());
  }

  /// Encodes a host-authored resync envelope for the command lane.
  String encodeDocumentResync(CollaborationDocumentResyncEnvelope resync) {
    _validateProtocolVersion(resync.protocolVersion);
    _validateProtocolVersion(resync.snapshot.protocolVersion);
    _validateDocumentPayloadVersion(resync.snapshot.documentPayloadVersion);
    return encodeJson(resync.toJson());
  }

  /// Encodes a text chat message for the reliable peer chat lane.
  String encodeChatMessage(CollaborationChatMessageEnvelope message) {
    _validateProtocolVersion(message.protocolVersion);
    _validateChatBody(message.body);
    return encodeJson(message.toJson());
  }

  /// Encodes a typing state message for the reliable peer chat lane.
  String encodeChatTyping(CollaborationChatTypingEnvelope typing) {
    _validateProtocolVersion(typing.protocolVersion);
    return encodeJson(typing.toJson());
  }

  /// Decodes a peer DataChannel message from either lane.
  Object decodePeerMessage(String value) {
    final JsonMap json = decodeJson(value);
    _validateProtocolVersion(jsonInt(json['protocolVersion']));
    final String type = jsonString(json['type']);
    return switch (type) {
      'preview.pen.sample' => CollaborationPreviewSample.fromJson(json),
      'document.snapshot' => CollaborationDocumentSnapshotEnvelope.fromJson(
        json,
      ),
      'document.resync' => CollaborationDocumentResyncEnvelope.fromJson(json),
      'command.stroke.commit' => CollaborationCommandEnvelope.fromJson(json),
      'chat.message' => _decodeChatMessage(json),
      'chat.typing' => _decodeChatTyping(json),
      _ => throw CollaborationException(
        code: CollaborationErrorCode.unsupportedMessageType,
        message: 'Unsupported peer message type: $type.',
      ),
    };
  }

  /// Decodes a message from the unreliable realtime preview lane.
  CollaborationPreviewSample decodePeerRealtimeMessage(String value) {
    final Object decoded = decodePeerMessage(value);
    if (decoded is CollaborationPreviewSample) {
      return decoded;
    }
    throw const CollaborationException(
      code: CollaborationErrorCode.unsupportedMessageType,
      message: 'Peer realtime lane accepts only preview messages.',
    );
  }

  /// Decodes a message from the reliable command lane.
  Object decodePeerCommandMessage(String value) {
    final Object decoded = decodePeerMessage(value);
    if (decoded is CollaborationDocumentSnapshotEnvelope ||
        decoded is CollaborationDocumentResyncEnvelope ||
        decoded is CollaborationCommandEnvelope) {
      return decoded;
    }
    throw const CollaborationException(
      code: CollaborationErrorCode.unsupportedMessageType,
      message:
          'Peer command lane accepts only snapshot, resync, or command messages.',
    );
  }

  CollaborationChatMessageEnvelope _decodeChatMessage(JsonMap json) {
    final CollaborationChatMessageEnvelope message =
        CollaborationChatMessageEnvelope.fromJson(json);
    _validateChatBody(message.body);
    return message;
  }

  CollaborationChatTypingEnvelope _decodeChatTyping(JsonMap json) {
    if (json['isTyping'] is! bool) {
      throw const CollaborationException(
        code: CollaborationErrorCode.invalidPayload,
        message: 'Chat typing payload must include a boolean state.',
      );
    }
    return CollaborationChatTypingEnvelope.fromJson(json);
  }

  void _validateProtocolVersion(int protocolVersion) {
    if (protocolVersion == collaborationProtocolVersion) {
      return;
    }
    throw CollaborationException(
      code: CollaborationErrorCode.unsupportedProtocolVersion,
      message: 'Unsupported collaboration protocol version.',
    );
  }

  void _validateDocumentPayloadVersion(int documentPayloadVersion) {
    if (documentPayloadVersion == collaborationDocumentPayloadVersion) {
      return;
    }
    throw const CollaborationException(
      code: CollaborationErrorCode.unsupportedDocumentPayloadVersion,
      message: 'Unsupported collaboration document payload version.',
    );
  }

  void _validateSignalingType(String type) {
    if (type == 'signal.offer' ||
        type == 'signal.answer' ||
        type == 'signal.iceCandidate') {
      return;
    }
    throw CollaborationException(
      code: CollaborationErrorCode.unsupportedMessageType,
      message: 'Unsupported signaling message type: $type.',
    );
  }

  void _validateChatBody(String body) {
    if (body.trim().isEmpty) {
      throw const CollaborationException(
        code: CollaborationErrorCode.invalidPayload,
        message: 'Chat message body must not be empty.',
      );
    }
    if (body.length > collaborationChatMessageMaxLength) {
      throw const CollaborationException(
        code: CollaborationErrorCode.invalidPayload,
        message: 'Chat message body is too long.',
      );
    }
  }
}

/// Creates deterministic message identifiers for one collaboration session.
class CollaborationMessageIdGenerator {
  /// Creates a message ID generator.
  CollaborationMessageIdGenerator({required this.prefix});

  /// Prefix that scopes generated identifiers.
  final String prefix;

  int _nextValue = 0;

  /// Returns the next message identifier.
  String nextId(String kind) {
    _nextValue += 1;
    return '$prefix:$kind:$_nextValue';
  }
}
