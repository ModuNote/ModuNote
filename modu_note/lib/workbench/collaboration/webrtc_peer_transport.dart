import 'dart:async';

import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:modu_note/workbench/collaboration/collaboration_models.dart';
import 'package:modu_note/workbench/collaboration/peer_transport.dart';

/// Production peer transport factory backed by `flutter_webrtc`.
class WebRtcPeerTransportFactory implements PeerTransportFactory {
  /// Creates a WebRTC peer transport factory.
  const WebRtcPeerTransportFactory({
    this.iceServers = const <Map<String, String>>[
      <String, String>{'urls': 'stun:stun.l.google.com:19302'},
    ],
  });

  /// STUN/TURN server configuration passed to WebRTC.
  final List<Map<String, String>> iceServers;

  @override
  PeerTransport createTransport({required CollaborationPeerRole role}) {
    return WebRtcPeerTransport(role: role, iceServers: iceServers);
  }
}

/// `flutter_webrtc` implementation of the collaboration peer transport.
class WebRtcPeerTransport implements PeerTransport {
  /// Creates a WebRTC peer transport.
  WebRtcPeerTransport({
    required this.role,
    required this.iceServers,
    this.realtimeLabel = 'modu-note.preview.v1',
    this.commandLabel = 'modu-note.command.v1',
    this.chatLabel = 'modu-note.chat.v1',
  });

  /// Local peer role for offer/answer behavior.
  final CollaborationPeerRole role;

  /// ICE server configuration.
  final List<Map<String, String>> iceServers;

  /// Label used for the unordered unreliable DataChannel.
  final String realtimeLabel;

  /// Label used for the ordered reliable DataChannel.
  final String commandLabel;

  /// Label used for the ordered reliable chat DataChannel.
  final String chatLabel;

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

  RTCPeerConnection? _peerConnection;
  RTCDataChannel? _realtimeChannel;
  RTCDataChannel? _commandChannel;
  RTCDataChannel? _chatChannel;
  Future<RTCPeerConnection>? _initializingConnection;
  final List<CollaborationIceCandidatePayload> _pendingRemoteIceCandidates =
      <CollaborationIceCandidatePayload>[];
  bool _remoteDescriptionSet = false;
  bool _closed = false;

  @override
  Stream<CollaborationIceCandidatePayload> get localIceCandidates {
    return _localIceCandidates.stream;
  }

