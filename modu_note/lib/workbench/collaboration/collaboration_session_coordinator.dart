import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:modu_note/editor_core/domain/commands/ink_editor_command_result.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_public_event.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_realtime_event.dart';
import 'package:modu_note/editor_core/domain/entities/ink_note_document.dart';
import 'package:modu_note/editor_core/domain/entities/ink_page.dart';
import 'package:modu_note/editor_core/session/ink_editor_controller.dart';
import 'package:modu_note/workbench/collaboration/collaboration_chat_store.dart';
import 'package:modu_note/workbench/collaboration/collaboration_message_codec.dart';
import 'package:modu_note/workbench/collaboration/collaboration_models.dart';
import 'package:modu_note/workbench/collaboration/peer_transport.dart';
import 'package:modu_note/workbench/collaboration/remote_preview_store.dart';
import 'package:modu_note/workbench/collaboration/remote_collaboration_session_controller.dart';
import 'package:modu_note/workbench/collaboration/signaling_client.dart';

/// High-level lifecycle status for a collaboration session.
enum CollaborationSessionStatus {
  /// No collaboration session has started.
  idle,

  /// The host is creating a room.
  creatingRoom,

  /// The host is waiting for a client peer to join.
  waitingForClient,

  /// The client is registering for a room.
  joiningRoom,

  /// SDP and ICE signaling is in progress.
  signaling,

  /// WebRTC transport is waiting for DataChannel readiness.
  connectingPeer,

  /// Both peer DataChannel lanes are ready.
  connected,

  /// The session failed with a structured error.
  error,

  /// The session has been closed.
  closed,
}

/// Immutable UI-facing snapshot of collaboration session state.
class CollaborationSessionState {
  /// Creates a collaboration session state.
  const CollaborationSessionState({
    required this.status,
    this.laneReadiness = const CollaborationLaneReadiness(
      previewReady: false,
      commandReady: false,
      chatReady: false,
    ),
    this.credentials,
    this.remotePeerId,
    this.error,
    this.diagnostic,
    this.diagnosticSequence = 0,
  });

  /// Initial idle collaboration state.
  static const CollaborationSessionState idle = CollaborationSessionState(
    status: CollaborationSessionStatus.idle,
  );

  /// Current lifecycle status.
  final CollaborationSessionStatus status;

  /// Current peer DataChannel readiness.
  final CollaborationLaneReadiness laneReadiness;

  /// Active room credentials for the local peer.
  final CollaborationPeerCredentials? credentials;

  /// Current remote peer identifier when known.
  final String? remotePeerId;

  /// Last structured error, if any.
  final CollaborationException? error;

  /// Last non-fatal diagnostic, if any.
  final CollaborationException? diagnostic;

  /// Monotonic sequence for non-fatal diagnostics.
  final int diagnosticSequence;

  /// Active local role, if credentials exist.
  CollaborationPeerRole? get role {
    return credentials?.role;
  }

  /// Active room identifier, if credentials exist.
  String? get roomId {
    return credentials?.roomId;
  }

  /// Whether the chat lane can accept local messages.
  bool get chatReady {
    return laneReadiness.chatReady;
  }

  /// Returns a copy with selected fields replaced.
  CollaborationSessionState copyWith({
    CollaborationSessionStatus? status,
    CollaborationLaneReadiness? laneReadiness,
    CollaborationPeerCredentials? credentials,
    String? remotePeerId,
    CollaborationException? error,
    CollaborationException? diagnostic,
    int? diagnosticSequence,
    bool clearRemotePeerId = false,
    bool clearError = false,
    bool clearDiagnostic = false,
  }) {
    return CollaborationSessionState(
      status: status ?? this.status,
      laneReadiness: laneReadiness ?? this.laneReadiness,
      credentials: credentials ?? this.credentials,
      remotePeerId: clearRemotePeerId
          ? null
          : remotePeerId ?? this.remotePeerId,
      error: clearError ? null : error ?? this.error,
      diagnostic: clearDiagnostic ? null : diagnostic ?? this.diagnostic,
      diagnosticSequence: diagnosticSequence ?? this.diagnosticSequence,
    );
  }
}

/// Host acknowledgement state for a locally emitted collaborative command.
enum _LocalCommandStatus { pending, accepted, rejected }

/// Tracks a local command until the host accepts it or replaces it by resync.
class _PendingLocalCommand {
  /// Creates pending local command metadata.
  const _PendingLocalCommand({
    required this.commandId,
    required this.interactionId,
    required this.originPeerId,
    required this.documentId,
    required this.pageId,
    required this.baseRevision,
    required this.payloadHash,
    required this.status,
    this.finalizesInteractionId,
    this.rejectionReason,
  });

  /// Durable command identifier sent over the command lane.
  final String commandId;

  /// Realtime interaction identifier associated with this command.
  final String interactionId;

  /// Local collaboration peer that authored the command.
  final String originPeerId;

  /// Document identifier the command targeted.
  final String documentId;

  /// Page identifier the command targeted.
  final String pageId;

  /// Document revision carried by the pending durable command.
  final int baseRevision;

  /// Canonical payload representation emitted for the pending command.
  final String payloadHash;

  /// Preview interaction finalized by this durable command, if any.
  final String? finalizesInteractionId;

  /// Latest host acknowledgement status.
  final _LocalCommandStatus status;

  /// Host rejection reason recorded after a document resync.
  final String? rejectionReason;

  /// Returns a copy with selected acknowledgement fields replaced.
  _PendingLocalCommand copyWith({
    _LocalCommandStatus? status,
    String? rejectionReason,
  }) {
    return _PendingLocalCommand(
      commandId: commandId,
      interactionId: interactionId,
      originPeerId: originPeerId,
      documentId: documentId,
      pageId: pageId,
      baseRevision: baseRevision,
      payloadHash: payloadHash,
      finalizesInteractionId: finalizesInteractionId,
      status: status ?? this.status,
      rejectionReason: rejectionReason ?? this.rejectionReason,
    );
  }

  /// Whether a host echo describes the same pending local command.
  bool matchesCommand(CollaborationCommandEnvelope command) {
    return commandId == command.commandId &&
        interactionId == command.interactionId &&
        originPeerId == command.originPeerId &&
        documentId == command.documentId &&
        pageId == command.pageId &&
        baseRevision == command.baseRevision &&
        finalizesInteractionId == command.finalizesInteractionId &&
        payloadHash == jsonEncode(command.payload);
  }
}

/// Stable identity for an accepted durable command.
class _AcceptedCommandFingerprint {
  /// Creates accepted command identity metadata.
  const _AcceptedCommandFingerprint({
    required this.commandId,
    required this.originPeerId,
    required this.documentId,
    required this.pageId,
    required this.baseRevision,
    required this.payloadHash,
  });

