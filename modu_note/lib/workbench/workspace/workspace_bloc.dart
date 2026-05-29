import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:modu_note/editor_core/domain/commands/ink_editor_command_result.dart';
import 'package:modu_note/editor_core/domain/entities/ink_eraser_mode.dart';
import 'package:modu_note/editor_core/domain/entities/ink_tool.dart';
import 'package:modu_note/editor_core/session/ink_editor_controller.dart';
import 'package:modu_note/workbench/workspace/workspace_event.dart';
import 'package:modu_note/workbench/workspace/workspace_session_factory.dart';
import 'package:modu_note/workbench/workspace/workspace_session_handle.dart';
import 'package:modu_note/workbench/workspace/workspace_session_seed.dart';
import 'package:modu_note/workbench/workspace/workspace_state.dart';

/// Workspace lifecycle and shell orchestration host built on `flutter_bloc`.
///
/// Maintainer warning: do not route canvas pointer samples, preview geometry,
/// active stroke buffers, or render-path data through this bloc. Those remain
/// owned by `InkEditorController` and the input pipeline.
class WorkspaceBloc extends Bloc<WorkspaceEvent, WorkspaceState> {
  /// Creates the workspace host bloc.
  WorkspaceBloc({
    required WorkspaceSessionFactory sessionFactory,
    WorkspaceSessionHandle? initialSessionHandle,
  }) : _sessionFactory = sessionFactory,
       _initialSessionHandle = initialSessionHandle,
       super(const WorkspaceState.initial()) {
    on<WorkspaceStarted>(_onStarted);
    on<WorkspaceSessionReplaced>(_onSessionReplaced);
    on<WorkspaceShutdownRequested>(_onShutdownRequested);
    on<WorkspaceToolSelected>(_onToolSelected);
    on<WorkspaceEraserModeSelected>(_onEraserModeSelected);
    on<WorkspaceUndoRequested>(_onUndoRequested);
    on<WorkspaceRedoRequested>(_onRedoRequested);
    on<WorkspaceShellSnapshotObserved>(_onShellSnapshotObserved);
  }

  final WorkspaceSessionFactory _sessionFactory;
  WorkspaceSessionHandle? _initialSessionHandle;
  WorkspaceSessionSeed? _lastRequestedStartupSeed;
  VoidCallback? _detachShellSnapshotListener;
  int _failureSequence = 0;

  /// Current active workspace session handle.
  WorkspaceSessionHandle? get activeSessionHandle {
    return state.activeSessionHandle;
  }

  Future<void> _onStarted(
    WorkspaceStarted event,
    Emitter<WorkspaceState> emit,
  ) async {
    if (state.lifecycleStatus == WorkspaceLifecycleStatus.ready &&
        state.activeSessionHandle != null) {
      return;
    }
    final WorkspaceSessionSeed? effectiveSeed = _resolveStartupSeed(event);
    emit(
      state.copyWith(
        lifecycleStatus: WorkspaceLifecycleStatus.initializing,
        clearFailureSnapshot: true,
      ),
    );
    _lastRequestedStartupSeed = effectiveSeed;
    try {
      final WorkspaceSessionHandle nextHandle =
          _initialSessionHandle ?? _sessionFactory(seed: effectiveSeed);
      _initialSessionHandle = null;
      _activateSessionHandle(
        emit: emit,
        nextHandle: nextHandle,
        previousHandle: state.activeSessionHandle,
      );
    } catch (error, stackTrace) {
      debugPrintStack(
        stackTrace: stackTrace,
        label: 'Workspace startup failed: $error',
      );
      emit(
        state.copyWith(
          lifecycleStatus: WorkspaceLifecycleStatus.failure,
          clearActiveSessionHandle: true,
          clearShellSnapshot: true,
          failureSnapshot: _buildFailureSnapshot(
            operation: 'startup',
            message: error.toString(),
          ),
        ),
      );
    }
  }

  /// Resolves the seed used for one startup request, including retry recovery.
  WorkspaceSessionSeed? _resolveStartupSeed(WorkspaceStarted event) {
    if (event.sessionSeed != null) {
      return event.sessionSeed;
    }
    final bool isFailureRetry =
        state.lifecycleStatus == WorkspaceLifecycleStatus.failure &&
        state.activeSessionHandle == null;
    if (isFailureRetry) {
      return _lastRequestedStartupSeed;
    }
    return null;
  }

  Future<void> _onSessionReplaced(
    WorkspaceSessionReplaced event,
    Emitter<WorkspaceState> emit,
  ) async {
    emit(
      state.copyWith(
        lifecycleStatus: WorkspaceLifecycleStatus.initializing,
        clearFailureSnapshot: true,
      ),
    );
    try {
      final WorkspaceSessionHandle nextHandle =
          event.sessionHandle ?? _sessionFactory(seed: event.sessionSeed);
      _activateSessionHandle(
        emit: emit,
        nextHandle: nextHandle,
        previousHandle: state.activeSessionHandle,
      );
    } catch (error, stackTrace) {
      debugPrintStack(
        stackTrace: stackTrace,
        label: 'Workspace replacement failed: $error',
      );
      emit(
        state.copyWith(
          lifecycleStatus: state.activeSessionHandle == null
              ? WorkspaceLifecycleStatus.failure
              : WorkspaceLifecycleStatus.ready,
          failureSnapshot: _buildFailureSnapshot(
            operation: 'replace',
            message: error.toString(),
          ),
        ),
      );
    }
  }