  @override
  Stream<String> get realtimeMessages {
    return _realtimeMessages.stream;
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
  Future<CollaborationSdpPayload> createOffer() async {
    if (role != CollaborationPeerRole.host) {
      throw const CollaborationException(
        code: CollaborationErrorCode.transportFailure,
        message: 'Only the host peer can create collaboration offers.',
      );
    }
    final RTCPeerConnection connection = await _connection();
    await _ensureHostDataChannels(connection);
    final RTCSessionDescription offer = await connection.createOffer(
      <String, dynamic>{
        'offerToReceiveAudio': false,
        'offerToReceiveVideo': false,
      },
    );
    await connection.setLocalDescription(offer);
    return CollaborationSdpPayload(sdp: offer.sdp ?? '', sdpType: offer.type!);
  }

  @override
  Future<CollaborationSdpPayload> createAnswer(
    CollaborationSdpPayload offer,
  ) async {
    if (role != CollaborationPeerRole.client) {
      throw const CollaborationException(
        code: CollaborationErrorCode.transportFailure,
        message: 'Only the client peer can answer collaboration offers.',
      );
    }
    final RTCPeerConnection connection = await _connection();
    await connection.setRemoteDescription(
      RTCSessionDescription(offer.sdp, offer.sdpType),
    );
    _remoteDescriptionSet = true;
    await _flushPendingRemoteIceCandidates(connection);
    final RTCSessionDescription answer = await connection.createAnswer();
    await connection.setLocalDescription(answer);
    return CollaborationSdpPayload(
      sdp: answer.sdp ?? '',
      sdpType: answer.type!,
    );
  }

  @override
  Future<void> acceptAnswer(CollaborationSdpPayload answer) async {
    final RTCPeerConnection connection = await _connection();
    await connection.setRemoteDescription(
      RTCSessionDescription(answer.sdp, answer.sdpType),
    );
    _remoteDescriptionSet = true;
    await _flushPendingRemoteIceCandidates(connection);
  }

  @override
  Future<void> addRemoteIceCandidate(
    CollaborationIceCandidatePayload candidate,
  ) async {
    final RTCPeerConnection connection = await _connection();
    if (!_remoteDescriptionSet) {
      _pendingRemoteIceCandidates.add(candidate);
      return;
    }
    await _addRemoteIceCandidateNow(connection, candidate);
  }

  Future<void> _addRemoteIceCandidateNow(
    RTCPeerConnection connection,
    CollaborationIceCandidatePayload candidate,
  ) async {
    await connection.addCandidate(
      RTCIceCandidate(
        candidate.candidate,
        candidate.sdpMid,
        candidate.sdpMLineIndex,
      ),
    );
  }

  Future<void> _flushPendingRemoteIceCandidates(
    RTCPeerConnection connection,
  ) async {
    final List<CollaborationIceCandidatePayload> candidates =
        _pendingRemoteIceCandidates.toList(growable: false);
    _pendingRemoteIceCandidates.clear();
    for (final CollaborationIceCandidatePayload candidate in candidates) {
      await _addRemoteIceCandidateNow(connection, candidate);
    }
  }

  @override
  Future<void> sendRealtime(String message) async {
    final RTCDataChannel? channel = _realtimeChannel;
    if (channel == null) {
      throw const CollaborationException(
        code: CollaborationErrorCode.transportFailure,
        message: 'Realtime collaboration lane is not open.',
      );
    }
    channel.send(RTCDataChannelMessage(message));
  }

  @override
  Future<void> sendCommand(String message) async {
    final RTCDataChannel? channel = _commandChannel;
    if (channel == null) {
      throw const CollaborationException(
        code: CollaborationErrorCode.transportFailure,
        message: 'Command collaboration lane is not open.',
      );
    }
    channel.send(RTCDataChannelMessage(message));
  }

  @override
  Future<void> sendChat(String message) async {
    final RTCDataChannel? channel = _chatChannel;
    if (channel == null) {
      throw const CollaborationException(
        code: CollaborationErrorCode.transportFailure,
        message: 'Chat collaboration lane is not open.',
      );
    }
    channel.send(RTCDataChannelMessage(message));
  }

  @override
  Future<void> close() async {
    if (_closed) {
      return;
    }
    _closed = true;
    await _realtimeChannel?.close();
    await _commandChannel?.close();
    await _chatChannel?.close();
    await _peerConnection?.close();
    await _localIceCandidates.close();
    await _realtimeMessages.close();
    await _commandMessages.close();
    await _chatMessages.close();
    await _readyStates.close();
  }

  Future<RTCPeerConnection> _connection() {
    final RTCPeerConnection? existingConnection = _peerConnection;
    if (existingConnection != null) {
      return Future<RTCPeerConnection>.value(existingConnection);
    }
    final Future<RTCPeerConnection>? initializingConnection =
        _initializingConnection;
    if (initializingConnection != null) {
      return initializingConnection;
    }
    final Future<RTCPeerConnection> createdConnection = _createConnection();
    _initializingConnection = createdConnection;
    return createdConnection;
  }

  Future<RTCPeerConnection> _createConnection() async {
    final RTCPeerConnection connection = await createPeerConnection(
      <String, dynamic>{
        'iceServers': iceServers,
        'sdpSemantics': 'unified-plan',
      },
    );
    connection.onIceCandidate = (RTCIceCandidate candidate) {
      if (candidate.candidate == null || candidate.candidate!.isEmpty) {
        return;
      }
      _localIceCandidates.add(
        CollaborationIceCandidatePayload(
          candidate: candidate.candidate!,
          sdpMid: candidate.sdpMid,
          sdpMLineIndex: candidate.sdpMLineIndex,
        ),
      );
    };
    connection.onDataChannel = _bindRemoteDataChannel;
    _peerConnection = connection;
    return connection;
  }

  Future<void> _ensureHostDataChannels(RTCPeerConnection connection) async {
    if (_realtimeChannel == null) {
      final RTCDataChannel realtimeChannel = await connection.createDataChannel(
        realtimeLabel,
        RTCDataChannelInit()
          ..ordered = false
          ..maxRetransmits = 0,
      );
      _bindRealtimeChannel(realtimeChannel);
    }
    if (_commandChannel == null) {
      final RTCDataChannel commandChannel = await connection.createDataChannel(
        commandLabel,
        RTCDataChannelInit()..ordered = true,
      );
      _bindCommandChannel(commandChannel);
    }
    if (_chatChannel == null) {
      final RTCDataChannel chatChannel = await connection.createDataChannel(
        chatLabel,
        RTCDataChannelInit()..ordered = true,
      );
      _bindChatChannel(chatChannel);
    }
  }

  void _bindRemoteDataChannel(RTCDataChannel channel) {
    if (channel.label == realtimeLabel) {
      _bindRealtimeChannel(channel);
      return;
    }
    if (channel.label == commandLabel) {
      _bindCommandChannel(channel);
      return;
    }
    if (channel.label == chatLabel) {
      _bindChatChannel(channel);
    }
  }

  void _bindRealtimeChannel(RTCDataChannel channel) {
    _realtimeChannel = channel;
    channel.onMessage = (RTCDataChannelMessage message) {
      if (!message.isBinary) {
        _realtimeMessages.add(message.text);
      }
    };
    channel.onDataChannelState = (_) {
      _emitReadyState();
    };
    _emitReadyState();
  }

  void _bindCommandChannel(RTCDataChannel channel) {
    _commandChannel = channel;
    channel.onMessage = (RTCDataChannelMessage message) {
      if (!message.isBinary) {
        _commandMessages.add(message.text);
      }
    };
    channel.onDataChannelState = (_) {
      _emitReadyState();
    };
    _emitReadyState();
  }

  void _bindChatChannel(RTCDataChannel channel) {
    _chatChannel = channel;
    channel.onMessage = (RTCDataChannelMessage message) {
      if (!message.isBinary) {
        _chatMessages.add(message.text);
      }
    };
    channel.onDataChannelState = (_) {
      _emitReadyState();
    };
    _emitReadyState();
  }

  void _emitReadyState() {
    if (_readyStates.isClosed) {
      return;
    }
    _readyStates.add(
      CollaborationLaneReadiness(
        previewReady:
            _realtimeChannel?.state == RTCDataChannelState.RTCDataChannelOpen,
        commandReady:
            _commandChannel?.state == RTCDataChannelState.RTCDataChannelOpen,
        chatReady:
            _chatChannel?.state == RTCDataChannelState.RTCDataChannelOpen,
      ),
    );
  }
}