  /// Creates a fingerprint from a durable collaboration command.
  factory _AcceptedCommandFingerprint.fromCommand(
    CollaborationCommandEnvelope command,
  ) {
    return _AcceptedCommandFingerprint(
      commandId: command.commandId,
      originPeerId: command.originPeerId,
      documentId: command.documentId,
      pageId: command.pageId,
      baseRevision: command.baseRevision,
      payloadHash: jsonEncode(command.payload),
    );
  }

  /// Stable command identifier.
  final String commandId;

  /// Peer that authored the accepted command.
  final String originPeerId;

  /// Document targeted by the command.
  final String documentId;

  /// Page targeted by the command.
  final String pageId;

  /// Host-accepted document revision carried by the command.
  final int baseRevision;

  /// Canonical payload representation used to detect conflicting duplicates.
  final String payloadHash;

  /// Whether this fingerprint describes the same accepted command.
  bool matches(_AcceptedCommandFingerprint other) {
    return commandId == other.commandId &&
        originPeerId == other.originPeerId &&
        documentId == other.documentId &&
        pageId == other.pageId &&
        baseRevision == other.baseRevision &&
        payloadHash == other.payloadHash;
  }
}

/// Coordinates signaling, peer transport, and editor event forwarding.
class CollaborationSessionCoordinator extends ChangeNotifier {
  /// Creates a collaboration session coordinator.
  CollaborationSessionCoordinator({
    required this.signalingClient,
    required this.transportFactory,
    this.codec = const CollaborationMessageCodec(),
    RemotePreviewStore? remotePreviewStore,
    this.remoteSessionController,
    CollaborationChatStore? chatStore,
    CollaborationMessageIdGenerator? messageIdGenerator,
    DateTime Function()? clock,
  }) : remotePreviewStore = remotePreviewStore ?? RemotePreviewStore(),
       chatStore = chatStore ?? CollaborationChatStore(),
       _ownsChatStore = chatStore == null,
       _messageIdGenerator =
           messageIdGenerator ??
           CollaborationMessageIdGenerator(prefix: 'collaboration'),
       _clock = clock ?? DateTime.now {
    this.chatStore.addListener(_emitCurrentState);
    remoteSessionController?.addListener(_emitCurrentState);
  }

  /// Signaling server client.
  final SignalingClient signalingClient;

  /// Peer transport factory used after signaling credentials exist.
  final PeerTransportFactory transportFactory;

  /// Collaboration message codec.
  final CollaborationMessageCodec codec;

  /// Store for speculative remote preview samples.
  final RemotePreviewStore remotePreviewStore;

  /// Optional client-side remote document session controller.
  final RemoteCollaborationSessionController? remoteSessionController;

  /// Store for active session chat messages and affordance state.
  final CollaborationChatStore chatStore;

  final CollaborationMessageIdGenerator _messageIdGenerator;
  final DateTime Function() _clock;
  final bool _ownsChatStore;
  final Map<int, String> _interactionIdsByPointer = <int, String>{};
  final Map<String, _AcceptedCommandFingerprint> _acceptedCommands =
      <String, _AcceptedCommandFingerprint>{};
  final Map<String, _PendingLocalCommand> _localCommands =
      <String, _PendingLocalCommand>{};
  final Set<String> _suppressedReplayEventIds = <String>{};
  InkEditorController? _attachedEditor;
  bool _snapshotSentForConnection = false;
  bool _applyingRemoteCommand = false;
  int? _acceptedDocumentRevision;

  CollaborationSessionState _state = CollaborationSessionState.idle;
  SignalingConnection? _signalingConnection;
  PeerTransport? _transport;
  StreamSubscription<CollaborationSignalingMessage>? _signalingSubscription;
  StreamSubscription<CollaborationIceCandidatePayload>? _iceSubscription;
  StreamSubscription<String>? _realtimeSubscription;
  StreamSubscription<String>? _commandSubscription;
  StreamSubscription<CollaborationLaneReadiness>? _readySubscription;
  StreamSubscription<String>? _chatSubscription;
  StreamSubscription<InkEditorRealtimeEvent>? _rawTraceSubscription;
  StreamSubscription<InkEditorPublicEvent>? _publicEventSubscription;
  String? _pendingFinalizedInteractionId;
  int _operationGeneration = 0;
  bool _disposed = false;

  /// Current UI-facing session state.
  CollaborationSessionState get state {
    return _state;
  }

  /// Starts a host session for the currently opened local note.
  Future<void> startHostSession({String? title}) async {
    final int operationGeneration = _beginOperation();
    await _resetActiveConnection();
    if (_isStaleOperation(operationGeneration)) {
      return;
    }
    _emit(
      const CollaborationSessionState(
        status: CollaborationSessionStatus.creatingRoom,
      ),
    );
    try {
      final CollaborationPeerCredentials credentials = await signalingClient
          .createRoom(title: title);
      if (_isStaleOperation(operationGeneration)) {
        return;
      }
      final bool connected = await _startConnection(
        credentials,
        operationGeneration: operationGeneration,
      );
      if (!connected || _isStaleOperation(operationGeneration)) {
        return;
      }
      _emit(
        CollaborationSessionState(
          status: CollaborationSessionStatus.waitingForClient,
          credentials: credentials,
        ),
      );
    } on CollaborationException catch (error) {
      if (!_isStaleOperation(operationGeneration)) {
        _fail(error);
      }
    } catch (_) {
      if (!_isStaleOperation(operationGeneration)) {
        _fail(
          const CollaborationException(
            code: CollaborationErrorCode.networkFailure,
            message: 'Failed to start host collaboration session.',
          ),
        );
      }
    }
  }

  /// Starts a client session by joining an existing room.
  Future<void> joinClientSession({required String roomId}) async {
    final int operationGeneration = _beginOperation();
    await _resetActiveConnection();
    if (_isStaleOperation(operationGeneration)) {
      return;
    }
    _emit(
      const CollaborationSessionState(
        status: CollaborationSessionStatus.joiningRoom,
      ),
    );
    try {
      final CollaborationPeerCredentials credentials = await signalingClient
          .joinRoom(roomId: roomId);
      if (_isStaleOperation(operationGeneration)) {
        return;
      }
      final bool connected = await _startConnection(
        credentials,
        operationGeneration: operationGeneration,
      );
      if (!connected || _isStaleOperation(operationGeneration)) {
        return;
      }
      _emit(
        CollaborationSessionState(
          status: CollaborationSessionStatus.signaling,
          credentials: credentials,
          remotePeerId: credentials.room.hostPeerId,
        ),
      );
    } on CollaborationException catch (error) {
      if (!_isStaleOperation(operationGeneration)) {
        _fail(error);
      }
    } catch (_) {
      if (!_isStaleOperation(operationGeneration)) {
        _fail(
          const CollaborationException(
            code: CollaborationErrorCode.networkFailure,
            message: 'Failed to join collaboration session.',
          ),
        );
      }
    }
  }

