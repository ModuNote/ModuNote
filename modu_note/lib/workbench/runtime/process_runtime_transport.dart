import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:modu_note/workbench/runtime/runtime_transport.dart';
import 'package:modu_note/workbench/runtime/script_runtime_models.dart';
import 'package:stream_channel/stream_channel.dart';

/// Starts local runtime processes for desktop host adapters.
typedef RuntimeProcessStarter =
    Future<Process> Function(
      String executable,
      List<String> arguments, {
      String? workingDirectory,
      Map<String, String>? environment,
    });

/// Default process starter backed by `dart:io`.
Future<Process> startLocalRuntimeProcess(
  String executable,
  List<String> arguments, {
  String? workingDirectory,
  Map<String, String>? environment,
}) {
  return Process.start(
    executable,
    arguments,
    workingDirectory: workingDirectory,
    environment: environment,
  );
}

/// Runtime transport backed by a desktop subprocess.
class ProcessRuntimeTransport implements RuntimeTransport {
  ProcessRuntimeTransport._({
    required Process process,
    required StreamController<String> outgoingController,
    required StreamController<ScriptRuntimeDiagnostic> diagnosticController,
  }) : _process = process,
       _outgoingController = outgoingController,
       _diagnosticController = diagnosticController {
    _stdoutStream = _process.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .asBroadcastStream();
    _stderrSubscription = _process.stderr
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((String line) {
          _diagnosticController.add(
            ScriptRuntimeDiagnostic(
              level: ScriptRuntimeDiagnosticLevel.error,
              message: _redactDiagnostic(line),
            ),
          );
        });
    _outgoingSubscription = _outgoingController.stream.listen((String message) {
      _process.stdin.writeln(message);
    });
  }

  final Process _process;
  final StreamController<String> _outgoingController;
  final StreamController<ScriptRuntimeDiagnostic> _diagnosticController;
  late final Stream<String> _stdoutStream;
  late final StreamSubscription<String> _stderrSubscription;
  late final StreamSubscription<String> _outgoingSubscription;
  bool _isClosed = false;

  /// Creates and starts a process-backed runtime transport.
  static Future<ProcessRuntimeTransport> start({
    required String executable,
    required List<String> arguments,
    required String workingDirectory,
    required Map<String, String> environment,
    RuntimeProcessStarter processStarter = startLocalRuntimeProcess,
  }) async {
    final Process process;
    try {
      process = await processStarter(
        executable,
        arguments,
        workingDirectory: workingDirectory,
        environment: environment,
      );
    } on ProcessException catch (error) {
      throw ScriptRuntimeException(
        'Unable to start runtime executable "$executable": ${_redactDiagnostic(error.message)}',
      );
    }
    return ProcessRuntimeTransport._(
      process: process,
      outgoingController: StreamController<String>(),
      diagnosticController:
          StreamController<ScriptRuntimeDiagnostic>.broadcast(),
    );
  }

  @override
  StreamChannel<String> get channel {
    return StreamChannel<String>(_stdoutStream, _outgoingController.sink);
  }

  @override
  Stream<ScriptRuntimeDiagnostic> get diagnostics {
    return _diagnosticController.stream;
  }

  @override
  Future<void> close() async {
    if (_isClosed) {
      return;
    }
    _isClosed = true;
    await _outgoingSubscription.cancel();
    await _stderrSubscription.cancel();
    await _outgoingController.close();
    if (!_process.kill()) {
      _process.stdin.close();
    }
    await _diagnosticController.close();
  }

  static String _redactDiagnostic(String message) {
    return message.replaceAll(
      RegExp(r'OPENAI_API_KEY=[^\s]+'),
      'OPENAI_API_KEY=<redacted>',
    );
  }
}
