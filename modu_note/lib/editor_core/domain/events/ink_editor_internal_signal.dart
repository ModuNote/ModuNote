/// Internal non-serializable signal types emitted on the hot editor path.
enum InkEditorInternalSignalType {
  /// Signals that an active stroke has started or advanced.
  activeStrokeUpdated,

  /// Signals that the active stroke buffer was cleared.
  activeStrokeCleared,
}

/// Internal signal emitted for low-overhead editor coordination.
class InkEditorInternalSignal {
  /// Creates an internal editor signal.
  const InkEditorInternalSignal({
    required this.type,
    required this.pointerId,
    required this.activePointCount,
  });

  /// Signal category used by the core controller.
  final InkEditorInternalSignalType type;

  /// Pointer identifier associated with the signal.
  final int pointerId;

  /// Number of buffered points after the signal was emitted.
  final int activePointCount;
}
