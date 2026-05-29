import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:modu_note/workbench/runtime/script_runtime_event.dart';
import 'package:modu_note/workbench/runtime/script_runtime_models.dart';
import 'package:modu_note/workbench/runtime/script_runtime_service.dart';
import 'package:modu_note/workbench/runtime/script_runtime_state.dart';

/// Bloc that owns workbench script runtime state.
class ScriptRuntimeBloc extends Bloc<ScriptRuntimeEvent, ScriptRuntimeState> {
  /// Creates a script runtime bloc.
  ScriptRuntimeBloc({required ScriptRuntimeService runtimeService})
    : _runtimeService = runtimeService,
      super(const ScriptRuntimeState.initial()) {
    on<ScriptRuntimeLanguageSelected>(_onLanguageSelected);
    on<ScriptRuntimeExecutionRequested>(_onExecutionRequested);
    on<ScriptRuntimeCancelRequested>(_onCancelRequested);
    on<ScriptRuntimeOutputObserved>(_onOutputObserved);
    on<ScriptRuntimeDiagnosticObserved>(_onDiagnosticObserved);
    on<ScriptRuntimeDisposeRequested>(_onDisposeRequested);
  }

  final ScriptRuntimeService _runtimeService;
  final List<StreamSubscription<Object>> _subscriptions =
      <StreamSubscription<Object>>[];

  Future<void> _onLanguageSelected(
    ScriptRuntimeLanguageSelected event,
    Emitter<ScriptRuntimeState> emit,
  ) async {
    if (state.isRunning) {
      return;
    }
    _replaceRuntimeSubscriptions(event.language);
    emit(
      state.copyWith(
        selectedLanguage: event.language,
        status: ScriptRuntimeStatus.idle,
        clearMessage: true,
      ),
    );
  }

  Future<void> _onExecutionRequested(
    ScriptRuntimeExecutionRequested event,
    Emitter<ScriptRuntimeState> emit,
  ) async {
    if (state.isRunning) {
      return;
    }
    final String code = event.code.trim();
    if (code.isEmpty) {
      emit(
        state.copyWith(
          status: ScriptRuntimeStatus.failed,
          message: 'Enter code before running the runtime.',
        ),
      );
      return;
    }
    _replaceRuntimeSubscriptions(state.selectedLanguage);
    emit(
      state.copyWith(
        status: ScriptRuntimeStatus.starting,
        clearActiveExecutionId: true,
        clearMessage: true,
      ),
    );
    try {
      final ScriptRuntimeExecutionRequest request = _runtimeService
          .createExecutionRequest(language: state.selectedLanguage, code: code);
      emit(
        state.copyWith(
          status: ScriptRuntimeStatus.running,
          activeExecutionId: request.executionId,
        ),
      );
      final ScriptRuntimeExecutionResult result = await _runtimeService
          .executeRequest(request);
      final List<ScriptRuntimeOutputEntry> nextOutputs =
          <ScriptRuntimeOutputEntry>[
            ...state.outputs,
            if (result.result != null && result.result!.isNotEmpty)
              ScriptRuntimeOutputEntry(
                type: ScriptRuntimeOutputType.result,
                message: result.result!,
                executionId: result.executionId,
              ),
          ];
      emit(
        state.copyWith(
          status: ScriptRuntimeStatus.ready,
          outputs: nextOutputs,
          activeExecutionId: result.executionId,
          clearActiveExecutionId: true,
          clearMessage: true,
        ),
      );
    } on TimeoutException {
      emit(
        state.copyWith(
          status: ScriptRuntimeStatus.timedOut,
          message: 'Runtime execution timed out.',
          clearActiveExecutionId: true,
        ),
      );
    } catch (error) {
      emit(
        state.copyWith(
          status: ScriptRuntimeStatus.failed,
          message: error.toString(),
          clearActiveExecutionId: true,
        ),
      );
    }
  }

  Future<void> _onCancelRequested(
    ScriptRuntimeCancelRequested event,
    Emitter<ScriptRuntimeState> emit,
  ) async {
    final String? executionId = state.activeExecutionId;
    if (executionId != null) {
      await _runtimeService.cancel(
        language: state.selectedLanguage,
        executionId: executionId,
      );
    }
    emit(
      state.copyWith(
        status: ScriptRuntimeStatus.cancelled,
        clearActiveExecutionId: true,
      ),
    );
  }

  Future<void> _onOutputObserved(
    ScriptRuntimeOutputObserved event,
    Emitter<ScriptRuntimeState> emit,
  ) async {
    emit(
      state.copyWith(
        outputs: <ScriptRuntimeOutputEntry>[...state.outputs, event.output],
      ),
    );
  }

  Future<void> _onDiagnosticObserved(
    ScriptRuntimeDiagnosticObserved event,
    Emitter<ScriptRuntimeState> emit,
  ) async {
    final ScriptRuntimeOutputEntry output = event.diagnostic.toOutputEntry(
      fallbackExecutionId: state.activeExecutionId ?? '',
    );
    emit(
      state.copyWith(
        outputs: <ScriptRuntimeOutputEntry>[...state.outputs, output],
        message: event.diagnostic.message,
      ),
    );
  }

  Future<void> _onDisposeRequested(
    ScriptRuntimeDisposeRequested event,
    Emitter<ScriptRuntimeState> emit,
  ) async {
    await _runtimeService.dispose();
    emit(
      state.copyWith(
        status: ScriptRuntimeStatus.disposed,
        clearActiveExecutionId: true,
      ),
    );
  }

  @override
  Future<void> close() async {
    for (final StreamSubscription<Object> subscription in _subscriptions) {
      await subscription.cancel();
    }
    await _runtimeService.dispose();
    await super.close();
  }

  void _replaceRuntimeSubscriptions(ScriptRuntimeLanguage language) {
    for (final StreamSubscription<Object> subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _subscriptions
      ..clear()
      ..add(
        _runtimeService.outputsFor(language).listen((
          ScriptRuntimeOutputEntry output,
        ) {
          add(ScriptRuntimeOutputObserved(output: output));
        }),
      )
      ..add(
        _runtimeService.diagnosticsFor(language).listen((
          ScriptRuntimeDiagnostic diagnostic,
        ) {
          add(ScriptRuntimeDiagnosticObserved(diagnostic: diagnostic));
        }),
      );
  }
}