  /// Subscribes to editor raw traces and durable public events.
  void attachEditor(InkEditorController controller) {
    _detachEditorSubscriptions();
    _attachedEditor = controller;
    _rawTraceSubscription = controller.rawTraces.listen((
      InkEditorRealtimeEvent event,
    ) {
      if (event is InkEditorPenRealtimeEvent) {
        handleRealtimePenEvent(
          event: event,
          documentId: controller.document.id,
          pageId: controller.currentPage.id,
        );
      }
    });
    _publicEventSubscription = controller.publicEvents.listen(
      handlePublicEvent,
    );
    _configureAttachedEditorCollaborationScope();
    unawaited(_sendHostSnapshotIfReady());
  }

  /// Unsubscribes from the currently attached editor, if any.
  void detachEditor() {
    _detachEditorSubscriptions();
  }

  /// Sends a local realtime pen event over the unreliable lane when connected.
  void handleRealtimePenEvent({
    required InkEditorPenRealtimeEvent event,
    required String documentId,
    required String pageId,
  }) {
    final String interactionId = switch (event.phase) {
      InkEditorRealtimeEventPhase.started => _startInteraction(event.pointerId),
      InkEditorRealtimeEventPhase.sampled =>
        _interactionIdsByPointer[event.pointerId] ??
            _startInteraction(event.pointerId),
      InkEditorRealtimeEventPhase.ended =>
        _interactionIdsByPointer[event.pointerId] ??
            _startInteraction(event.pointerId),
      InkEditorRealtimeEventPhase.cancelled =>
        _interactionIdsByPointer[event.pointerId] ??
            _startInteraction(event.pointerId),
    };
    if (event.phase == InkEditorRealtimeEventPhase.ended) {
      _pendingFinalizedInteractionId = interactionId;
      _interactionIdsByPointer.remove(event.pointerId);
    }
    if (event.phase == InkEditorRealtimeEventPhase.cancelled) {
      _interactionIdsByPointer.remove(event.pointerId);
      return;
    }
    final CollaborationPreviewSample sample =
        CollaborationPreviewSample.fromRealtimeEvent(
          messageId: _messageIdGenerator.nextId('preview'),
          interactionId: interactionId,
          documentId: documentId,
          pageId: pageId,
          event: event,
          sentAt: _clock(),
        );
    _transport?.sendRealtime(codec.encodePreviewSample(sample));
  }

  /// Sends a durable editor event over the reliable lane when connected.
  void handlePublicEvent(InkEditorPublicEvent event) {
    if (_applyingRemoteCommand) {
      return;
    }
    if (_suppressedReplayEventIds.remove(event.eventId)) {
      return;
    }
    if (event.documentRevision == null) {
      return;
    }
    final CollaborationPeerCredentials? credentials = _state.credentials;
    final String originPeerId = credentials?.peerId ?? 'local';
    final String interactionId =
        _pendingFinalizedInteractionId ?? event.correlationId ?? event.eventId;
    final String? finalizesInteractionId = _pendingFinalizedInteractionId;
    _pendingFinalizedInteractionId = null;
    final CollaborationCommandEnvelope command =
        CollaborationCommandEnvelope.fromPublicEvent(
          messageId: _messageIdGenerator.nextId('command'),
          commandId: event.eventId,
          originPeerId: originPeerId,
          interactionId: interactionId,
          finalizesInteractionId: finalizesInteractionId,
          event: event,
        );
    final bool acceptedLocally =
        credentials?.role != CollaborationPeerRole.client;
    _attachedEditor?.markCollaborationHistoryEntry(
      event: event,
      originPeerId: originPeerId,
      commandId: command.commandId,
      accepted: acceptedLocally,
    );
    if (credentials?.role == CollaborationPeerRole.client) {
      _localCommands[command.commandId] = _PendingLocalCommand(
        commandId: command.commandId,
        interactionId: command.interactionId,
        originPeerId: originPeerId,
        documentId: command.documentId,
        pageId: command.pageId,
        baseRevision: command.baseRevision,
        payloadHash: jsonEncode(command.payload),
        finalizesInteractionId: command.finalizesInteractionId,
        status: _LocalCommandStatus.pending,
      );
    } else {
      _markCommandAccepted(command);
    }
    _transport?.sendCommand(codec.encodeCommandEnvelope(command));
  }

  /// Sends a local collaboration chat message over the chat lane.
  Future<void> sendChatMessage(String body) async {
    final String trimmedBody = body.trim();
    if (trimmedBody.isEmpty) {
      return;
    }
    final CollaborationPeerCredentials? credentials = _state.credentials;
    final PeerTransport? transport = _transport;
    if (credentials == null || transport == null || !_state.chatReady) {
      final String messageId = _nextPeerScopedId('chat');
      chatStore.addPendingLocal(
        CollaborationChatEntry(
          messageId: messageId,
          roomId: credentials?.roomId ?? '',
          senderPeerId: credentials?.peerId ?? '',
          senderRole: credentials?.role ?? CollaborationPeerRole.host,
          body: trimmedBody,
          sentAt: _clock(),
          isLocal: true,
          deliveryState: CollaborationChatDeliveryState.failed,
        ),
      );
      return;
    }
    final DateTime sentAt = _clock();
    final String messageId = _nextPeerScopedId('chat');
    final CollaborationChatEntry entry = CollaborationChatEntry(
      messageId: messageId,
      roomId: credentials.roomId,
      senderPeerId: credentials.peerId,
      senderRole: credentials.role,
      body: trimmedBody,
      sentAt: sentAt,
      isLocal: true,
      deliveryState: CollaborationChatDeliveryState.pending,
    );
    chatStore.addPendingLocal(entry);
    await _sendChatEntry(entry);
  }

  /// Retries sending a failed local chat message.
  Future<void> retryChatMessage(String messageId) async {
    CollaborationChatEntry? entry;
    for (final CollaborationChatEntry candidate in chatStore.messages) {
      if (candidate.messageId == messageId &&
          candidate.isLocal &&
          candidate.deliveryState == CollaborationChatDeliveryState.failed) {
        entry = candidate;
        break;
      }
    }
    if (entry == null) {
      return;
    }
    chatStore.markRetrying(messageId);
    await _sendChatEntry(entry);
  }

