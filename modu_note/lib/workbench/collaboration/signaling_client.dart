import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:modu_note/editor_core/infrastructure/persistence/ink_json.dart';
import 'package:modu_note/workbench/collaboration/collaboration_message_codec.dart';
import 'package:modu_note/workbench/collaboration/collaboration_models.dart';

/// Boundary for room lifecycle and WebSocket signaling operations.
abstract interface class SignalingClient {
  /// Creates a room and returns host peer credentials.
  Future<CollaborationPeerCredentials> createRoom({String? title});

  /// Lists public room snapshots.
  Future<List<CollaborationRoomSnapshot>> listRooms();

  /// Loads one public room snapshot.
  Future<CollaborationRoomSnapshot> getRoom(String roomId);

  /// Registers the single client peer for a room.
  Future<CollaborationPeerCredentials> joinRoom({
    required String roomId,
    String? displayName,
  });

  /// Opens a peer-scoped room WebSocket for signaling.
  Future<SignalingConnection> connect(CollaborationPeerCredentials credentials);
}

/// Active signaling WebSocket connection for one registered peer.
abstract interface class SignalingConnection {
  /// Decoded messages emitted by the signaling server.
  Stream<CollaborationSignalingMessage> get messages;

  /// Sends a client-sent signaling envelope.
  Future<void> send(ClientSignalingEnvelope envelope);

  /// Closes the signaling connection.
  Future<void> close();
}

/// `dart:io` signaling client compatible with the FastAPI server.
class DartIoSignalingClient implements SignalingClient {
  /// Creates a FastAPI-compatible signaling client.
  DartIoSignalingClient({
    required this.baseUri,
    HttpClient? httpClient,
    this.codec = const CollaborationMessageCodec(),
  }) : _httpClient = httpClient ?? HttpClient();

  /// Base HTTP URI for the signaling server.
  final Uri baseUri;

  /// Codec used for WebSocket messages.
  final CollaborationMessageCodec codec;

  final HttpClient _httpClient;

  @override
  Future<CollaborationPeerCredentials> createRoom({String? title}) async {
    final JsonMap payload = <String, Object?>{'title': title};
    final JsonMap response = await _requestJson(
      method: 'POST',
      path: '/rooms',
      payload: payload,
      expectedStatuses: const <int>{201},
    );
    return CollaborationPeerCredentials.fromJson(response);
  }

  @override
  Future<CollaborationRoomSnapshot> getRoom(String roomId) async {
    final JsonMap response = await _requestJson(
      method: 'GET',
      path: '/rooms/$roomId',
      expectedStatuses: const <int>{200},
    );
    return CollaborationRoomSnapshot.fromJson(response);
  }

  @override
  Future<CollaborationPeerCredentials> joinRoom({
    required String roomId,
    String? displayName,
  }) async {
    final JsonMap payload = <String, Object?>{'displayName': displayName};
    final JsonMap response = await _requestJson(
      method: 'POST',
      path: '/rooms/$roomId/peers',
      payload: payload,
      expectedStatuses: const <int>{201},
    );
    return CollaborationPeerCredentials.fromJson(response);
  }

  @override
  Future<List<CollaborationRoomSnapshot>> listRooms() async {
    final Object? response = await _requestDecoded(
      method: 'GET',
      path: '/rooms',
      expectedStatuses: const <int>{200},
    );
    return jsonList(response)
        .map((Object? value) {
          return CollaborationRoomSnapshot.fromJson(jsonMap(value));
        })
        .toList(growable: false);
  }

  @override
  Future<SignalingConnection> connect(
    CollaborationPeerCredentials credentials,
  ) async {
    final Uri wsUri = _webSocketUri(credentials);
    try {
      final WebSocket socket = await WebSocket.connect(
        wsUri.toString(),
        protocols: <String>[signalingSubprotocol, credentials.tokenSubprotocol],
      );
      if (socket.protocol != signalingSubprotocol) {
        await socket.close();
        throw const CollaborationException(
          code: CollaborationErrorCode.invalidToken,
          message: 'Signaling server rejected the collaboration subprotocol.',
        );
      }
      return DartIoSignalingConnection(socket: socket, codec: codec);
    } on CollaborationException {
      rethrow;
    } catch (_) {
      throw const CollaborationException(
        code: CollaborationErrorCode.networkFailure,
        message: 'Failed to open collaboration signaling connection.',
      );
    }
  }

