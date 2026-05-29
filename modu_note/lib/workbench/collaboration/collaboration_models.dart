import 'package:modu_note/editor_core/domain/events/ink_editor_public_event.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_realtime_event.dart';
import 'package:modu_note/editor_core/domain/entities/ink_note_document.dart';
import 'package:modu_note/editor_core/infrastructure/persistence/ink_json.dart';

/// Supported protocol version for signaling and peer collaboration envelopes.
const int collaborationProtocolVersion = 1;

/// Supported editor document payload version for collaboration snapshots.
const int collaborationDocumentPayloadVersion = 1;

/// WebSocket subprotocol selected by the signaling server.
const String signalingSubprotocol = 'modu-note.v1';

/// Prefix for the peer-token credential subprotocol sent by clients.
const String peerTokenSubprotocolPrefix = 'peer-token.';

/// Maximum accepted UTF-16 code unit length for one chat message body.
const int collaborationChatMessageMaxLength = 1000;

/// Role assigned to a peer in the first two-party collaboration milestone.
enum CollaborationPeerRole {
  /// Host peer that owns the local note and creates WebRTC offers.
  host,

  /// Client peer that joins a host room and answers WebRTC offers.
  client;

  /// Restores a role from the signaling wire value.
  static CollaborationPeerRole fromJson(Object? value) {
    return switch (jsonString(value)) {
      'host' => CollaborationPeerRole.host,
      'client' => CollaborationPeerRole.client,
      final String unsupported => throw ArgumentError.value(
        unsupported,
        'value',
        'Unsupported collaboration peer role',
      ),
    };
  }

  /// Converts the role into the signaling wire value.
  String toJsonValue() {
    return switch (this) {
      CollaborationPeerRole.host => 'host',
      CollaborationPeerRole.client => 'client',
    };
  }
}

/// Lifecycle status exposed by public room snapshots.
enum CollaborationRoomStatus {
  /// The host has created a room and is waiting for one client.
  waitingForClient,

  /// Both host and client peers have been registered.
  ready;

  /// Restores a room status from the signaling wire value.
  static CollaborationRoomStatus fromJson(Object? value) {
    return switch (jsonString(value)) {
      'waitingForClient' => CollaborationRoomStatus.waitingForClient,
      'ready' => CollaborationRoomStatus.ready,
      final String unsupported => throw ArgumentError.value(
        unsupported,
        'value',
        'Unsupported collaboration room status',
      ),
    };
  }

  /// Converts the status into the signaling wire value.
  String toJsonValue() {
    return switch (this) {
      CollaborationRoomStatus.waitingForClient => 'waitingForClient',
      CollaborationRoomStatus.ready => 'ready',
    };
  }
}

/// Stable structured error code used by collaboration boundaries.
enum CollaborationErrorCode {
  /// A requested room does not exist.
  roomNotFound,

  /// The room already contains the supported host and client peers.
  roomFull,

  /// A requested peer does not exist.
  peerNotFound,

  /// A peer token is missing, invalid, or rejected.
  invalidToken,

  /// The same peer is already connected.
  duplicateConnection,

  /// Incoming data failed structural validation.
  invalidPayload,

  /// Incoming data used a missing or unsupported protocol version.
  unsupportedProtocolVersion,

  /// Incoming snapshot data used an unsupported document payload version.
  unsupportedDocumentPayloadVersion,

  /// A durable command arrived before a remote document snapshot was applied.
  missingSnapshot,

  /// A durable command targeted a different document.
  wrongDocument,

  /// A durable command targeted a different page.
  wrongPage,

  /// A durable command used a stale or incompatible document revision.
  staleRevision,

  /// A durable command repeated an already accepted command identifier.
  duplicateCommand,

  /// Incoming signaling data claimed the wrong sender.
  senderMismatch,

  /// Incoming data used an unsupported message type.
  unsupportedMessageType,

  /// The addressed peer is registered but not reachable.
  targetUnavailable,

  /// A lower-level network operation failed.
  networkFailure,

  /// A WebRTC operation failed.
  transportFailure;