  /// Sends local typing state to the remote peer when the chat lane is ready.
  Future<void> sendChatTyping({required bool isTyping}) async {
    final CollaborationPeerCredentials? credentials = _state.credentials;
    final PeerTransport? transport = _transport;
    if (credentials == null || transport == null || !_state.chatReady) {
      return;
    }
    final CollaborationChatTypingEnvelope typing =
        CollaborationChatTypingEnvelope(
          messageId: _nextPeerScopedId('typing'),
          roomId: credentials.roomId,
          senderPeerId: credentials.peerId,
          isTyping: isTyping,
          sentAt: _clock(),
        );
    try {
      await transport.sendChat(codec.encodeChatTyping(typing));
    } on CollaborationException {
      return;
    } catch (_) {
      return;
    }
  }

  /// Closes the active session and releases resources.
  Future<void> stop() async {
    _invalidateActiveOperations();
    await _resetActiveConnection();
    _emit(
      const CollaborationSessionState(
        status: CollaborationSessionStatus.closed,
      ),
    );
  }

  @override
  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _invalidateActiveOperations();
    _detachEditorSubscriptions();
    chatStore.clear();
    chatStore.removeListener(_emitCurrentState);
    remoteSessionController?.removeListener(_emitCurrentState);
    if (_ownsChatStore) {
      chatStore.dispose();
    }
    unawaited(
      _resetActiveConnection(clearChat: false, clearRemoteDocument: false),
    );
    super.dispose();
  }

  Future<bool> _startConnection(
    CollaborationPeerCredentials credentials, {
    required int operationGeneration,
  }) async {
    final PeerTransport transport = transportFactory.createTransport(
      role: credentials.role,
    );
    if (_isStaleOperation(operationGeneration)) {
      await transport.close();
      return false;
    }
    late final SignalingConnection connection;
    try {
      connection = await signalingClient.connect(credentials);
    } catch (_) {
      await transport.close();
      rethrow;
    }
    if (_isStaleOperation(operationGeneration)) {
      await connection.close();
      await transport.close();
      return false;
    }
    _transport = transport;
    _signalingConnection = connection;
    _signalingSubscription = connection.messages.listen(
      (CollaborationSignalingMessage message) {
        unawaited(
          _handleSignalingMessage(
            message,
            operationGeneration: operationGeneration,
          ),
        );
      },
      onError: (Object error) {
        if (!_isStaleOperation(operationGeneration)) {
          _fail(_exceptionFromObject(error));
        }
      },
    );
    _iceSubscription = transport.localIceCandidates.listen((
      CollaborationIceCandidatePayload candidate,
    ) {
      unawaited(
        _sendLocalIceCandidate(
          candidate,
          operationGeneration: operationGeneration,
        ),
      );
    });
    _realtimeSubscription = transport.realtimeMessages.listen(
      (String message) {
        if (!_isStaleOperation(operationGeneration)) {
          _handlePeerRealtimeMessage(message);
        }
      },
      onError: (_) {
        if (!_isStaleOperation(operationGeneration)) {
          _handlePeerRealtimeDecodeFailure();
        }
      },
    );
    _commandSubscription = transport.commandMessages.listen(
      (String message) {
        if (!_isStaleOperation(operationGeneration)) {
          _handlePeerCommandMessage(message);
        }
      },
      onError: (Object error) {
        if (!_isStaleOperation(operationGeneration)) {
          _failCommandLane(_commandLaneExceptionFromObject(error));
        }
      },
    );
    _chatSubscription = transport.chatMessages.listen((String message) {
      if (!_isStaleOperation(operationGeneration)) {
        _handlePeerChatMessage(message);
      }
    });
    _readySubscription = transport.readyStates.listen((
      CollaborationLaneReadiness readiness,
    ) {
      if (!_isActiveConnection(
        operationGeneration: operationGeneration,
        transport: transport,
        connection: connection,
      )) {
        return;
      }
      if (_state.status == CollaborationSessionStatus.error) {
        return;
      }
      final CollaborationSessionStatus status = readiness.drawingReady
          ? CollaborationSessionStatus.connected
          : _state.status;
      _emit(_state.copyWith(status: status, laneReadiness: readiness));
      if (readiness.commandReady) {
        unawaited(_sendHostSnapshotIfReady());
      }
    });
    return true;
  }

  Future<void> _handleSignalingMessage(
    CollaborationSignalingMessage message, {
    required int operationGeneration,
  }) async {
    if (_isStaleOperation(operationGeneration)) {
      return;
    }
    if (message is CollaborationErrorEnvelope) {
      _fail(
        CollaborationException(code: message.code, message: message.message),
      );
      return;
    }
    if (message is CollaborationPeerPresence) {
      await _handlePeerPresence(
        message,
        operationGeneration: operationGeneration,
      );
      return;
    }
    if (message is ServerSignalingRelay) {
      await _handleSignalingRelay(
        message,
        operationGeneration: operationGeneration,
      );
    }
  }

  Future<void> _handlePeerPresence(
    CollaborationPeerPresence message, {
    required int operationGeneration,
  }) async {
    if (_isStaleOperation(operationGeneration)) {
      return;
    }
    if (message.type == 'peer.left') {
      _emit(_state.copyWith(clearRemotePeerId: true));
      chatStore.setRemoteTyping(false);
      return;
    }
    final CollaborationPeerCredentials? credentials = _state.credentials;
    if (credentials == null || message.peer.peerId == credentials.peerId) {
      return;
    }
    _emit(
      _state.copyWith(
        status: CollaborationSessionStatus.signaling,
        remotePeerId: message.peer.peerId,
      ),
    );
    if (credentials.role == CollaborationPeerRole.host) {
      await _createAndSendOffer(
        remotePeerId: message.peer.peerId,
        operationGeneration: operationGeneration,
      );
    }
  }

  Future<void> _handleSignalingRelay(
    ServerSignalingRelay message, {
    required int operationGeneration,
  }) async {
    if (_isStaleOperation(operationGeneration)) {
      return;
    }
    _emit(
      _state.copyWith(
        status: CollaborationSessionStatus.signaling,
        remotePeerId: message.fromPeerId,
      ),
    );
    final PeerTransport? transport = _transport;
    final SignalingConnection? connection = _signalingConnection;
    if (transport == null || connection == null) {
      return;
    }
    if (!_isActiveConnection(
      operationGeneration: operationGeneration,
      transport: transport,
      connection: connection,
    )) {
      return;
    }
    if (message.type == 'signal.offer') {
      final CollaborationSdpPayload answer = await transport.createAnswer(
        CollaborationSdpPayload.fromJson(message.payload),
      );
      if (!_isActiveConnection(
        operationGeneration: operationGeneration,
        transport: transport,
        connection: connection,
      )) {
        return;
      }
      await connection.send(
        ClientSignalingEnvelope(
          type: 'signal.answer',
          messageId: _messageIdGenerator.nextId('answer'),
          toPeerId: message.fromPeerId,
          payload: answer.toJson(),
        ),
      );
      if (!_isActiveConnection(
        operationGeneration: operationGeneration,
        transport: transport,
        connection: connection,
      )) {
        return;
      }
      _emit(_state.copyWith(status: CollaborationSessionStatus.connectingPeer));
      return;
    }
    if (message.type == 'signal.answer') {
      await transport.acceptAnswer(
        CollaborationSdpPayload.fromJson(message.payload),
      );
      if (!_isActiveConnection(
        operationGeneration: operationGeneration,
        transport: transport,
        connection: connection,
      )) {
        return;
      }
      _emit(_state.copyWith(status: CollaborationSessionStatus.connectingPeer));
      return;
    }
    if (message.type == 'signal.iceCandidate') {
      if (!_isActiveConnection(
        operationGeneration: operationGeneration,
        transport: transport,
        connection: connection,
      )) {
        return;
      }
      await transport.addRemoteIceCandidate(
        CollaborationIceCandidatePayload.fromJson(message.payload),
      );
    }
  }

  Future<void> _createAndSendOffer({
    required String remotePeerId,
    required int operationGeneration,
  }) async {
    final PeerTransport? transport = _transport;
    final SignalingConnection? connection = _signalingConnection;
    if (transport == null || connection == null) {
      return;
    }
    if (!_isActiveConnection(
      operationGeneration: operationGeneration,
      transport: transport,
      connection: connection,
    )) {
      return;
    }
    final CollaborationSdpPayload offer = await transport.createOffer();
    if (!_isActiveConnection(
      operationGeneration: operationGeneration,
      transport: transport,
      connection: connection,
    )) {
      return;
    }
    await connection.send(
      ClientSignalingEnvelope(
        type: 'signal.offer',
        messageId: _messageIdGenerator.nextId('offer'),
        toPeerId: remotePeerId,
        payload: offer.toJson(),
      ),
    );
  }

  Future<void> _sendLocalIceCandidate(
    CollaborationIceCandidatePayload candidate, {
    required int operationGeneration,
  }) async {
    final String? remotePeerId = _state.remotePeerId;
    final SignalingConnection? connection = _signalingConnection;
    final PeerTransport? transport = _transport;
    if (remotePeerId == null || connection == null || transport == null) {
      return;
    }
    if (!_isActiveConnection(
      operationGeneration: operationGeneration,
      transport: transport,
      connection: connection,
    )) {
      return;
    }
    await connection.send(
      ClientSignalingEnvelope(
        type: 'signal.iceCandidate',
        messageId: _messageIdGenerator.nextId('ice'),
        toPeerId: remotePeerId,
        payload: candidate.toJson(),
      ),
    );
  }

  void _handlePeerRealtimeMessage(String message) {
    final CollaborationPreviewSample decoded;
    try {
      decoded = codec.decodePeerRealtimeMessage(message);
    } on CollaborationException {
      _handlePeerRealtimeDecodeFailure();
      return;
    } catch (_) {
      _handlePeerRealtimeDecodeFailure();
      return;
    }
    final bool applied = remotePreviewStore.applyPreview(decoded, _clock());
    if (applied) {
      notifyListeners();
    }
  }

  void _handlePeerCommandMessage(String message) {
    final Object decoded;
    try {
      decoded = codec.decodePeerCommandMessage(message);
    } on CollaborationException catch (error) {
      _failCommandLane(error);
      return;
    } catch (_) {
      _failCommandLane(
        const CollaborationException(
          code: CollaborationErrorCode.invalidPayload,
          message: 'Remote command lane payload could not be decoded.',
        ),
      );
      return;
    }
    if (decoded is CollaborationDocumentSnapshotEnvelope) {
      final RemoteCollaborationSessionController? remoteController =
          remoteSessionController;
      if (remoteController == null) {
        _failRemoteDocumentPipeline(
          const CollaborationException(
            code: CollaborationErrorCode.invalidPayload,
            message: 'Remote snapshot arrived without a document controller.',
          ),
        );
        return;
      }
      final bool applied = _applyRemoteDocumentSnapshot(
        remoteController: remoteController,
        snapshot: decoded,
      );
      if (!applied) {
        _failRemoteDocumentPipeline(
          remoteController.state.error ??
              const CollaborationException(
                code: CollaborationErrorCode.invalidPayload,
                message: 'Remote document snapshot was rejected.',
              ),
        );
      }
      return;
    }
    if (decoded is CollaborationDocumentResyncEnvelope) {
      _handleDocumentResync(decoded);
      return;
    }
    if (decoded is! CollaborationCommandEnvelope) {
      return;
    }
    _handleDurableCommand(decoded);
  }

  void _handleDurableCommand(CollaborationCommandEnvelope command) {
    final CollaborationPeerCredentials? credentials = _state.credentials;
    if (credentials != null && command.originPeerId == credentials.peerId) {
      _handleSelfOriginCommand(command);
      return;
    }
    if (!_tryMarkRemoteCommandAccepted(command)) {
      return;
    }

    final RemoteCollaborationSessionController? remoteController =
        remoteSessionController;
    if (_attachedEditor == null && remoteController != null) {
      final bool applied = remoteController.applyCommand(command);
      if (!applied) {
        _removeAcceptedCommand(command.commandId);
        final CollaborationException? error = remoteController.state.error;
        if (error != null) {
          _fail(error);
        }
        return;
      }
      _acceptedDocumentRevision = command.baseRevision;
      _finalizeRemotePreview(command);
      return;
    }

    final InkEditorController? editor = _attachedEditor;
    if (editor == null) {
      _failRemoteDocumentPipeline(
        const CollaborationException(
          code: CollaborationErrorCode.missingSnapshot,
          message: 'Remote command arrived before a valid document snapshot.',
        ),
      );
      _removeAcceptedCommand(command.commandId);
      return;
    }

    final InkEditorPublicEvent event;
    try {
      event = InkEditorPublicEvent.fromJson(command.payload);
    } catch (_) {
      _removeAcceptedCommand(command.commandId);
      _failRemoteDocumentPipeline(
        const CollaborationException(
          code: CollaborationErrorCode.invalidPayload,
          message: 'Remote command payload is not a valid editor event.',
        ),
      );
      return;
    }

    final CollaborationException? validationError = _validateCommandForEditor(
      command: command,
      event: event,
      editor: editor,
    );
    if (validationError != null) {
      _removeAcceptedCommand(command.commandId);
      if (credentials?.role == CollaborationPeerRole.host &&
          validationError.code == CollaborationErrorCode.staleRevision) {
        unawaited(
          _sendDocumentResync(
            rejectedCommandIds: <String>[command.commandId],
            reason: validationError.message,
          ),
        );
      } else {
        _failRemoteDocumentPipeline(validationError);
      }
      return;
    }

    _applyingRemoteCommand = true;
    _suppressedReplayEventIds.add(event.eventId);
    final InkEditorCommandResult result;
    try {
      result = editor.applyAuthoritativeEvent(event: event);
    } finally {
      _applyingRemoteCommand = false;
    }
    if (!result.isApplied) {
      _suppressedReplayEventIds.remove(event.eventId);
      _removeAcceptedCommand(command.commandId);
      _failRemoteDocumentPipeline(
        CollaborationException(
          code: CollaborationErrorCode.invalidPayload,
          message: result.message ?? 'Remote command was rejected by editor.',
        ),
      );
      return;
    }

    _finalizeRemotePreview(command);
    _acceptedDocumentRevision = command.baseRevision;
    if (credentials?.role == CollaborationPeerRole.host &&
        command.originPeerId != credentials?.peerId) {
      unawaited(_transport?.sendCommand(codec.encodeCommandEnvelope(command)));
    }
  }

  void _handleDocumentResync(CollaborationDocumentResyncEnvelope resync) {
    final CollaborationPeerCredentials? credentials = _state.credentials;
    if (credentials?.role != CollaborationPeerRole.client) {
      return;
    }
    bool rejectedAnyPendingCommand = false;
    for (final String commandId in resync.rejectedCommandIds) {
      final _PendingLocalCommand? pending = _localCommands[commandId];
      if (pending?.status != _LocalCommandStatus.pending) {
        continue;
      }
      rejectedAnyPendingCommand = true;
      _localCommands[commandId] = pending!.copyWith(
        status: _LocalCommandStatus.rejected,
        rejectionReason: resync.reason,
      );
      final String? finalizesInteractionId = pending.finalizesInteractionId;
      if (finalizesInteractionId != null) {
        remotePreviewStore.finalizeInteraction(
          finalizesInteractionId,
          _clock(),
        );
      }
    }
    final RemoteCollaborationSessionController? remoteController =
        remoteSessionController;
    if (remoteController == null) {
      _failRemoteDocumentPipeline(
        const CollaborationException(
          code: CollaborationErrorCode.invalidPayload,
          message: 'Document resync arrived without a document controller.',
        ),
      );
      return;
    }
    final bool applied = _applyRemoteDocumentSnapshot(
      remoteController: remoteController,
      snapshot: resync.snapshot,
    );
    if (!applied) {
      _failRemoteDocumentPipeline(
        remoteController.state.error ??
            const CollaborationException(
              code: CollaborationErrorCode.invalidPayload,
              message: 'Document resync snapshot was rejected.',
            ),
      );
      return;
    }
    if (rejectedAnyPendingCommand) {
      _emitDiagnostic(
        CollaborationException(
          code: CollaborationErrorCode.staleRevision,
          message: resync.reason,
        ),
      );
    }
    notifyListeners();
  }

  /// Applies a remote snapshot while keeping editor subscriptions coherent.
  bool _applyRemoteDocumentSnapshot({
    required RemoteCollaborationSessionController remoteController,
    required CollaborationDocumentSnapshotEnvelope snapshot,
  }) {
    final InkEditorController? previousController =
        remoteController.state.controller;
    final bool wasAttached =
        previousController != null &&
        identical(_attachedEditor, previousController);
    if (wasAttached) {
      _detachEditorSubscriptions();
    }
    final bool applied = remoteController.applySnapshot(snapshot);
    if (applied && wasAttached) {
      final InkEditorController? nextController =
          remoteController.state.controller;
      if (nextController != null) {
        attachEditor(nextController);
      }
    }
    if (applied) {
      _acceptedDocumentRevision = snapshot.revision;
    }
    return applied;
  }

  void _markCommandAccepted(CollaborationCommandEnvelope command) {
    _acceptedCommands[command.commandId] =
        _AcceptedCommandFingerprint.fromCommand(command);
    _acceptedDocumentRevision = command.baseRevision;
  }

  bool _tryMarkRemoteCommandAccepted(CollaborationCommandEnvelope command) {
    final _AcceptedCommandFingerprint nextFingerprint =
        _AcceptedCommandFingerprint.fromCommand(command);
    final _AcceptedCommandFingerprint? existingFingerprint =
        _acceptedCommands[command.commandId];
    if (existingFingerprint == null) {
      _acceptedCommands[command.commandId] = nextFingerprint;
      return true;
    }
    if (existingFingerprint.matches(nextFingerprint)) {
      _emitDiagnostic(
        const CollaborationException(
          code: CollaborationErrorCode.duplicateCommand,
          message: 'Duplicate remote command was ignored.',
        ),
      );
      return false;
    }
    _fail(
      const CollaborationException(
        code: CollaborationErrorCode.duplicateCommand,
        message: 'Conflicting duplicate remote command was rejected.',
      ),
    );
    return false;
  }

  void _removeAcceptedCommand(String commandId) {
    _acceptedCommands.remove(commandId);
  }

  /// Handles host echoes or duplicate replays for commands authored locally.
  void _handleSelfOriginCommand(CollaborationCommandEnvelope command) {
    final _PendingLocalCommand? pending = _localCommands[command.commandId];
    if (pending?.status == _LocalCommandStatus.pending) {
      _acknowledgePendingLocalCommand(command: command, pending: pending!);
      return;
    }
    if (_acceptedCommands.containsKey(command.commandId)) {
      _tryMarkRemoteCommandAccepted(command);
      return;
    }
    _failRemoteDocumentPipeline(
      const CollaborationException(
        code: CollaborationErrorCode.invalidPayload,
        message: 'Self-origin command does not match a pending local command.',
      ),
    );
  }

  /// Marks a pending local command as host-accepted after full echo validation.
  void _acknowledgePendingLocalCommand({
    required CollaborationCommandEnvelope command,
    required _PendingLocalCommand pending,
  }) {
    if (!pending.matchesCommand(command)) {
      _failRemoteDocumentPipeline(
        const CollaborationException(
          code: CollaborationErrorCode.invalidPayload,
          message:
              'Accepted local command metadata does not match pending command.',
        ),
      );
      return;
    }
    final InkEditorPublicEvent event;
    try {
      event = InkEditorPublicEvent.fromJson(command.payload);
    } catch (_) {
      _failRemoteDocumentPipeline(
        const CollaborationException(
          code: CollaborationErrorCode.invalidPayload,
          message:
              'Accepted local command payload is not a valid editor event.',
        ),
      );
      return;
    }
    if (!_eventMetadataMatchesCommand(command: command, event: event)) {
      _failRemoteDocumentPipeline(
        const CollaborationException(
          code: CollaborationErrorCode.invalidPayload,
          message:
              'Accepted local command metadata does not match its editor event.',
        ),
      );
      return;
    }
    _localCommands[command.commandId] = pending.copyWith(
      status: _LocalCommandStatus.accepted,
    );
    _markCommandAccepted(command);
    _attachedEditor?.markCollaborationHistoryEntry(
      event: event,
      originPeerId: command.originPeerId,
      commandId: command.commandId,
      accepted: true,
    );
    _finalizeRemotePreview(command);
  }

  void _finalizeRemotePreview(CollaborationCommandEnvelope command) {
    final String? finalizesInteractionId = command.finalizesInteractionId;
    if (finalizesInteractionId != null) {
      remotePreviewStore.finalizeInteraction(finalizesInteractionId, _clock());
      notifyListeners();
    }
  }

  /// Drops invalid realtime preview payloads without changing durable state.
  void _handlePeerRealtimeDecodeFailure() {}

  void _handlePeerChatMessage(String message) {
    final Object decoded;
    try {
      decoded = codec.decodePeerMessage(message);
    } on CollaborationException {
      return;
    } catch (_) {
      return;
    }
    if (decoded is CollaborationChatMessageEnvelope) {
      final CollaborationPeerRole? senderRole = _validatedRemoteRole(
        roomId: decoded.roomId,
        senderPeerId: decoded.senderPeerId,
      );
      if (senderRole == null) {
        return;
      }
      chatStore.acceptRemote(
        CollaborationChatEntry(
          messageId: decoded.messageId,
          roomId: decoded.roomId,
          senderPeerId: decoded.senderPeerId,
          senderRole: senderRole,
          body: decoded.body,
          sentAt: decoded.sentAt,
          isLocal: false,
          deliveryState: CollaborationChatDeliveryState.received,
        ),
        visible: false,
      );
      return;
    }
    if (decoded is CollaborationChatTypingEnvelope) {
      final CollaborationPeerRole? senderRole = _validatedRemoteRole(
        roomId: decoded.roomId,
        senderPeerId: decoded.senderPeerId,
      );
      if (senderRole == null) {
        return;
      }
      chatStore.setRemoteTyping(decoded.isTyping);
    }
  }

  Future<void> _sendChatEntry(CollaborationChatEntry entry) async {
    final PeerTransport? transport = _transport;
    if (transport == null || !_state.chatReady) {
      chatStore.markFailed(entry.messageId);
      return;
    }
    final CollaborationChatMessageEnvelope envelope =
        CollaborationChatMessageEnvelope(
          messageId: entry.messageId,
          roomId: entry.roomId,
          senderPeerId: entry.senderPeerId,
          body: entry.body,
          sentAt: entry.sentAt,
        );
    try {
      await transport.sendChat(codec.encodeChatMessage(envelope));
      chatStore.markSentLocally(entry.messageId);
    } on CollaborationException {
      chatStore.markFailed(entry.messageId);
    } catch (_) {
      chatStore.markFailed(entry.messageId);
    }
  }

  Future<void> _sendHostSnapshotIfReady() async {
    final CollaborationPeerCredentials? credentials = _state.credentials;
    final PeerTransport? transport = _transport;
    final InkEditorController? editor = _attachedEditor;
    if (_snapshotSentForConnection ||
        credentials == null ||
        credentials.role != CollaborationPeerRole.host ||
        transport == null ||
        editor == null ||
        !_state.laneReadiness.commandReady) {
      return;
    }
    _snapshotSentForConnection = true;
    final CollaborationDocumentSnapshotEnvelope snapshot =
        CollaborationDocumentSnapshotEnvelope.fromDocument(
          messageId: _messageIdGenerator.nextId('snapshot'),
          snapshotId: _messageIdGenerator.nextId('document-snapshot'),
          document: editor.document,
          activePageId: editor.activePageId,
          revision: editor.documentRevision,
          sentAt: _clock(),
        );
    try {
      await transport.sendCommand(codec.encodeDocumentSnapshot(snapshot));
      _acceptedDocumentRevision = snapshot.revision;
    } on CollaborationException catch (error) {
      _snapshotSentForConnection = false;
      _fail(error);
    } catch (_) {
      _snapshotSentForConnection = false;
      _fail(
        const CollaborationException(
          code: CollaborationErrorCode.transportFailure,
          message: 'Failed to send collaboration document snapshot.',
        ),
      );
    }
  }

  Future<void> _sendDocumentResync({
    required List<String> rejectedCommandIds,
    required String reason,
  }) async {
    final PeerTransport? transport = _transport;
    final InkEditorController? editor = _attachedEditor;
    if (transport == null || editor == null || rejectedCommandIds.isEmpty) {
      return;
    }
    final CollaborationDocumentSnapshotEnvelope snapshot =
        CollaborationDocumentSnapshotEnvelope.fromDocument(
          messageId: _messageIdGenerator.nextId('snapshot'),
          snapshotId: _messageIdGenerator.nextId('document-snapshot'),
          document: editor.document,
          activePageId: editor.activePageId,
          revision: editor.documentRevision,
          sentAt: _clock(),
        );
    final CollaborationDocumentResyncEnvelope resync =
        CollaborationDocumentResyncEnvelope(
          messageId: _messageIdGenerator.nextId('resync'),
          rejectedCommandIds: rejectedCommandIds,
          snapshot: snapshot,
          reason: reason,
          sentAt: _clock(),
        );
    try {
      await transport.sendCommand(codec.encodeDocumentResync(resync));
    } catch (_) {
      return;
    }
  }

  CollaborationException? _validateCommandForEditor({
    required CollaborationCommandEnvelope command,
    required InkEditorPublicEvent event,
    required InkEditorController editor,
  }) {
    if (command.documentId != editor.document.id) {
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
    final CollaborationPeerRole? role = _state.credentials?.role;
    final int acceptedRevisionBaseline = role == CollaborationPeerRole.client
        ? _acceptedDocumentRevision ?? editor.documentRevision
        : editor.documentRevision;
    final int expectedRevision = acceptedRevisionBaseline + 1;
    if (command.baseRevision != expectedRevision) {
      return const CollaborationException(
        code: CollaborationErrorCode.staleRevision,
        message: 'Remote command revision is not the next accepted revision.',
      );
    }
    final String targetPageId = _targetPageId(command: command, event: event);
    if (_requiresExistingPage(event) &&
        targetPageId.isNotEmpty &&
        !_containsPage(document: editor.document, pageId: targetPageId)) {
      return const CollaborationException(
        code: CollaborationErrorCode.wrongPage,
        message: 'Remote command targeted a page that is not in the document.',
      );
    }
    return null;
  }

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

  String _targetPageId({
    required CollaborationCommandEnvelope command,
    required InkEditorPublicEvent event,
  }) {
    if (command.pageId.isNotEmpty) {
      return command.pageId;
    }
    return event.entityIds['pageId'] ?? '';
  }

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

  bool _containsPage({
    required InkNoteDocument document,
    required String pageId,
  }) {
    return document.pages.any((InkPage page) {
      return page.id == pageId;
    });
  }

  CollaborationPeerRole? _validatedRemoteRole({
    required String roomId,
    required String senderPeerId,
  }) {
    final CollaborationPeerCredentials? credentials = _state.credentials;
    final String? remotePeerId = _state.remotePeerId;
    if (credentials == null ||
        roomId != credentials.roomId ||
        senderPeerId == credentials.peerId ||
        senderPeerId != remotePeerId) {
      return null;
    }
    return switch (credentials.role) {
      CollaborationPeerRole.host => CollaborationPeerRole.client,
      CollaborationPeerRole.client => CollaborationPeerRole.host,
    };
  }

  String _startInteraction(int pointerId) {
    final String interactionId =
        '${_state.credentials?.peerId ?? 'local'}:${_messageIdGenerator.nextId('interaction')}:$pointerId';
    _interactionIdsByPointer[pointerId] = interactionId;
    return interactionId;
  }

  String _nextPeerScopedId(String kind) {
    final String peerId = _state.credentials?.peerId ?? 'local';
    return '$peerId:${_messageIdGenerator.nextId(kind)}';
  }

  Future<void> _resetActiveConnection({
    bool clearChat = true,
    bool clearRemoteDocument = true,
  }) async {
    await _signalingSubscription?.cancel();
    await _iceSubscription?.cancel();
    await _realtimeSubscription?.cancel();
    await _commandSubscription?.cancel();
    await _chatSubscription?.cancel();
    await _readySubscription?.cancel();
    await _signalingConnection?.close();
    await _transport?.close();
    _signalingSubscription = null;
    _iceSubscription = null;
    _realtimeSubscription = null;
    _commandSubscription = null;
    _chatSubscription = null;
    _readySubscription = null;
    _signalingConnection = null;
    _transport = null;
    _snapshotSentForConnection = false;
    _acceptedCommands.clear();
    _localCommands.clear();
    _suppressedReplayEventIds.clear();
    _interactionIdsByPointer.clear();
    _pendingFinalizedInteractionId = null;
    _acceptedDocumentRevision = null;
    _configureAttachedEditorCollaborationScope(clear: true);
    if (clearRemoteDocument) {
      remoteSessionController?.clear();
    }
    if (clearChat) {
      chatStore.clear();
    }
  }

  int _beginOperation() {
    _operationGeneration += 1;
    return _operationGeneration;
  }

  void _invalidateActiveOperations() {
    _operationGeneration += 1;
  }

  bool _isStaleOperation(int operationGeneration) {
    return _disposed || operationGeneration != _operationGeneration;
  }

  bool _isActiveConnection({
    required int operationGeneration,
    required PeerTransport transport,
    required SignalingConnection connection,
  }) {
    return !_isStaleOperation(operationGeneration) &&
        identical(_transport, transport) &&
        identical(_signalingConnection, connection);
  }

  void _detachEditorSubscriptions() {
    final StreamSubscription<InkEditorRealtimeEvent>? rawTraceSubscription =
        _rawTraceSubscription;
    if (rawTraceSubscription != null) {
      unawaited(rawTraceSubscription.cancel());
    }
    final StreamSubscription<InkEditorPublicEvent>? publicEventSubscription =
        _publicEventSubscription;
    if (publicEventSubscription != null) {
      unawaited(publicEventSubscription.cancel());
    }
    _rawTraceSubscription = null;
    _publicEventSubscription = null;
    final InkEditorController? controller = _attachedEditor;
    controller?.setCollaborationHistoryPeerId(null);
    _attachedEditor = null;
    _interactionIdsByPointer.clear();
    _pendingFinalizedInteractionId = null;
  }

  void _fail(CollaborationException error) {
    _emit(
      _state.copyWith(status: CollaborationSessionStatus.error, error: error),
    );
  }

  /// Fails the reliable command lane and marks remote document state unsafe.
  void _failCommandLane(CollaborationException error) {
    remoteSessionController?.markError(error);
    _fail(error);
  }

  /// Fails remote document apply after a reliable command-lane payload decodes.
  void _failRemoteDocumentPipeline(CollaborationException error) {
    remoteSessionController?.markError(error);
    _fail(error);
  }

  CollaborationException _exceptionFromObject(Object error) {
    if (error is CollaborationException) {
      return error;
    }
    return const CollaborationException(
      code: CollaborationErrorCode.networkFailure,
      message: 'Collaboration signaling stream failed.',
    );
  }

  /// Maps command lane stream failures into structured collaboration errors.
  CollaborationException _commandLaneExceptionFromObject(Object error) {
    if (error is CollaborationException) {
      return error;
    }
    return const CollaborationException(
      code: CollaborationErrorCode.invalidPayload,
      message: 'Remote command lane stream failed.',
    );
  }

  void _emit(CollaborationSessionState state) {
    if (_disposed) {
      return;
    }
    _state = state;
    _configureAttachedEditorCollaborationScope(credentials: state.credentials);
    notifyListeners();
  }

  void _emitCurrentState() {
    if (_disposed) {
      return;
    }
    notifyListeners();
  }

  /// Publishes a non-fatal diagnostic while keeping the session connected.
  void _emitDiagnostic(CollaborationException diagnostic) {
    _emit(
      _state.copyWith(
        diagnostic: diagnostic,
        diagnosticSequence: _state.diagnosticSequence + 1,
      ),
    );
  }

  /// Applies the active peer id to editor history ownership filtering.
  void _configureAttachedEditorCollaborationScope({
    CollaborationPeerCredentials? credentials,
    bool clear = false,
  }) {
    final InkEditorController? editor = _attachedEditor;
    if (editor == null) {
      return;
    }
    if (clear) {
      editor.setCollaborationHistoryPeerId(null);
      return;
    }
    final CollaborationPeerCredentials? effectiveCredentials =
        credentials ?? _state.credentials;
    editor.setCollaborationHistoryPeerId(effectiveCredentials?.peerId);
  }
}
