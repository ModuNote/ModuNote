/// Concrete realtime event categories emitted on the raw editor channel.
enum InkEditorRealtimeEventKind {
  /// Realtime input produced by pen or stylus movement.
  pen,
}

/// Lifecycle phase emitted for a realtime editor event.
enum InkEditorRealtimeEventPhase {
  /// The pointer sequence started.
  started,

  /// A sample was appended to the active stroke buffer.
  sampled,

  /// The pointer sequence ended cleanly.
  ended,

  /// The pointer sequence was canceled or discarded.
  cancelled,
}

/// Base realtime event emitted outside the default public event stream.
sealed class InkEditorRealtimeEvent {
  /// Creates a realtime event with metadata shared across input kinds.
  const InkEditorRealtimeEvent({
    required this.kind,
    required this.pointerId,
    required this.phase,
    required this.sampleIndex,
    required this.source,
    required this.timeOffset,
  });

  /// Concrete realtime event category.
  final InkEditorRealtimeEventKind kind;

  /// Pointer identifier associated with the realtime event.
  final int pointerId;

  /// Lifecycle phase for the realtime event.
  final InkEditorRealtimeEventPhase phase;

  /// Zero-based sample index for the active pointer sequence.
  final int sampleIndex;

  /// Source label describing where the input originated.
  final String source;

  /// Time elapsed since the beginning of the input sequence.
  final Duration timeOffset;
}

/// Realtime pen input event emitted on the raw editor channel.
final class InkEditorPenRealtimeEvent extends InkEditorRealtimeEvent {
  /// Creates a realtime pen event snapshot.
  const InkEditorPenRealtimeEvent({
    required super.pointerId,
    required super.phase,
    required super.sampleIndex,
    required super.source,
    required this.x,
    required this.y,
    required super.timeOffset,
    this.pressure,
    this.tilt,
    this.orientation,
  }) : super(kind: InkEditorRealtimeEventKind.pen);

  /// Logical horizontal coordinate in page space.
  final double x;

  /// Logical vertical coordinate in page space.
  final double y;

  /// Optional normalized pressure value from supported hardware.
  final double? pressure;

  /// Optional tilt value from supported hardware.
  final double? tilt;

  /// Optional orientation value from supported hardware.
  final double? orientation;
}