  /// Restores an error code from the server or local wire value.
  static CollaborationErrorCode fromJson(Object? value) {
    return switch (jsonString(value)) {
      'roomNotFound' => CollaborationErrorCode.roomNotFound,
      'roomFull' => CollaborationErrorCode.roomFull,
      'peerNotFound' => CollaborationErrorCode.peerNotFound,
      'invalidToken' => CollaborationErrorCode.invalidToken,
      'duplicateConnection' => CollaborationErrorCode.duplicateConnection,
      'invalidPayload' => CollaborationErrorCode.invalidPayload,
      'unsupportedProtocolVersion' =>
        CollaborationErrorCode.unsupportedProtocolVersion,
      'unsupportedDocumentPayloadVersion' =>
        CollaborationErrorCode.unsupportedDocumentPayloadVersion,
      'missingSnapshot' => CollaborationErrorCode.missingSnapshot,
      'wrongDocument' => CollaborationErrorCode.wrongDocument,
      'wrongPage' => CollaborationErrorCode.wrongPage,
      'staleRevision' => CollaborationErrorCode.staleRevision,
      'duplicateCommand' => CollaborationErrorCode.duplicateCommand,
      'senderMismatch' => CollaborationErrorCode.senderMismatch,
      'unsupportedMessageType' => CollaborationErrorCode.unsupportedMessageType,
      'targetUnavailable' => CollaborationErrorCode.targetUnavailable,
      'networkFailure' => CollaborationErrorCode.networkFailure,
      'transportFailure' => CollaborationErrorCode.transportFailure,
      final String unsupported => throw ArgumentError.value(
        unsupported,
        'value',
        'Unsupported collaboration error code',
      ),
    };
  }

  /// Converts this error code into a wire-safe value.
  String toJsonValue() {
    return switch (this) {
      CollaborationErrorCode.roomNotFound => 'roomNotFound',
      CollaborationErrorCode.roomFull => 'roomFull',
      CollaborationErrorCode.peerNotFound => 'peerNotFound',
      CollaborationErrorCode.invalidToken => 'invalidToken',
      CollaborationErrorCode.duplicateConnection => 'duplicateConnection',
      CollaborationErrorCode.invalidPayload => 'invalidPayload',
      CollaborationErrorCode.unsupportedProtocolVersion =>
        'unsupportedProtocolVersion',
      CollaborationErrorCode.unsupportedDocumentPayloadVersion =>
        'unsupportedDocumentPayloadVersion',
      CollaborationErrorCode.missingSnapshot => 'missingSnapshot',
      CollaborationErrorCode.wrongDocument => 'wrongDocument',
      CollaborationErrorCode.wrongPage => 'wrongPage',
      CollaborationErrorCode.staleRevision => 'staleRevision',
      CollaborationErrorCode.duplicateCommand => 'duplicateCommand',
      CollaborationErrorCode.senderMismatch => 'senderMismatch',
      CollaborationErrorCode.unsupportedMessageType => 'unsupportedMessageType',
      CollaborationErrorCode.targetUnavailable => 'targetUnavailable',
      CollaborationErrorCode.networkFailure => 'networkFailure',
      CollaborationErrorCode.transportFailure => 'transportFailure',
    };
  }
}

/// Exception thrown when a collaboration boundary rejects an operation.
class CollaborationException implements Exception {
  /// Creates a structured collaboration exception.
  const CollaborationException({required this.code, required this.message});

  /// Stable machine-readable error code.
  final CollaborationErrorCode code;

  /// Redacted human-readable diagnostic message.
  final String message;

  @override
  String toString() {
    return 'CollaborationException(${code.toJsonValue()}): $message';
  }
}

/// Public peer metadata exposed in room snapshots and presence messages.
class CollaborationPeerSnapshot {
  /// Creates a peer snapshot.
  const CollaborationPeerSnapshot({
    required this.peerId,
    required this.role,
    required this.connected,
  });

  /// Restores a peer snapshot from JSON.
  factory CollaborationPeerSnapshot.fromJson(JsonMap json) {
    return CollaborationPeerSnapshot(
      peerId: jsonString(json['peerId']),
      role: CollaborationPeerRole.fromJson(json['role']),
      connected: json['connected'] == null ? false : json['connected']! as bool,
    );
  }

  /// Public peer identifier.
  final String peerId;

  /// Peer role in the two-party room.
  final CollaborationPeerRole role;

