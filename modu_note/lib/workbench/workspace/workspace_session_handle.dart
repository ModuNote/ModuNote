import 'package:modu_note/editor_core/infrastructure/runtime/ink_editor_event_runtime.dart';
import 'package:modu_note/editor_core/session/ink_editor_controller.dart';

/// Ownership classification for one workspace session handle.
enum WorkspaceSessionOwnership {
  /// Indicates that the workspace host owns the session resources.
  owned,

  /// Indicates that an external caller owns the session resources.
  borrowed,
}

/// Disposer callback invoked when an owned workspace session is released.
typedef WorkspaceSessionDisposer = void Function();

/// Typed handle that bundles the active controller, runtime, and ownership.
class WorkspaceSessionHandle {
  /// Creates an owned workspace session handle.
  factory WorkspaceSessionHandle.owned({
    required InkEditorController controller,
    required InkEditorEventRuntime eventRuntime,
    required WorkspaceSessionDisposer disposeCallback,
  }) {
    return WorkspaceSessionHandle._(
      controller: controller,
      eventRuntime: eventRuntime,
      ownership: WorkspaceSessionOwnership.owned,
      disposeCallback: disposeCallback,
    );
  }

  /// Creates a borrowed workspace session handle.
  factory WorkspaceSessionHandle.borrowed({
    required InkEditorController controller,
    required InkEditorEventRuntime eventRuntime,
  }) {
    return WorkspaceSessionHandle._(
      controller: controller,
      eventRuntime: eventRuntime,
      ownership: WorkspaceSessionOwnership.borrowed,
      disposeCallback: _noopDisposer,
    );
  }

  /// Creates a typed workspace session handle.
  const WorkspaceSessionHandle._({
    required this.controller,
    required this.eventRuntime,
    required this.ownership,
    required WorkspaceSessionDisposer disposeCallback,
  }) : _disposeCallback = disposeCallback;

  /// Active editor controller used by rendering, input, and shell commands.
  final InkEditorController controller;

  /// Runtime attached to the active editor session.
  final InkEditorEventRuntime eventRuntime;

  /// Ownership classification used by the workspace host.
  final WorkspaceSessionOwnership ownership;

  final WorkspaceSessionDisposer _disposeCallback;

  /// Returns whether the workspace host owns this session handle.
  bool get isOwnedByHost {
    return ownership == WorkspaceSessionOwnership.owned;
  }

  /// Disposes the handle only when it is host-owned.
  void disposeIfOwned() {
    if (!isOwnedByHost) {
      return;
    }
    _disposeCallback();
  }

  static void _noopDisposer() {}
}
