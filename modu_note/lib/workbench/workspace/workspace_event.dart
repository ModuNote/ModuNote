import 'package:modu_note/editor_core/domain/entities/ink_eraser_mode.dart';
import 'package:modu_note/editor_core/domain/entities/ink_tool.dart';
import 'package:modu_note/editor_core/session/ink_editor_controller.dart';
import 'package:modu_note/workbench/workspace/workspace_session_handle.dart';
import 'package:modu_note/workbench/workspace/workspace_session_seed.dart';

/// Base type for one explicit workspace host event.
sealed class WorkspaceEvent {
  /// Creates one workspace event.
  const WorkspaceEvent();
}

/// Requests startup of the default workspace session.
final class WorkspaceStarted extends WorkspaceEvent {
  /// Creates a startup event.
  const WorkspaceStarted({this.sessionSeed});

  /// Optional seed used to restore a specific note session.
  final WorkspaceSessionSeed? sessionSeed;
}

/// Requests replacement of the active workspace session.
final class WorkspaceSessionReplaced extends WorkspaceEvent {
  /// Creates a replacement event.
  const WorkspaceSessionReplaced({this.sessionHandle, this.sessionSeed})
    : assert(
        sessionHandle == null || sessionSeed == null,
        'Pass either a session handle or a session seed.',
      );

  /// Optional replacement handle. When omitted, the host creates a fresh one.
  final WorkspaceSessionHandle? sessionHandle;

  /// Optional restore seed used when the host creates the replacement handle.
  final WorkspaceSessionSeed? sessionSeed;
}

/// Requests shutdown of the active workspace session.
final class WorkspaceShutdownRequested extends WorkspaceEvent {
  /// Creates a shutdown event.
  const WorkspaceShutdownRequested();
}

/// Requests selection of a new editor tool.
final class WorkspaceToolSelected extends WorkspaceEvent {
  /// Creates a tool-selection event.
  const WorkspaceToolSelected({required this.tool});

  /// Tool to apply through the active controller.
  final InkTool tool;
}

/// Requests selection of a new eraser mode.
final class WorkspaceEraserModeSelected extends WorkspaceEvent {
  /// Creates an eraser-mode selection event.
  const WorkspaceEraserModeSelected({required this.mode});

  /// Eraser mode to apply through the active controller.
  final InkEraserMode mode;
}

/// Requests an undo operation through the active controller.
final class WorkspaceUndoRequested extends WorkspaceEvent {
  /// Creates an undo event.
  const WorkspaceUndoRequested();
}

/// Requests a redo operation through the active controller.
final class WorkspaceRedoRequested extends WorkspaceEvent {
  /// Creates a redo event.
  const WorkspaceRedoRequested();
}

/// Internal event emitted when the controller-backed shell snapshot changes.
final class WorkspaceShellSnapshotObserved extends WorkspaceEvent {
  /// Creates a shell-snapshot observation event.
  const WorkspaceShellSnapshotObserved({required this.shellSnapshot});

  /// Latest controller-backed shell snapshot.
  final InkEditorUiState shellSnapshot;
}