  Future<void> _onShutdownRequested(
    WorkspaceShutdownRequested event,
    Emitter<WorkspaceState> emit,
  ) async {
    _deactivateShellSnapshotListener();
    state.activeSessionHandle?.disposeIfOwned();
    emit(
      state.copyWith(
        lifecycleStatus: WorkspaceLifecycleStatus.shutdown,
        clearActiveSessionHandle: true,
        clearShellSnapshot: true,
        clearFailureSnapshot: true,
      ),
    );
  }

  Future<void> _onToolSelected(
    WorkspaceToolSelected event,
    Emitter<WorkspaceState> emit,
  ) async {
    _applyControllerCommand(
      emit: emit,
      operation: 'tool.select',
      action: () {
        final InkEditorController controller =
            state.activeSessionHandle!.controller;
        final InkEditorCommandResult toolResult = controller.selectTool(
          event.tool,
        );
        if (toolResult.isRejected ||
            event.tool != InkTool.eraser ||
            controller.selectedEraserMode == InkEraserMode.stroke) {
          return toolResult;
        }
        return controller.setEraserMode(InkEraserMode.stroke);
      },
    );
  }

  Future<void> _onEraserModeSelected(
    WorkspaceEraserModeSelected event,
    Emitter<WorkspaceState> emit,
  ) async {
    _applyControllerCommand(
      emit: emit,
      operation: 'eraser.mode.set',
      action: () {
        return state.activeSessionHandle!.controller.setEraserMode(event.mode);
      },
    );
  }

  Future<void> _onUndoRequested(
    WorkspaceUndoRequested event,
    Emitter<WorkspaceState> emit,
  ) async {
    _applyControllerCommand(
      emit: emit,
      operation: 'history.undo',
      action: () {
        return state.activeSessionHandle!.controller.undo();
      },
    );
  }

  Future<void> _onRedoRequested(
    WorkspaceRedoRequested event,
    Emitter<WorkspaceState> emit,
  ) async {
    _applyControllerCommand(
      emit: emit,
      operation: 'history.redo',
      action: () {
        return state.activeSessionHandle!.controller.redo();
      },
    );
  }

  Future<void> _onShellSnapshotObserved(
    WorkspaceShellSnapshotObserved event,
    Emitter<WorkspaceState> emit,
  ) async {
    emit(
      state.copyWith(
        lifecycleStatus: state.activeSessionHandle == null
            ? state.lifecycleStatus
            : WorkspaceLifecycleStatus.ready,
        shellSnapshot: event.shellSnapshot,
        clearFailureSnapshot: true,
      ),
    );
  }

  /// Releases owned session resources before the bloc is closed.
  @override
  Future<void> close() async {
    _deactivateShellSnapshotListener();
    state.activeSessionHandle?.disposeIfOwned();
    await super.close();
  }

  void _activateSessionHandle({
    required Emitter<WorkspaceState> emit,
    required WorkspaceSessionHandle nextHandle,
    required WorkspaceSessionHandle? previousHandle,
  }) {
    _deactivateShellSnapshotListener();
    if (!identical(previousHandle, nextHandle)) {
      previousHandle?.disposeIfOwned();
    }
    _normalizeRestoredEraserMode(nextHandle.controller);
    final InkEditorUiState initialShellSnapshot =
        nextHandle.controller.uiStateListenable.value;
    _attachShellSnapshotListener(handle: nextHandle);
    emit(
      state.copyWith(
        lifecycleStatus: WorkspaceLifecycleStatus.ready,
        activeSessionHandle: nextHandle,
        shellSnapshot: initialShellSnapshot,
        clearFailureSnapshot: true,
      ),
    );
  }

  /// Keeps restored eraser sessions aligned with the whole-stroke UI policy.
  void _normalizeRestoredEraserMode(InkEditorController controller) {
    if (controller.selectedTool != InkTool.eraser ||
        controller.selectedEraserMode == InkEraserMode.stroke) {
      return;
    }
    controller.setEraserMode(InkEraserMode.stroke);
  }

  void _attachShellSnapshotListener({required WorkspaceSessionHandle handle}) {
    void listener() {
      if (isClosed) {
        return;
      }
      add(
        WorkspaceShellSnapshotObserved(
          shellSnapshot: handle.controller.uiStateListenable.value,
        ),
      );
    }

    handle.controller.uiStateListenable.addListener(listener);
    _detachShellSnapshotListener = () {
      handle.controller.uiStateListenable.removeListener(listener);
    };
  }

  void _deactivateShellSnapshotListener() {
    _detachShellSnapshotListener?.call();
    _detachShellSnapshotListener = null;
  }

  void _applyControllerCommand({
    required Emitter<WorkspaceState> emit,
    required String operation,
    required InkEditorCommandResult Function() action,
  }) {
    final WorkspaceSessionHandle? activeHandle = state.activeSessionHandle;
    if (activeHandle == null) {
      emit(
        state.copyWith(
          failureSnapshot: _buildFailureSnapshot(
            operation: operation,
            message: 'No active workspace session is available.',
          ),
        ),
      );
      return;
    }

    final InkEditorCommandResult result = action();
    if (result.isRejected) {
      emit(
        state.copyWith(
          failureSnapshot: _buildFailureSnapshot(
            operation: operation,
            message: result.message,
            rejectionReason: result.rejectionReason,
          ),
        ),
      );
      return;
    }

    if (state.failureSnapshot != null) {
      emit(state.copyWith(clearFailureSnapshot: true));
    }
  }

  WorkspaceFailureSnapshot _buildFailureSnapshot({
    required String operation,
    String? message,
    EditorCommandRejectionReason? rejectionReason,
  }) {
    _failureSequence += 1;
    return WorkspaceFailureSnapshot(
      operation: operation,
      sequence: _failureSequence,
      message: message,
      rejectionReason: rejectionReason,
    );
  }
}