  Future<JsonMap> _requestJson({
    required String method,
    required String path,
    required Set<int> expectedStatuses,
    JsonMap? payload,
  }) async {
    final Object? decoded = await _requestDecoded(
      method: method,
      path: path,
      payload: payload,
      expectedStatuses: expectedStatuses,
    );
    return jsonMap(decoded);
  }

  Future<Object?> _requestDecoded({
    required String method,
    required String path,
    required Set<int> expectedStatuses,
    JsonMap? payload,
  }) async {
    try {
      final Uri uri = baseUri.resolve(path);
      final HttpClientRequest request = await _httpClient.openUrl(method, uri);
      request.headers.contentType = ContentType.json;
      if (payload != null) {
        request.write(jsonEncode(payload));
      }
      final HttpClientResponse response = await request.close();
      final String body = await utf8.decoder.bind(response).join();
      final Object? decoded = body.isEmpty ? null : jsonDecode(body);
      if (expectedStatuses.contains(response.statusCode)) {
        return decoded;
      }
      throw _exceptionFromErrorResponse(response.statusCode, decoded);
    } on CollaborationException {
      rethrow;
    } catch (_) {
      throw const CollaborationException(
        code: CollaborationErrorCode.networkFailure,
        message: 'Collaboration signaling request failed.',
      );
    }
  }

  CollaborationException _exceptionFromErrorResponse(
    int statusCode,
    Object? decoded,
  ) {
    if (decoded is Map<Object?, Object?>) {
      final JsonMap json = Map<String, Object?>.from(decoded);
      final Object? code = json['code'];
      final Object? message = json['message'];
      if (code is String && message is String) {
        return CollaborationException(
          code: CollaborationErrorCode.fromJson(code),
          message: message,
        );
      }
    }
    return CollaborationException(
      code: CollaborationErrorCode.networkFailure,
      message: 'Unexpected signaling server response: $statusCode.',
    );
  }

  Uri _webSocketUri(CollaborationPeerCredentials credentials) {
    final Uri roomUri = baseUri.resolve('/rooms/${credentials.roomId}/ws');
    final String scheme = roomUri.scheme == 'https' ? 'wss' : 'ws';
    return roomUri.replace(
      scheme: scheme,
      queryParameters: <String, String>{'peerId': credentials.peerId},
    );
  }
}

/// `dart:io` WebSocket signaling connection.
class DartIoSignalingConnection implements SignalingConnection {
  /// Creates a signaling connection around an accepted WebSocket.
  DartIoSignalingConnection({required WebSocket socket, required this.codec})
    : _socket = socket {
    _subscription = _socket.listen(
      _handleSocketMessage,
      onError: _messages.addError,
      onDone: _messages.close,
      cancelOnError: false,
    );
  }

  /// Codec used for signaling envelopes.
  final CollaborationMessageCodec codec;

  final WebSocket _socket;
  final StreamController<CollaborationSignalingMessage> _messages =
      StreamController<CollaborationSignalingMessage>.broadcast();
  late final StreamSubscription<dynamic> _subscription;
  bool _closed = false;

  @override
  Stream<CollaborationSignalingMessage> get messages {
    return _messages.stream;
  }

  @override
  Future<void> send(ClientSignalingEnvelope envelope) async {
    _socket.add(codec.encodeClientSignalingEnvelope(envelope));
  }

  @override
  Future<void> close() async {
    if (_closed) {
      return;
    }
    _closed = true;
    await _subscription.cancel();
    await _socket.close();
    if (!_messages.isClosed) {
      await _messages.close();
    }
  }

  void _handleSocketMessage(dynamic value) {
    if (value is! String) {
      _messages.addError(
        const CollaborationException(
          code: CollaborationErrorCode.invalidPayload,
          message: 'Signaling server sent a non-text message.',
        ),
      );
      return;
    }
    try {
      _messages.add(codec.decodeServerSignalingMessage(value));
    } on CollaborationException catch (error) {
      _messages.addError(error);
    }
  }
}