  /// Whether the peer currently owns an active signaling WebSocket.
  final bool connected;

  /// Converts the snapshot into JSON.
  JsonMap toJson() {
    return <String, Object?>{
      'peerId': peerId,
      'role': role.toJsonValue(),
      'connected': connected,
    };
  }
}

/// Public room state returned by the FastAPI signaling server.
class CollaborationRoomSnapshot {
  /// Creates a room snapshot.
  const CollaborationRoomSnapshot({
    required this.roomId,
    required this.status,
    required this.hostPeerId,
    required this.clientPeerId,
    required this.peers,
    required this.createdAt,
    required this.updatedAt,
  });

  /// Restores a room snapshot from JSON.
  factory CollaborationRoomSnapshot.fromJson(JsonMap json) {
    return CollaborationRoomSnapshot(
      roomId: jsonString(json['roomId']),
      status: CollaborationRoomStatus.fromJson(json['status']),
      hostPeerId: jsonString(json['hostPeerId']),
      clientPeerId: json['clientPeerId'] as String?,
      peers: jsonList(json['peers'])
          .map((Object? value) {
            return CollaborationPeerSnapshot.fromJson(jsonMap(value));
          })
          .toList(growable: false),
      createdAt: DateTime.parse(jsonString(json['createdAt'])),
      updatedAt: DateTime.parse(jsonString(json['updatedAt'])),
    );
  }

  /// Public room identifier shown as the room code for now.
  final String roomId;

  /// Room lifecycle status.
  final CollaborationRoomStatus status;

  /// Peer identifier assigned to the host.
  final String hostPeerId;

  /// Peer identifier assigned to the client once one registers.
  final String? clientPeerId;

  /// Public peer snapshots for the room.
  final List<CollaborationPeerSnapshot> peers;

  /// Server timestamp for room creation.
  final DateTime createdAt;

  /// Server timestamp for the latest room update.
  final DateTime updatedAt;

  /// Converts the snapshot into JSON.
  JsonMap toJson() {
    return <String, Object?>{
      'roomId': roomId,
      'status': status.toJsonValue(),
      'hostPeerId': hostPeerId,
      'clientPeerId': clientPeerId,
      'peers': peers
          .map((CollaborationPeerSnapshot peer) => peer.toJson())
          .toList(),
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }
}

/// Room-scoped credentials owned by one registered peer.
class CollaborationPeerCredentials {
  /// Creates peer credentials.
  const CollaborationPeerCredentials({
    required this.room,
    required this.peerId,
    required this.role,
    required this.peerToken,
  });

  /// Restores peer credentials from the server response shape.
  factory CollaborationPeerCredentials.fromJson(JsonMap json) {
    final JsonMap peer = jsonMap(json['peer']);
    return CollaborationPeerCredentials(
      room: CollaborationRoomSnapshot.fromJson(jsonMap(json['room'])),
      peerId: jsonString(peer['peerId']),
      role: CollaborationPeerRole.fromJson(peer['role']),
      peerToken: jsonString(peer['peerToken']),
    );
  }

  /// Room snapshot returned with the credentials.
  final CollaborationRoomSnapshot room;

  /// Registered peer identifier.
  final String peerId;

  /// Registered peer role.
  final CollaborationPeerRole role;

  /// Opaque peer token used only for WebSocket authentication.
  final String peerToken;

  /// Room identifier convenience accessor.
  String get roomId {
    return room.roomId;
  }

  /// Returns the credential subprotocol sent during WebSocket handshake.
  String get tokenSubprotocol {
    return '$peerTokenSubprotocolPrefix$peerToken';
  }
}

/// SDP payload carried by signaling offer and answer envelopes.
class CollaborationSdpPayload {
  /// Creates an SDP signaling payload.
  const CollaborationSdpPayload({required this.sdp, required this.sdpType});

  /// Restores an SDP payload from JSON.
  factory CollaborationSdpPayload.fromJson(JsonMap json) {
    return CollaborationSdpPayload(
      sdp: jsonString(json['sdp']),
      sdpType: jsonString(json['sdpType']),
    );
  }

  /// Session description text.
  final String sdp;

  /// Session description type, usually `offer` or `answer`.
  final String sdpType;

