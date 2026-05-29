import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/workbench/runtime/runtime_host.dart';
import 'package:modu_note/workbench/runtime/script_runtime_bloc.dart';
import 'package:modu_note/workbench/runtime/script_runtime_event.dart';
import 'package:modu_note/workbench/runtime/script_runtime_models.dart';
import 'package:modu_note/workbench/runtime/script_runtime_service.dart';

/// Verifies runtime bloc lifecycle behavior.
void main() {
  test('routes execution output and result into state', () async {
    final _ControllableRuntimeHost host = _ControllableRuntimeHost(
      language: ScriptRuntimeLanguage.python,
    );
    final ScriptRuntimeBloc bloc = _createBloc(host);
    addTearDown(bloc.close);

    bloc.add(const ScriptRuntimeExecutionRequested(code: 'print("ok")'));
    await _drainQueue();

    expect(bloc.state.status, ScriptRuntimeStatus.ready);
    expect(
      bloc.state.outputs.map((ScriptRuntimeOutputEntry entry) {
        return entry.message;
      }),
      containsAll(<String>['hello\n', 'done']),
    );
  });

  test('reports timeout failures with redacted diagnostics', () async {
    final _ControllableRuntimeHost host = _ControllableRuntimeHost(
      language: ScriptRuntimeLanguage.python,
      shouldTimeout: true,
    );
    final ScriptRuntimeBloc bloc = _createBloc(host);
    addTearDown(bloc.close);

    bloc.add(const ScriptRuntimeExecutionRequested(code: 'while True: pass'));
    await _drainQueue();

    expect(bloc.state.status, ScriptRuntimeStatus.timedOut);
    expect(bloc.state.message, contains('timed out'));
  });

  test('cancels an active execution', () async {
    final _ControllableRuntimeHost host = _ControllableRuntimeHost(
      language: ScriptRuntimeLanguage.python,
      completeManually: true,
    );
    final ScriptRuntimeBloc bloc = _createBloc(host);
    addTearDown(bloc.close);

    bloc.add(const ScriptRuntimeExecutionRequested(code: 'input()'));
    await _drainQueue();
    bloc.add(const ScriptRuntimeCancelRequested());
    await _drainQueue();

    expect(host.cancelledExecutionId, 'execution-1');
    expect(bloc.state.status, ScriptRuntimeStatus.cancelled);
    host.completeManualExecution();
  });
}

ScriptRuntimeBloc _createBloc(_ControllableRuntimeHost host) {
  return ScriptRuntimeBloc(
    runtimeService: ScriptRuntimeService(
      hostRegistry: RuntimeHostRegistry(
        hosts: <ScriptRuntimeLanguage, ScriptRuntimeHost>{host.language: host},
      ),
      workspaceRoot: '/workspace',
      executionIdFactory: () {
        return 'execution-1';
      },
      timeout: const Duration(milliseconds: 1),
    ),
  );
}

Future<void> _drainQueue() async {
  for (int index = 0; index < 8; index += 1) {
    await Future<void>.delayed(Duration.zero);
  }
}

class _ControllableRuntimeHost implements ScriptRuntimeHost {
  _ControllableRuntimeHost({
    required this.language,
    this.shouldTimeout = false,
    this.completeManually = false,
  });

  @override
  final ScriptRuntimeLanguage language;

  final bool shouldTimeout;
  final bool completeManually;
  final StreamController<ScriptRuntimeOutputEntry> _outputs =
      StreamController<ScriptRuntimeOutputEntry>.broadcast();
  final StreamController<ScriptRuntimeDiagnostic> _diagnostics =
      StreamController<ScriptRuntimeDiagnostic>.broadcast();
  Completer<ScriptRuntimeExecutionResult>? _manualCompleter;

  @override
  bool isStarted = false;

  String? cancelledExecutionId;

  @override
  Stream<ScriptRuntimeOutputEntry> get outputs {
    return _outputs.stream;
  }

  @override
  Stream<ScriptRuntimeDiagnostic> get diagnostics {
    return _diagnostics.stream;
  }

  @override
  Future<void> start({
    required String workingDirectory,
    required Map<String, String> environment,
  }) async {
    isStarted = true;
  }

  @override
  Future<ScriptRuntimeExecutionResult> execute(
    ScriptRuntimeExecutionRequest request,
  ) {
    if (shouldTimeout) {
      throw TimeoutException('OPENAI_API_KEY=<redacted> timed out');
    }
    _outputs.add(
      ScriptRuntimeOutputEntry(
        type: ScriptRuntimeOutputType.stdout,
        message: 'hello\n',
        executionId: request.executionId,
      ),
    );
    if (completeManually) {
      _manualCompleter = Completer<ScriptRuntimeExecutionResult>();
      return _manualCompleter!.future;
    }
    return Future<ScriptRuntimeExecutionResult>.value(
      ScriptRuntimeExecutionResult(
        executionId: request.executionId,
        exitCode: 0,
        duration: Duration.zero,
        result: 'done',
      ),
    );
  }

  void completeManualExecution() {
    _manualCompleter?.complete(
      const ScriptRuntimeExecutionResult(
        executionId: 'execution-1',
        exitCode: 0,
        duration: Duration.zero,
      ),
    );
  }

  @override
  Future<void> cancel(String executionId) async {
    cancelledExecutionId = executionId;
  }

  @override
  Future<void> dispose() async {
    await _outputs.close();
    await _diagnostics.close();
  }
}
