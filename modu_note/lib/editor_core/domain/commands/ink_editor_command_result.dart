import 'package:modu_note/editor_core/domain/commands/ink_editor_command.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_internal_signal.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_public_event.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_realtime_event.dart';

/// Status returned from one editor command entry point.
enum EditorCommandStatus {
  /// The command changed editor state or emitted an observable event.
  applied,

  /// The command was a valid no-op.
  ignored,

  /// The command was rejected before any durable mutation occurred.
  rejected,
}

/// Backward-compatible alias for the ink-specific command status.
typedef InkEditorCommandStatus = EditorCommandStatus;

/// Typed rejection reason surfaced by one editor command.
enum EditorCommandRejectionReason {
  /// The input kind or source is unsupported for the requested action.
  unsupportedInput,

  /// The requested tool cannot perform the action.
  unsupportedTool,

  /// Another stroke is already active for the editor session.
  activeStrokeInProgress,

  /// A referenced page could not be found.
  pageNotFound,

  /// A referenced stroke or object could not be found.
  objectNotFound,

  /// The action would leave the document without a required page.
  cannotDeleteLastPage,

  /// The requested page order or index is invalid.
  invalidPageOrder,

  /// The requested preset identifier is invalid.
  invalidPreset,

  /// The PDF attachment request is invalid.
  invalidPdfAttachment,

  /// The command carried stale revision information.
  staleRevision,

  /// The authoritative event was already applied.
  duplicateAuthoritativeEvent,

  /// The authoritative event shape or type is unsupported.
  unsupportedAuthoritativeEvent,

  /// Another transactional mutation is already in flight.
  busy,

  /// The editor session is closing and rejects new work.
  closed,

  /// The editor session has already been disposed.
  disposed,

  /// The authoritative or restored payload uses an unsupported schema.
  invalidSchemaVersion,

  /// The authoritative payload targeted the wrong session.
  wrongSession,

  /// The authoritative payload targeted the wrong document.
  wrongDocument,

  /// The action requires a non-empty selection.
  emptySelection,
}

/// Backward-compatible alias for the ink-specific rejection reason.
typedef InkEditorCommandRejectionReason = EditorCommandRejectionReason;

/// Root result contract returned from editor mutations.
abstract interface class EditorCommandResult {
  /// Overall command status.
  EditorCommandStatus get status;

  /// Rejection reason, when the command was rejected.
  EditorCommandRejectionReason? get rejectionReason;

  /// Optional human-readable detail for logging or tests.
  String? get message;

  /// Internal signals emitted while processing the command.
  List<InkEditorInternalSignal> get internalSignals;

  /// Public events emitted while processing the command.
  List<InkEditorPublicEvent> get publicEvents;

  /// Raw trace entries emitted while processing the command.
  List<InkEditorRealtimeEvent> get rawTraces;

  /// Provenance tags attached to the completed update.
  Set<EditorUpdateTag> get updateTags;

  /// Structured diagnostics emitted for rejected or failed work.
  List<EditorDiagnosticRecord> get diagnostics;
}

/// Ink-specific result returned from a controller mutation entry point.
class InkEditorCommandResult implements EditorCommandResult {
  /// Creates an applied command result.
  InkEditorCommandResult.applied({
    required List<InkEditorInternalSignal> internalSignals,
    required List<InkEditorPublicEvent> publicEvents,
    required List<InkEditorRealtimeEvent> rawTraces,
    Set<EditorUpdateTag> updateTags = const <EditorUpdateTag>{},
    List<EditorDiagnosticRecord> diagnostics = const <EditorDiagnosticRecord>[],
    this.message,
  }) : status = EditorCommandStatus.applied,
       rejectionReason = null,
       internalSignals = List<InkEditorInternalSignal>.unmodifiable(
         internalSignals,
       ),
       publicEvents = List<InkEditorPublicEvent>.unmodifiable(publicEvents),
       rawTraces = List<InkEditorRealtimeEvent>.unmodifiable(rawTraces),
       updateTags = Set<EditorUpdateTag>.unmodifiable(updateTags),
       diagnostics = List<EditorDiagnosticRecord>.unmodifiable(diagnostics);

  /// Creates an ignored command result.
  InkEditorCommandResult.ignored({
    this.message,
    List<InkEditorInternalSignal> internalSignals =
        const <InkEditorInternalSignal>[],
    List<InkEditorPublicEvent> publicEvents = const <InkEditorPublicEvent>[],
    List<InkEditorRealtimeEvent> rawTraces = const <InkEditorRealtimeEvent>[],
    Set<EditorUpdateTag> updateTags = const <EditorUpdateTag>{},
    List<EditorDiagnosticRecord> diagnostics = const <EditorDiagnosticRecord>[],
  }) : status = EditorCommandStatus.ignored,
       rejectionReason = null,
       internalSignals = List<InkEditorInternalSignal>.unmodifiable(
         internalSignals,
       ),
       publicEvents = List<InkEditorPublicEvent>.unmodifiable(publicEvents),
       rawTraces = List<InkEditorRealtimeEvent>.unmodifiable(rawTraces),
       updateTags = Set<EditorUpdateTag>.unmodifiable(updateTags),
       diagnostics = List<EditorDiagnosticRecord>.unmodifiable(diagnostics);

  /// Creates a rejected command result.
  InkEditorCommandResult.rejected({
    required this.rejectionReason,
    this.message,
    List<InkEditorInternalSignal> internalSignals =
        const <InkEditorInternalSignal>[],
    List<InkEditorPublicEvent> publicEvents = const <InkEditorPublicEvent>[],
    List<InkEditorRealtimeEvent> rawTraces = const <InkEditorRealtimeEvent>[],
    Set<EditorUpdateTag> updateTags = const <EditorUpdateTag>{},
    List<EditorDiagnosticRecord> diagnostics = const <EditorDiagnosticRecord>[],
  }) : status = EditorCommandStatus.rejected,
       internalSignals = List<InkEditorInternalSignal>.unmodifiable(
         internalSignals,
       ),
       publicEvents = List<InkEditorPublicEvent>.unmodifiable(publicEvents),
       rawTraces = List<InkEditorRealtimeEvent>.unmodifiable(rawTraces),
       updateTags = Set<EditorUpdateTag>.unmodifiable(updateTags),
       diagnostics = List<EditorDiagnosticRecord>.unmodifiable(diagnostics);

  /// Overall command status.
  @override
  final InkEditorCommandStatus status;

  /// Rejection reason, when the command was rejected.
  @override
  final InkEditorCommandRejectionReason? rejectionReason;

  /// Optional human-readable detail for logging or tests.
  @override
  final String? message;

  /// Internal signals emitted while processing the command.
  @override
  final List<InkEditorInternalSignal> internalSignals;

  /// Public events emitted while processing the command.
  @override
  final List<InkEditorPublicEvent> publicEvents;

  /// Raw trace entries emitted while processing the command.
  @override
  final List<InkEditorRealtimeEvent> rawTraces;

  /// Provenance tags attached to the completed update.
  @override
  final Set<EditorUpdateTag> updateTags;

  /// Structured diagnostics emitted for rejected or failed work.
  @override
  final List<EditorDiagnosticRecord> diagnostics;

  /// Whether the command applied a state change or emitted an event.
  bool get isApplied {
    return status == EditorCommandStatus.applied;
  }

  /// Whether the command was rejected.
  bool get isRejected {
    return status == EditorCommandStatus.rejected;
  }
}