  /// Converts the payload into JSON.
  JsonMap toJson() {
    return <String, Object?>{'sdp': sdp, 'sdpType': sdpType};
  }
}

/// ICE candidate payload carried by signaling envelopes.
class CollaborationIceCandidatePayload {
  /// Creates an ICE candidate signaling payload.
  const CollaborationIceCandidatePayload({
    required this.candidate,
    required this.sdpMid,
    required this.sdpMLineIndex,
  });

  /// Restores an ICE candidate payload from JSON.
  factory CollaborationIceCandidatePayload.fromJson(JsonMap json) {
    return CollaborationIceCandidatePayload(
      candidate: jsonString(json['candidate']),
      sdpMid: json['sdpMid'] as String?,
      sdpMLineIndex: json['sdpMLineIndex'] == null
          ? null
          : jsonInt(json['sdpMLineIndex']),
    );
  }

  /// Candidate text.
  final String candidate;

  /// Optional media stream identification.
  final String? sdpMid;

  /// Optional m-line index.
  final int? sdpMLineIndex;

  /// Converts the candidate into JSON.
  JsonMap toJson() {
    return <String, Object?>{
      'candidate': candidate,
      'sdpMid': sdpMid,
      'sdpMLineIndex': sdpMLineIndex,
    };
  }
}

/// Readiness snapshot for WebRTC collaboration DataChannel lanes.
class CollaborationLaneReadiness {
  /// Creates a lane readiness snapshot.
  const CollaborationLaneReadiness({
    required this.previewReady,
    required this.commandReady,
    required this.chatReady,
  });

  /// Whether the realtime preview lane is open.
  final bool previewReady;

  /// Whether the durable command lane is open.
  final bool commandReady;

  /// Whether the in-app chat lane is open.
  final bool chatReady;

  /// Whether collaborative drawing can proceed.
  bool get drawingReady {
    return previewReady && commandReady;
  }

  /// Whether every configured peer lane is open.
  bool get fullyReady {
    return drawingReady && chatReady;
  }
}

/// Base class for decoded signaling messages.
sealed class CollaborationSignalingMessage {
  /// Creates a signaling message.
  const CollaborationSignalingMessage({
    required this.protocolVersion,
    required this.type,
    required this.messageId,
  });

  /// Protocol version carried by the envelope.
  final int protocolVersion;

  /// Wire message type.
  final String type;

  /// Stable message identifier.
  final String messageId;
}

/// Client-sent signaling envelope accepted by the FastAPI server.
class ClientSignalingEnvelope extends CollaborationSignalingMessage {
  /// Creates a client-sent signaling envelope.
  const ClientSignalingEnvelope({
    required super.type,
    required super.messageId,
    required this.toPeerId,
    required this.payload,
    super.protocolVersion = collaborationProtocolVersion,
  });

  /// Target peer identifier.
  final String toPeerId;

  /// Message-specific payload.
  final JsonMap payload;

  /// Converts the envelope into the server-accepted JSON shape.
  JsonMap toJson() {
    return <String, Object?>{
      'protocolVersion': protocolVersion,
      'type': type,
      'messageId': messageId,
      'toPeerId': toPeerId,
      'payload': payload,
    };
  }
}

/// Server-stamped signaling envelope relayed from the addressed peer.
class ServerSignalingRelay extends CollaborationSignalingMessage {
  /// Creates a server-stamped signaling relay.
  const ServerSignalingRelay({
    required super.type,
    required super.messageId,
    required this.roomId,
    required this.fromPeerId,
    required this.toPeerId,
    required this.sentAt,
    required this.payload,
    super.protocolVersion = collaborationProtocolVersion,
  });

  /// Room identifier stamped by the server.
  final String roomId;

  /// Authoritative sender peer identifier stamped by the server.
  final String fromPeerId;

  /// Target peer identifier.
  final String toPeerId;

  /// Server send timestamp.
  final DateTime sentAt;

  /// Message-specific payload.
  final JsonMap payload;
}

/// Peer presence envelope emitted by the signaling server.
class CollaborationPeerPresence extends CollaborationSignalingMessage {
  /// Creates a peer presence envelope.
  const CollaborationPeerPresence({
    required super.type,
    required super.messageId,
    required this.roomId,
    required this.peer,
    required this.sentAt,
    super.protocolVersion = collaborationProtocolVersion,
  });

