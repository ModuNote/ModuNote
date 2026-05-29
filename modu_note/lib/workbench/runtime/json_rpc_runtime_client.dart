import 'dart:async';
import 'dart:convert';

import 'package:modu_note/workbench/runtime/runtime_transport.dart';
import 'package:modu_note/workbench/runtime/script_runtime_models.dart';
import 'package:stream_channel/stream_channel.dart';

/// JSON-RPC client used to communicate with one script runtime host.
class JsonRpcRuntimeClient {
  /// Creates a JSON-RPC runtime client over a fakeable transport.
  JsonRpcRuntimeClient({required RuntimeTransport transport})
    : _transport = transport,
      _channel = transport.channel {
    _diagnosticSubscription = _transport.diagnostics.listen(
      _diagnosticController.add,
    );
  }

  final RuntimeTransport _transport;
  final StreamChannel<String> _channel;
  final StreamController<ScriptRuntimeOutputEntry> _outputController =
      StreamController<ScriptRuntimeOutputEntry>.broadcast();
  final StreamController<ScriptRuntimeDiagnostic> _diagnosticController =
      StreamController<ScriptRuntimeDiagnostic>.broadcast();
  final Map<int, Completer<Object?>> _pendingRequests =
      <int, Completer<Object?>>{};
  late final StreamSubscription<ScriptRuntimeDiagnostic>
  _diagnosticSubscription;
  StreamSubscription<String>? _messageSubscription;
  int _nextRequestId = 0;
  bool _isClosed = false;

  /// Runtime output notifications.
  Stream<ScriptRuntimeOutputEntry> get outputs {
    return _outputController.stream;
  }

  /// Runtime diagnostics.
  Stream<ScriptRuntimeDiagnostic> get diagnostics {
    return _diagnosticController.stream;
  }

  /// Starts listening to incoming JSON-RPC documents.
  void start() {
    if (_messageSubscription != null) {
      return;
    }
    _messageSubscription = _channel.stream.listen(
      _handleIncomingDocument,
      onError: (Object error) {
        _diagnosticController.add(
          ScriptRuntimeDiagnostic(
            level: ScriptRuntimeDiagnosticLevel.error,
            message: 'Runtime protocol stream failed: $error',
          ),
        );
      },
    );
  }

  /// Initializes the remote runtime host.
  Future<void> initialize(ScriptRuntimeLanguage language) async {
    await _sendRequest('runtime.initialize', <String, Object?>{
      'language': language.protocolName,
    });
  }

  /// Executes user code through the runtime host.
  Future<ScriptRuntimeExecutionResult> execute(
    ScriptRuntimeExecutionRequest request,
  ) async {
    final Object? response = await _sendRequest(
      'runtime.execute',
      request.toProtocolParams(),
    ).timeout(request.timeout);
    if (response is! Map) {
      throw const ScriptRuntimeException(
        'Runtime returned an invalid execution result.',
      );
    }
    return ScriptRuntimeExecutionResult.fromProtocol(response);
  }

  /// Cancels an active execution.
  Future<void> cancel(String executionId) async {
    await _sendRequest('runtime.cancel', <String, Object?>{
      'executionId': executionId,
    });
  }

  /// Disposes the remote runtime host and closes local transport resources.
  Future<void> dispose() async {
    if (_isClosed) {
      return;
    }
    _isClosed = true;
    try {
      await _sendRequest(
        'runtime.dispose',
      ).timeout(const Duration(milliseconds: 200));
    } catch (_) {
      // Disposal should still close local resources if the host is gone.
    }
    for (final Completer<Object?> completer in _pendingRequests.values) {
      if (!completer.isCompleted) {
        completer.completeError(
          const ScriptRuntimeException('Runtime client disposed.'),
        );
      }
    }
    _pendingRequests.clear();
    unawaited(_messageSubscription?.cancel() ?? Future<void>.value());
    await _diagnosticSubscription.cancel();
    try {
      await _transport.close().timeout(const Duration(milliseconds: 200));
    } catch (_) {
      // Tests and failed hosts should not be able to hang local disposal.
    }
    await _outputController.close();
    await _diagnosticController.close();
  }

