import 'dart:async';

import 'package:modu_note/workbench/runtime/script_runtime_models.dart';
import 'package:stream_channel/stream_channel.dart';

/// Message transport used by JSON-RPC runtime clients.
abstract interface class RuntimeTransport {
  /// Full-duplex string channel for JSON-RPC documents.
  StreamChannel<String> get channel;

  /// Host diagnostics that are not part of the JSON-RPC control protocol.
  Stream<ScriptRuntimeDiagnostic> get diagnostics;

  /// Closes transport resources.
  Future<void> close();
}

/// In-memory runtime transport used by tests.
class InMemoryRuntimeTransport implements RuntimeTransport {
  /// Creates an in-memory runtime transport.
  InMemoryRuntimeTransport({
    StreamController<String>? incomingController,
    StreamController<String>? outgoingController,
    StreamController<ScriptRuntimeDiagnostic>? diagnosticController,
  }) : _incomingController =
           incomingController ?? StreamController<String>.broadcast(),
       _outgoingController = outgoingController ?? StreamController<String>(),
       _diagnosticController =
           diagnosticController ??
           StreamController<ScriptRuntimeDiagnostic>.broadcast();

  final StreamController<String> _incomingController;
  final StreamController<String> _outgoingController;
  final StreamController<ScriptRuntimeDiagnostic> _diagnosticController;

  /// Messages written by the client.
  Stream<String> get outgoingMessages {
    return _outgoingController.stream;
  }

  /// Adds one incoming JSON-RPC document.
  void addIncoming(String message) {
    _incomingController.add(message);
  }

  /// Adds one transport diagnostic.
  void addDiagnostic(ScriptRuntimeDiagnostic diagnostic) {
    _diagnosticController.add(diagnostic);
  }

  @override
  StreamChannel<String> get channel {
    return StreamChannel<String>(
      _incomingController.stream,
      _outgoingController.sink,
    );
  }

  @override
  Stream<ScriptRuntimeDiagnostic> get diagnostics {
    return _diagnosticController.stream;
  }

  @override
  Future<void> close() async {
    unawaited(_incomingController.close());
    unawaited(_outgoingController.close());
    unawaited(_diagnosticController.close());
  }
}