  /// Room identifier stamped by the server.
  final String roomId;

  /// Peer that joined or left.
  final CollaborationPeerSnapshot peer;

  /// Server send timestamp.
  final DateTime sentAt;
}

/// Structured error envelope emitted by the signaling server.
class CollaborationErrorEnvelope extends CollaborationSignalingMessage {
  /// Creates a signaling error envelope.
  const CollaborationErrorEnvelope({
    required super.messageId,
    required this.code,
    required this.message,
    required this.sentAt,
    this.roomId,
    super.protocolVersion = collaborationProtocolVersion,
  }) : super(type: 'error');

  /// Optional room identifier stamped by the server.
  final String? roomId;

  /// Stable error code.
  final CollaborationErrorCode code;

  /// Redacted diagnostic message.
  final String message;

  /// Server send timestamp.
  final DateTime sentAt;
}

/// Realtime pen preview sample sent over the unreliable peer lane.
class CollaborationPreviewSample {
  /// Creates a preview sample.
  const CollaborationPreviewSample({
    required this.messageId,
    required this.interactionId,
    required this.seq,
    required this.documentId,
    required this.pageId,
    required this.x,
    required this.y,
    required this.sentAt,
    this.pressure,
    this.tilt,
    this.orientation,
    this.protocolVersion = collaborationProtocolVersion,
  });

  /// Creates a preview sample from an editor realtime pen event.
  factory CollaborationPreviewSample.fromRealtimeEvent({
    required String messageId,
    required String interactionId,
    required String documentId,
    required String pageId,
    required InkEditorPenRealtimeEvent event,
    required DateTime sentAt,
  }) {
    return CollaborationPreviewSample(
      messageId: messageId,
      interactionId: interactionId,
      seq: event.sampleIndex,
      documentId: documentId,
      pageId: pageId,
      x: event.x,
      y: event.y,
      pressure: event.pressure,
      tilt: event.tilt,
      orientation: event.orientation,
      sentAt: sentAt,
    );
  }

  /// Restores a preview sample from JSON.
  factory CollaborationPreviewSample.fromJson(JsonMap json) {
    return CollaborationPreviewSample(
      protocolVersion: jsonInt(json['protocolVersion']),
      messageId: jsonString(json['messageId']),
      interactionId: jsonString(json['interactionId']),
      seq: jsonInt(json['seq']),
      documentId: jsonString(json['documentId']),
      pageId: jsonString(json['pageId']),
      x: jsonDouble(json['x']),
      y: jsonDouble(json['y']),
      pressure: json['pressure'] == null ? null : jsonDouble(json['pressure']),
      tilt: json['tilt'] == null ? null : jsonDouble(json['tilt']),
      orientation: json['orientation'] == null
          ? null
          : jsonDouble(json['orientation']),
      sentAt: DateTime.parse(jsonString(json['sentAt'])),
    );
  }

  /// Protocol version carried by the envelope.
  final int protocolVersion;

  /// Stable message identifier.
  final String messageId;

  /// Stable identifier shared by preview samples and the final command.
  final String interactionId;

  /// Monotonic sequence number for the interaction.
  final int seq;

  /// Target document identifier.
  final String documentId;

  /// Target page identifier.
  final String pageId;

  /// Logical x coordinate.
  final double x;

  /// Logical y coordinate.
  final double y;

  /// Optional pressure sample.
  final double? pressure;

  /// Optional tilt sample.
  final double? tilt;

  /// Optional orientation sample.
  final double? orientation;

  /// Sender timestamp.
  final DateTime sentAt;

  /// Converts the sample into a peer DataChannel envelope.
  JsonMap toJson() {
    return <String, Object?>{
      'protocolVersion': protocolVersion,
      'type': 'preview.pen.sample',
      'messageId': messageId,
      'interactionId': interactionId,
      'seq': seq,
      'documentId': documentId,
      'pageId': pageId,
      'x': x,
      'y': y,
      'pressure': pressure,
      'tilt': tilt,
      'orientation': orientation,
      'sentAt': sentAt.toIso8601String(),
    };
  }
}

/// Durable editor command sent over the reliable peer lane.
class CollaborationDocumentSnapshotEnvelope {
  /// Creates a document snapshot envelope.
  const CollaborationDocumentSnapshotEnvelope({
    required this.messageId,
    required this.snapshotId,
    required this.documentId,
    required this.activePageId,
    required this.revision,
    required this.payload,
    required this.sentAt,
    this.documentPayloadVersion = collaborationDocumentPayloadVersion,
    this.protocolVersion = collaborationProtocolVersion,
  });