  Future<Object?> _sendRequest(String method, [Object? params]) {
    start();
    if (_isClosed) {
      throw const ScriptRuntimeException('Runtime client is closed.');
    }
    _nextRequestId += 1;
    final int requestId = _nextRequestId;
    final Completer<Object?> completer = Completer<Object?>();
    _pendingRequests[requestId] = completer;
    _channel.sink.add(
      jsonEncode(<String, Object?>{
        'jsonrpc': '2.0',
        'id': requestId,
        'method': method,
        ...?params == null ? null : <String, Object?>{'params': params},
      }),
    );
    return completer.future;
  }

  void _handleIncomingDocument(String document) {
    try {
      final Object? decoded = jsonDecode(document);
      if (decoded is! Map<String, dynamic>) {
        _addProtocolDiagnostic('Runtime sent a non-object JSON-RPC document.');
        return;
      }
      _handleIncomingMessage(decoded);
    } on FormatException {
      _addProtocolDiagnostic('Runtime sent malformed JSON-RPC data.');
    }
  }

  void _handleIncomingMessage(Map<String, dynamic> message) {
    if (message.containsKey('result') || message.containsKey('error')) {
      _handleResponse(message);
      return;
    }
    final Object? method = message['method'];
    if (method is! String) {
      _addProtocolDiagnostic('Runtime sent a message without a method.');
      return;
    }
    final Object? params = message['params'];
    final Map<dynamic, dynamic> paramMap = params is Map
        ? params
        : <dynamic, dynamic>{};
    switch (method) {
      case 'runtime.output':
        _outputController.add(ScriptRuntimeOutputEntry.fromProtocol(paramMap));
      case 'runtime.diagnostic':
        _diagnosticController.add(
          ScriptRuntimeDiagnostic(
            level: _diagnosticLevelFromProtocol(
              paramMap['level']?.toString() ?? 'error',
            ),
            message: paramMap['message']?.toString() ?? 'Runtime diagnostic.',
            executionId: paramMap['executionId']?.toString(),
          ),
        );
      case 'runtime.executionStarted':
      case 'runtime.executionFinished':
        break;
      default:
        if (message.containsKey('id')) {
          _sendErrorResponse(message['id'], -32601, 'Unsupported method');
        }
    }
  }

  void _handleResponse(Map<String, dynamic> message) {
    final Object? id = message['id'];
    if (id is! int) {
      _addProtocolDiagnostic('Runtime response did not include an integer id.');
      return;
    }
    final Completer<Object?>? completer = _pendingRequests.remove(id);
    if (completer == null) {
      _addProtocolDiagnostic('Runtime response id did not match a request.');
      return;
    }
    if (message.containsKey('error')) {
      completer.completeError(
        ScriptRuntimeException(message['error'].toString()),
      );
      return;
    }
    completer.complete(message['result']);
  }

  void _sendErrorResponse(Object? id, int code, String message) {
    _channel.sink.add(
      jsonEncode(<String, Object?>{
        'jsonrpc': '2.0',
        'id': id,
        'error': <String, Object?>{'code': code, 'message': message},
      }),
    );
  }

  void _addProtocolDiagnostic(String message) {
    _diagnosticController.add(
      ScriptRuntimeDiagnostic(
        level: ScriptRuntimeDiagnosticLevel.error,
        message: message,
      ),
    );
  }

  ScriptRuntimeDiagnosticLevel _diagnosticLevelFromProtocol(String value) {
    switch (value) {
      case 'info':
        return ScriptRuntimeDiagnosticLevel.info;
      case 'warning':
        return ScriptRuntimeDiagnosticLevel.warning;
      case 'error':
      default:
        return ScriptRuntimeDiagnosticLevel.error;
    }
  }
}
