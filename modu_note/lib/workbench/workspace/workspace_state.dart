import 'package:modu_note/editor_core/domain/commands/ink_editor_command_result.dart';
import 'package:modu_note/editor_core/session/ink_editor_controller.dart';
import 'package:modu_note/workbench/workspace/workspace_session_handle.dart';

/// Lifecycle status exposed by the workspace host.
enum WorkspaceLifecycleStatus {
  /// No startup event has been processed yet.
  initial,

  /// A workspace session is being created or replaced.
  initializing,

  /// A workspace session is active and ready for interaction.
  ready,

  /// Workspace startup or replacement failed.
  failure,

  /// The workspace host has been explicitly shut down.
  shutdown,
}

/// Typed failure or rejection snapshot exposed by the workspace host.
class WorkspaceFailureSnapshot {
  /// Creates a typed failure or rejection snapshot.
  const WorkspaceFailureSnapshot({
    required this.operation,
    required this.sequence,
    this.message,
    this.rejectionReason,
  });

  /// Operation that produced the failure.
  final String operation;

  /// Monotonic sequence used by listener surfaces.
  final int sequence;

  /// Optional human-readable detail.
  final String? message;

  /// Optional controller-side rejection reason.
  final EditorCommandRejectionReason? rejectionReason;

  @override
  bool operator ==(Object other) {
    return other is WorkspaceFailureSnapshot &&
        other.operation == operation &&
        other.sequence == sequence &&
        other.message == message &&
        other.rejectionReason == rejectionReason;
  }

  @override
  int get hashCode {
    return Object.hash(operation, sequence, message, rejectionReason);
  }
}

/// Immutable workspace host state consumed by the workbench UI.
class WorkspaceState {
  /// Creates immutable workspace host state.
  const WorkspaceState({
    required this.lifecycleStatus,
    required this.activeSessionHandle,
    required this.shellSnapshot,
    required this.failureSnapshot,
  });

  /// Creates the initial empty workspace state.
  const WorkspaceState.initial()
    : lifecycleStatus = WorkspaceLifecycleStatus.initial,
      activeSessionHandle = null,
      shellSnapshot = null,
      failureSnapshot = null;

  /// Current lifecycle status.
  final WorkspaceLifecycleStatus lifecycleStatus;

  /// Current active workspace session handle, when available.
  final WorkspaceSessionHandle? activeSessionHandle;

  /// Low-frequency shell snapshot mirrored from the active controller.
  final InkEditorUiState? shellSnapshot;

  /// Latest typed failure or rejection snapshot.
  final WorkspaceFailureSnapshot? failureSnapshot;

  /// Returns whether the workspace has an active ready session.
  bool get isReady {
    return lifecycleStatus == WorkspaceLifecycleStatus.ready &&
        activeSessionHandle != null &&
        shellSnapshot != null;
  }

  /// Creates a modified copy of the workspace state.
  WorkspaceState copyWith({
    WorkspaceLifecycleStatus? lifecycleStatus,
    WorkspaceSessionHandle? activeSessionHandle,
    bool clearActiveSessionHandle = false,
    InkEditorUiState? shellSnapshot,
    bool clearShellSnapshot = false,
    WorkspaceFailureSnapshot? failureSnapshot,
    bool clearFailureSnapshot = false,
  }) {
    return WorkspaceState(
      lifecycleStatus: lifecycleStatus ?? this.lifecycleStatus,
      activeSessionHandle: clearActiveSessionHandle
          ? null
          : activeSessionHandle ?? this.activeSessionHandle,
      shellSnapshot: clearShellSnapshot
          ? null
          : shellSnapshot ?? this.shellSnapshot,
      failureSnapshot: clearFailureSnapshot
          ? null
          : failureSnapshot ?? this.failureSnapshot,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is WorkspaceState &&
        other.lifecycleStatus == lifecycleStatus &&
        other.activeSessionHandle == activeSessionHandle &&
        other.shellSnapshot == shellSnapshot &&
        other.failureSnapshot == failureSnapshot;
  }

  @override
  int get hashCode {
    return Object.hash(
      lifecycleStatus,
      activeSessionHandle,
      shellSnapshot,
      failureSnapshot,
    );
  }
}