  /// Creates a snapshot envelope from an editor document.
  factory CollaborationDocumentSnapshotEnvelope.fromDocument({
    required String messageId,
    required String snapshotId,
    required InkNoteDocument document,
    required String activePageId,
    required int revision,
    required DateTime sentAt,
  }) {
    return CollaborationDocumentSnapshotEnvelope(
      messageId: messageId,
      snapshotId: snapshotId,
      documentId: document.id,
      activePageId: activePageId,
      revision: revision,
      payload: <String, Object?>{'document': document.toJson()},
      sentAt: sentAt,
    );
  }

  /// Restores a document snapshot envelope from JSON.
  factory CollaborationDocumentSnapshotEnvelope.fromJson(JsonMap json) {
    final Object? documentPayloadVersionValue = json['documentPayloadVersion'];
    if (documentPayloadVersionValue is! int) {
      throw const CollaborationException(
        code: CollaborationErrorCode.unsupportedDocumentPayloadVersion,
        message: 'Missing collaboration document payload version.',
      );
    }
    final int documentPayloadVersion = documentPayloadVersionValue;
    if (documentPayloadVersion != collaborationDocumentPayloadVersion) {
      throw const CollaborationException(
        code: CollaborationErrorCode.unsupportedDocumentPayloadVersion,
        message: 'Unsupported collaboration document payload version.',
      );
    }
    return CollaborationDocumentSnapshotEnvelope(
      protocolVersion: jsonInt(json['protocolVersion']),
      messageId: jsonString(json['messageId']),
      snapshotId: jsonString(json['snapshotId']),
      documentId: jsonString(json['documentId']),
      activePageId: jsonString(json['activePageId']),
      revision: jsonInt(json['revision']),
      documentPayloadVersion: documentPayloadVersion,
      payload: jsonMap(json['payload']),
      sentAt: DateTime.parse(jsonString(json['sentAt'])),
    );
  }

  /// Protocol version carried by the envelope.
  final int protocolVersion;

  /// Stable message identifier.
  final String messageId;

  /// Stable snapshot identifier.
  final String snapshotId;

  /// Document identifier carried by the snapshot.
  final String documentId;

  /// Active page identifier at snapshot time.
  final String activePageId;

  /// Document revision carried by the snapshot.
  final int revision;

  /// Editor document payload schema version.
  final int documentPayloadVersion;

  /// Snapshot payload containing the serialized editor document.
  final JsonMap payload;

  /// Sender timestamp.
  final DateTime sentAt;

  /// Restores the serialized editor document from the payload.
  InkNoteDocument toDocument() {
    final InkNoteDocument document = InkNoteDocument.fromJson(
      jsonMap(payload['document']),
    );
    if (document.id != documentId) {
      throw const CollaborationException(
        code: CollaborationErrorCode.wrongDocument,
        message: 'Snapshot document identifier does not match payload.',
      );
    }
    return document;
  }

  /// Converts the snapshot into a peer DataChannel envelope.
  JsonMap toJson() {
    return <String, Object?>{
      'protocolVersion': protocolVersion,
      'type': 'document.snapshot',
      'messageId': messageId,
      'snapshotId': snapshotId,
      'documentId': documentId,
      'activePageId': activePageId,
      'revision': revision,
      'documentPayloadVersion': documentPayloadVersion,
      'payload': payload,
      'sentAt': sentAt.toIso8601String(),
    };
  }
}

/// Durable editor command sent over the reliable peer lane.
class CollaborationCommandEnvelope {
  /// Creates a durable collaboration command envelope.
  const CollaborationCommandEnvelope({
    required this.messageId,
    required this.commandId,
    required this.originPeerId,
    required this.interactionId,
    required this.finalizesInteractionId,
    required this.documentId,
    required this.pageId,
    required this.baseRevision,
    required this.payload,
    this.protocolVersion = collaborationProtocolVersion,
  });

