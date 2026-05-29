import 'package:modu_note/editor_core/domain/state/ink_editor_state.dart';

/// Execution lane used by one editor command.
enum EditorCommandLane {
  /// High-frequency preview or recorder work.
  realtime,

  /// One bounded transactional state mutation.
  transaction,

  /// Deferred slow-consumer work outside the hot path.
  deferred,
}

/// Provenance tag attached to one editor update.
enum EditorUpdateTag {
  /// The update pushed a new undo entry.
  historyPush,

  /// The update consumed an undo entry.
  historyUndo,

  /// The update consumed a redo entry.
  historyRedo,

  /// The update originated from a restored document payload.
  restore,

  /// The update originated from authoritative replay.
  authoritativeReplay,

  /// The update ran across a bounded batch boundary.
  batch,

  /// The update only changed session-local projections.
  sessionProjection,

  /// The update touched the realtime interaction path.
  interactionPreview,
}

/// Structured diagnostic emitted for rejected or failed editor work.
class EditorDiagnosticRecord {
  /// Creates one structured diagnostic record.
  const EditorDiagnosticRecord({
    required this.sessionId,
    required this.documentId,
    required this.commandName,
    required this.message,
    required this.revision,
    this.eventId,
    this.rejectionCode,
  });

  /// Session identifier that produced the diagnostic.
  final String sessionId;

  /// Document identifier associated with the diagnostic.
  final String documentId;

  /// Command or ingress label associated with the diagnostic.
  final String commandName;

  /// Human-readable diagnostic detail.
  final String message;

  /// Document revision visible when the diagnostic was recorded.
  final int revision;

  /// Optional authoritative event identifier associated with the failure.
  final String? eventId;

  /// Optional stable rejection code associated with the failure.
  final String? rejectionCode;
}

/// Root command contract used by controller-owned mutation entry points.
abstract interface class EditorCommand {
  /// Stable command name used for diagnostics and tests.
  String get commandName;

  /// Execution lane used by this command.
  EditorCommandLane get lane;

  /// Provenance tags attached to the resulting update.
  Set<EditorUpdateTag> get updateTags;
}

/// Immutable ink-specific command description.
class InkEditorCommand implements EditorCommand {
  /// Creates one immutable command description.
  InkEditorCommand({
    required this.commandName,
    required this.lane,
    Set<EditorUpdateTag> updateTags = const <EditorUpdateTag>{},
  }) : updateTags = Set<EditorUpdateTag>.unmodifiable(updateTags);

  @override
  final String commandName;

  @override
  final EditorCommandLane lane;

  @override
  final Set<EditorUpdateTag> updateTags;
}

/// Mutable transform context used before one command commits.
class EditorTransformContext {
  /// Creates one transform context.
  EditorTransformContext({
    required this.command,
    required this.state,
    required this.ledger,
    Map<String, Object?> metadata = const <String, Object?>{},
  }) : metadata = Map<String, Object?>.unmodifiable(metadata);

  /// Command currently being transformed.
  final EditorCommand command;

  /// Opaque per-command metadata exposed to transforms.
  final Map<String, Object?> metadata;

  /// Current pending editor state.
  InkEditorState state;

  /// Current pending commit ledger.
  InkEditorCommitLedger ledger;
}

/// Root transform contract applied before post-commit runtime delivery.
abstract interface class EditorTransform {
  /// Stable transform name used for ordering and diagnostics.
  String get transformName;

  /// Higher values run before lower values.
  int get priority;

  /// Applies derived state updates to the pending transaction.
  void apply(EditorTransformContext context);
}