  /// Creates a command envelope from a public editor event.
  factory CollaborationCommandEnvelope.fromPublicEvent({
    required String messageId,
    required String commandId,
    required String originPeerId,
    required String interactionId,
    required String? finalizesInteractionId,
    required InkEditorPublicEvent event,
  }) {
    return CollaborationCommandEnvelope(
      messageId: messageId,
      commandId: commandId,
      originPeerId: originPeerId,
      interactionId: interactionId,
      finalizesInteractionId: finalizesInteractionId,
      documentId: event.entityIds['documentId'] ?? '',
      pageId: event.entityIds['pageId'] ?? '',
      baseRevision: event.documentRevision ?? 0,
      payload: event.toJson(),
    );
  }

  /// Restores a command envelope from JSON.
  factory CollaborationCommandEnvelope.fromJson(JsonMap json) {
    return CollaborationCommandEnvelope(
      protocolVersion: jsonInt(json['protocolVersion']),
      messageId: jsonString(json['messageId']),
      commandId: jsonString(json['commandId']),
      originPeerId: jsonString(json['originPeerId']),
      interactionId: jsonString(json['interactionId']),
      finalizesInteractionId: json['finalizesInteractionId'] as String?,
      documentId: jsonString(json['documentId']),
      pageId: jsonString(json['pageId']),
      baseRevision: jsonInt(json['baseRevision']),
      payload: jsonMap(json['payload']),
    );
  }

  /// Protocol version carried by the envelope.
  final int protocolVersion;

  /// Stable message identifier.
  final String messageId;

  /// Stable command identifier used for duplicate detection.
  final String commandId;

  /// Peer identifier of the user that originally authored this command.
  final String originPeerId;

  /// Stable interaction identifier associated with this command.
  final String interactionId;

  /// Preview interaction finalized by this command.
  final String? finalizesInteractionId;

  /// Target document identifier.
  final String documentId;

  /// Target page identifier.
  final String pageId;

  /// Document revision expected by this command.
  final int baseRevision;

  /// Editor-owned command payload.
  final JsonMap payload;

  /// Converts the command into a peer DataChannel envelope.
  JsonMap toJson() {
    return <String, Object?>{
      'protocolVersion': protocolVersion,
      'type': 'command.stroke.commit',
      'messageId': messageId,
      'commandId': commandId,
      'originPeerId': originPeerId,
      'interactionId': interactionId,
      'finalizesInteractionId': finalizesInteractionId,
      'documentId': documentId,
      'pageId': pageId,
      'baseRevision': baseRevision,
      'payload': payload,
    };
  }
}

/// Host-authored resynchronization envelope sent over the command lane.
class CollaborationDocumentResyncEnvelope {
  /// Creates a document resynchronization envelope.
  const CollaborationDocumentResyncEnvelope({
    required this.messageId,
    required this.rejectedCommandIds,
    required this.snapshot,
    required this.reason,
    required this.sentAt,
    this.protocolVersion = collaborationProtocolVersion,
  });

  /// Restores a document resynchronization envelope from JSON.
  factory CollaborationDocumentResyncEnvelope.fromJson(JsonMap json) {
    final List<String> rejectedCommandIds = jsonList(json['rejectedCommandIds'])
        .map((Object? value) {
          return jsonString(value);
        })
        .toList(growable: false);
    if (rejectedCommandIds.isEmpty ||
        rejectedCommandIds.any((String commandId) => commandId.isEmpty)) {
      throw const CollaborationException(
        code: CollaborationErrorCode.invalidPayload,
        message: 'Document resync must reject at least one command.',
      );
    }
    final String reason = jsonString(json['reason']);
    if (reason.trim().isEmpty) {
      throw const CollaborationException(
        code: CollaborationErrorCode.invalidPayload,
        message: 'Document resync reason must not be empty.',
      );
    }
    return CollaborationDocumentResyncEnvelope(
      protocolVersion: jsonInt(json['protocolVersion']),
      messageId: jsonString(json['messageId']),
      rejectedCommandIds: rejectedCommandIds,
      snapshot: CollaborationDocumentSnapshotEnvelope.fromJson(
        jsonMap(json['snapshot']),
      ),
      reason: reason,
      sentAt: DateTime.parse(jsonString(json['sentAt'])),
    );
  }

  /// Protocol version carried by the envelope.
  final int protocolVersion;

  /// Stable message identifier.
  final String messageId;

  /// Local command identifiers rejected by the host.
  final List<String> rejectedCommandIds;

  /// Authoritative replacement snapshot.
  final CollaborationDocumentSnapshotEnvelope snapshot;

  /// Redacted diagnostic reason for the rejection.
  final String reason;

  /// Sender timestamp.
  final DateTime sentAt;

  /// Converts the resynchronization message into a peer envelope.
  JsonMap toJson() {
    return <String, Object?>{
      'protocolVersion': protocolVersion,
      'type': 'document.resync',
      'messageId': messageId,
      'rejectedCommandIds': rejectedCommandIds,
      'snapshot': snapshot.toJson(),
      'reason': reason,
      'sentAt': sentAt.toIso8601String(),
    };
  }
}

/// Text chat message sent over the reliable peer chat lane.
class CollaborationChatMessageEnvelope {
  /// Creates a chat message envelope.
  const CollaborationChatMessageEnvelope({
    required this.messageId,
    required this.roomId,
    required this.senderPeerId,
    required this.body,
    required this.sentAt,
    this.protocolVersion = collaborationProtocolVersion,
  });

  /// Restores a chat message envelope from JSON.
  factory CollaborationChatMessageEnvelope.fromJson(JsonMap json) {
    return CollaborationChatMessageEnvelope(
      protocolVersion: jsonInt(json['protocolVersion']),
      messageId: jsonString(json['messageId']),
      roomId: jsonString(json['roomId']),
      senderPeerId: jsonString(json['senderPeerId']),
      body: jsonString(json['body']),
      sentAt: DateTime.parse(jsonString(json['sentAt'])),
    );
  }

  /// Protocol version carried by the envelope.
  final int protocolVersion;

  /// Stable message identifier.
  final String messageId;

  /// Active collaboration room identifier.
  final String roomId;

  /// Peer identifier claimed by the message sender.
  final String senderPeerId;

  /// Plain text chat body.
  final String body;

  /// Sender timestamp.
  final DateTime sentAt;

  /// Converts the chat message into a peer DataChannel envelope.
  JsonMap toJson() {
    return <String, Object?>{
      'protocolVersion': protocolVersion,
      'type': 'chat.message',
      'messageId': messageId,
      'roomId': roomId,
      'senderPeerId': senderPeerId,
      'body': body,
      'sentAt': sentAt.toIso8601String(),
    };
  }
}

/// Typing state sent over the reliable peer chat lane.
class CollaborationChatTypingEnvelope {
  /// Creates a chat typing envelope.
  const CollaborationChatTypingEnvelope({
    required this.messageId,
    required this.roomId,
    required this.senderPeerId,
    required this.isTyping,
    required this.sentAt,
    this.protocolVersion = collaborationProtocolVersion,
  });

  /// Restores a chat typing envelope from JSON.
  factory CollaborationChatTypingEnvelope.fromJson(JsonMap json) {
    return CollaborationChatTypingEnvelope(
      protocolVersion: jsonInt(json['protocolVersion']),
      messageId: jsonString(json['messageId']),
      roomId: jsonString(json['roomId']),
      senderPeerId: jsonString(json['senderPeerId']),
      isTyping: json['isTyping']! as bool,
      sentAt: DateTime.parse(jsonString(json['sentAt'])),
    );
  }

  /// Protocol version carried by the envelope.
  final int protocolVersion;

  /// Stable message identifier.
  final String messageId;

  /// Active collaboration room identifier.
  final String roomId;

  /// Peer identifier claimed by the typing sender.
  final String senderPeerId;

  /// Whether the sender is currently typing.
  final bool isTyping;

  /// Sender timestamp.
  final DateTime sentAt;

  /// Converts the typing state into a peer DataChannel envelope.
  JsonMap toJson() {
    return <String, Object?>{
      'protocolVersion': protocolVersion,
      'type': 'chat.typing',
      'messageId': messageId,
      'roomId': roomId,
      'senderPeerId': senderPeerId,
      'isTyping': isTyping,
      'sentAt': sentAt.toIso8601String(),
    };
  }
}
