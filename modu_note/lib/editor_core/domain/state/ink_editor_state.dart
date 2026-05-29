import 'dart:collection';

import 'package:modu_note/editor_core/domain/events/ink_editor_public_event.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_realtime_event.dart';
import 'package:modu_note/editor_core/domain/entities/ink_brush_style.dart';
import 'package:modu_note/editor_core/domain/entities/ink_eraser_mode.dart';
import 'package:modu_note/editor_core/infrastructure/persistence/ink_json.dart';
import 'package:modu_note/editor_core/domain/entities/ink_note_document.dart';
import 'package:modu_note/editor_core/domain/entities/ink_page.dart';
import 'package:modu_note/editor_core/domain/entities/ink_stroke_point.dart';
import 'package:modu_note/editor_core/domain/entities/ink_tool.dart';

/// Lifecycle phase owned by one editor session.
enum InkEditorLifecyclePhase {
  /// The session accepts new work.
  idle,

  /// The session is processing high-frequency preview work.
  realtime,

  /// The session is applying one transactional mutation.
  mutating,

  /// The session is dispatching post-commit runtime outputs.
  dispatching,

  /// The session is shutting down and rejecting new work.
  closing,

  /// The session has been disposed and rejects all work.
  disposed,
}

/// Broad root contract for one committed editor snapshot.
abstract interface class EditorState {
  /// Durable document partition for the current session.
  EditorDocumentState get document;

  /// Session-local editor context partition.
  EditorSessionState get session;

  /// Transient interaction partition for previews and gestures.
  EditorInteractionState get interaction;
}

/// Broad root contract for committed document state.
abstract interface class EditorDocumentState {
  /// Stable durable document identifier.
  String get documentId;

  /// Schema version carried by the serialized document.
  int get schemaVersion;
}

/// Broad root contract for session-local state.
abstract interface class EditorSessionState {
  /// Stable session identifier for this editor instance.
  String get sessionId;

  /// Currently focused page identifier.
  String get activePageId;
}

/// Broad root contract for transient interaction state.
abstract interface class EditorInteractionState {
  /// Whether the editor currently has an active preview interaction.
  bool get isDrawing;
}

/// Ink-specific committed editor snapshot.
class InkEditorState implements EditorState {
  /// Creates one committed ink editor snapshot.
  const InkEditorState({
    required this.document,
    required this.session,
    required this.interaction,
  });

  @override
  final InkDocumentState document;

  @override
  final InkSessionState session;

  @override
  final InkInteractionState interaction;

  /// Creates a modified committed state snapshot.
  InkEditorState copyWith({
    InkDocumentState? document,
    InkSessionState? session,
    InkInteractionState? interaction,
  }) {
    return InkEditorState(
      document: document ?? this.document,
      session: session ?? this.session,
      interaction: interaction ?? this.interaction,
    );
  }
}

/// Ink-specific durable document partition.
class InkDocumentState implements EditorDocumentState {
  /// Creates one immutable document partition.
  const InkDocumentState({required this.noteDocument});

  /// Durable note document snapshot.
  final InkNoteDocument noteDocument;

  @override
  String get documentId {
    return noteDocument.id;
  }

  @override
  int get schemaVersion {
    return noteDocument.schemaVersion;
  }

  /// Creates a modified document partition.
  InkDocumentState copyWith({InkNoteDocument? noteDocument}) {
    return InkDocumentState(noteDocument: noteDocument ?? this.noteDocument);
  }
}

/// Ink-specific session-local partition.
class InkSessionState implements EditorSessionState {
  /// Creates one immutable session partition.
  InkSessionState({
    required this.sessionId,
    required this.activePageId,
    required this.selectedTool,
    required this.selectedBrushStyle,
    required this.selectedEraserMode,
    Map<InkTool, InkBrushStyle> retainedBrushStyles =
        const <InkTool, InkBrushStyle>{},
    Set<String> selectedStrokeIds = const <String>{},
  }) : retainedBrushStyles = Map<InkTool, InkBrushStyle>.unmodifiable(
         retainedBrushStyles,
       ),
       selectedStrokeIds = Set<String>.unmodifiable(selectedStrokeIds);

  @override
  final String sessionId;

  @override
  final String activePageId;

  /// Currently selected durable tool mode.
  final InkTool selectedTool;

  /// Effective brush snapshot for the active stroke-capable tool.
  final InkBrushStyle selectedBrushStyle;

  /// Active eraser mode used by destructive tools.
  final InkEraserMode selectedEraserMode;

  /// Retained brush presets keyed by tool.
  final Map<InkTool, InkBrushStyle> retainedBrushStyles;

  /// Selected stroke identifiers on the active page.
  final Set<String> selectedStrokeIds;

  /// Creates a modified session partition.
  InkSessionState copyWith({
    String? sessionId,
    String? activePageId,
    InkTool? selectedTool,
    InkBrushStyle? selectedBrushStyle,
    InkEraserMode? selectedEraserMode,
    Map<InkTool, InkBrushStyle>? retainedBrushStyles,
    Set<String>? selectedStrokeIds,
  }) {
    return InkSessionState(
      sessionId: sessionId ?? this.sessionId,
      activePageId: activePageId ?? this.activePageId,
      selectedTool: selectedTool ?? this.selectedTool,
      selectedBrushStyle: selectedBrushStyle ?? this.selectedBrushStyle,
      selectedEraserMode: selectedEraserMode ?? this.selectedEraserMode,
      retainedBrushStyles: retainedBrushStyles ?? this.retainedBrushStyles,
      selectedStrokeIds: selectedStrokeIds ?? this.selectedStrokeIds,
    );
  }
}

/// Ink-specific transient interaction partition.
class InkInteractionState implements EditorInteractionState {
  /// Creates one immutable interaction partition.
  const InkInteractionState({this.activeStroke, this.realtimeCursor = 0});

  /// Active preview stroke, when one is in progress.
  final InkActiveStrokeSession? activeStroke;

  /// Last recorder cursor observed by the interaction partition.
  final int realtimeCursor;

  @override
  bool get isDrawing {
    return activeStroke != null;
  }

  /// Creates a modified interaction partition.
  InkInteractionState copyWith({
    InkActiveStrokeSession? activeStroke,
    bool clearActiveStroke = false,
    int? realtimeCursor,
  }) {
    return InkInteractionState(
      activeStroke: clearActiveStroke
          ? null
          : activeStroke ?? this.activeStroke,
      realtimeCursor: realtimeCursor ?? this.realtimeCursor,
    );
  }
}

/// Immutable active-stroke preview session used on the realtime lane.
class InkActiveStrokeSession {
  /// Creates one active-stroke preview session.
  InkActiveStrokeSession({
    required this.pointerId,
    required this.startTime,
    required this.brushStyle,
    required List<InkStrokePoint> points,
    this.emittedRawTraceCount = 0,
  }) : points = List<InkStrokePoint>.unmodifiable(points);

  /// Pointer identifier that owns the preview.
  final int pointerId;

  /// Pointer timestamp captured at the beginning of the preview.
  final Duration startTime;

  /// Brush snapshot used for preview rendering and stroke commit.
  final InkBrushStyle brushStyle;

  /// Preview points captured so far.
  final List<InkStrokePoint> points;

  /// Number of diagnostics raw traces already emitted for this preview.
  final int emittedRawTraceCount;

  /// Returns an updated preview with one point appended.
  InkActiveStrokeSession appendPoint(InkStrokePoint point) {
    return InkActiveStrokeSession(
      pointerId: pointerId,
      startTime: startTime,
      brushStyle: brushStyle,
      points: <InkStrokePoint>[...points, point],
      emittedRawTraceCount: emittedRawTraceCount,
    );
  }

  /// Returns an updated preview with a new emitted trace count.
  InkActiveStrokeSession copyWith({int? emittedRawTraceCount}) {
    return InkActiveStrokeSession(
      pointerId: pointerId,
      startTime: startTime,
      brushStyle: brushStyle,
      points: points,
      emittedRawTraceCount: emittedRawTraceCount ?? this.emittedRawTraceCount,
    );
  }
}

/// Broad root contract for commit-ledger state.
abstract interface class EditorCommitLedger {
  /// Durable revision exposed to callers and events.
  int get documentRevision;

  /// Whether undo data is available.
  bool get canUndo;

  /// Whether redo data is available.
  bool get canRedo;

  /// Current dedupe epoch for authoritative ingress.
  int get authoritativeEpoch;
}

/// Immutable history entry stored by the ink editor ledger.
class InkPageHistoryEntry {
  /// Creates one immutable page-history entry.
  InkPageHistoryEntry({
    required this.pageId,
    required this.previousPage,
    required this.nextPage,
    required this.operation,
    required Map<String, String> entityIds,
    required JsonMap payload,
    this.originPeerId,
    this.commandId,
    this.isCollaborativeAccepted = true,
  }) : entityIds = Map<String, String>.unmodifiable(entityIds),
       payload = Map<String, Object?>.unmodifiable(payload);

  /// Page identifier affected by the mutation.
  final String pageId;

  /// Previous committed page snapshot.
  final InkPage previousPage;

  /// Next committed page snapshot.
  final InkPage nextPage;

  /// Stable mutation label used for history replay.
  final String operation;

  /// Entity identifiers associated with the history entry.
  final Map<String, String> entityIds;

  /// Serializable mutation payload associated with the history entry.
  final JsonMap payload;

  /// Collaboration peer that originally authored this history entry.
  final String? originPeerId;

  /// Durable collaboration command identifier associated with this entry.
  final String? commandId;

  /// Whether the host has accepted this collaborative history entry.
  final bool isCollaborativeAccepted;

  /// Returns a copy with collaboration metadata replaced.
  InkPageHistoryEntry copyWith({
    String? originPeerId,
    String? commandId,
    bool? isCollaborativeAccepted,
  }) {
    return InkPageHistoryEntry(
      pageId: pageId,
      previousPage: previousPage,
      nextPage: nextPage,
      operation: operation,
      entityIds: entityIds,
      payload: payload,
      originPeerId: originPeerId ?? this.originPeerId,
      commandId: commandId ?? this.commandId,
      isCollaborativeAccepted:
          isCollaborativeAccepted ?? this.isCollaborativeAccepted,
    );
  }
}

/// Ink-specific immutable commit ledger.
class InkEditorCommitLedger implements EditorCommitLedger {
  /// Creates one immutable commit ledger snapshot.
  InkEditorCommitLedger({
    this.documentRevision = 0,
    List<InkPageHistoryEntry> undoStack = const <InkPageHistoryEntry>[],
    List<InkPageHistoryEntry> redoStack = const <InkPageHistoryEntry>[],
    Set<String> appliedAuthoritativeEventIds = const <String>{},
    this.authoritativeEpoch = 0,
    List<String> recentCommandNames = const <String>[],
  }) : undoStack = List<InkPageHistoryEntry>.unmodifiable(undoStack),
       redoStack = List<InkPageHistoryEntry>.unmodifiable(redoStack),
       appliedAuthoritativeEventIds = Set<String>.unmodifiable(
         appliedAuthoritativeEventIds,
       ),
       recentCommandNames = List<String>.unmodifiable(recentCommandNames);

  @override
  final int documentRevision;

  /// Undo entries keyed by committed page history.
  final List<InkPageHistoryEntry> undoStack;

  /// Redo entries keyed by committed page history.
  final List<InkPageHistoryEntry> redoStack;

  /// Applied authoritative event identifiers for dedupe.
  final Set<String> appliedAuthoritativeEventIds;

  @override
  final int authoritativeEpoch;

  /// Recent command labels kept for lightweight diagnostics.
  final List<String> recentCommandNames;

  @override
  bool get canUndo {
    return undoStack.isNotEmpty;
  }

  @override
  bool get canRedo {
    return redoStack.isNotEmpty;
  }

  /// Creates a modified ledger snapshot.
  InkEditorCommitLedger copyWith({
    int? documentRevision,
    List<InkPageHistoryEntry>? undoStack,
    List<InkPageHistoryEntry>? redoStack,
    Set<String>? appliedAuthoritativeEventIds,
    int? authoritativeEpoch,
    List<String>? recentCommandNames,
  }) {
    return InkEditorCommitLedger(
      documentRevision: documentRevision ?? this.documentRevision,
      undoStack: undoStack ?? this.undoStack,
      redoStack: redoStack ?? this.redoStack,
      appliedAuthoritativeEventIds:
          appliedAuthoritativeEventIds ?? this.appliedAuthoritativeEventIds,
      authoritativeEpoch: authoritativeEpoch ?? this.authoritativeEpoch,
      recentCommandNames: recentCommandNames ?? this.recentCommandNames,
    );
  }

  /// Resets ledger state for a full document replacement.
  InkEditorCommitLedger resetForDocumentReplacement({
    required int nextDocumentRevision,
    bool preserveHistory = false,
    List<InkPageHistoryEntry>? remappedUndoStack,
    List<InkPageHistoryEntry>? remappedRedoStack,
  }) {
    return InkEditorCommitLedger(
      documentRevision: nextDocumentRevision,
      undoStack: preserveHistory
          ? (remappedUndoStack ?? undoStack)
          : const <InkPageHistoryEntry>[],
      redoStack: preserveHistory
          ? (remappedRedoStack ?? redoStack)
          : const <InkPageHistoryEntry>[],
      appliedAuthoritativeEventIds: const <String>{},
      authoritativeEpoch: authoritativeEpoch + 1,
      recentCommandNames: recentCommandNames,
    );
  }
}

/// Result returned by the recorder for deferred trace reads.
class InkEditorTraceReadResult {
  /// Creates one recorder read result.
  const InkEditorTraceReadResult({
    required this.traces,
    required this.nextCursor,
    this.hasGap = false,
    this.isTerminal = false,
    this.droppedCount = 0,
  });

  /// Trace events returned for the requested cursor.
  final List<InkEditorRealtimeEvent> traces;

  /// Next cursor that should be used for the subsequent read.
  final int nextCursor;

  /// Whether earlier trace entries were dropped before this read.
  final bool hasGap;

  /// Whether the recorder has already terminated.
  final bool isTerminal;

  /// Number of entries dropped before the returned range.
  final int droppedCount;
}

/// Broad root contract for deferred recorder consumption.
abstract interface class EditorRealtimeTraceRecorder {
  /// Current cursor exposed to deferred consumers.
  int get currentCursor;

  /// Records one realtime event into the bounded recorder.
  void record(InkEditorRealtimeEvent trace);

  /// Reads traces after the provided cursor.
  InkEditorTraceReadResult readSince(int cursor);

  /// Terminates the recorder so future reads return a terminal boundary.
  void close();
}

/// Bounded recorder used by replay and diagnostics consumers.
class InkEditorRealtimeTraceRecorder implements EditorRealtimeTraceRecorder {
  /// Creates a bounded realtime recorder.
  InkEditorRealtimeTraceRecorder({required this.maxEntries})
    : assert(maxEntries > 0, 'maxEntries must be positive');

  /// Maximum retained trace entries.
  final int maxEntries;

  final ListQueue<_RecordedRealtimeTrace> _entries =
      ListQueue<_RecordedRealtimeTrace>();

  int _firstCursor = 0;
  int _nextCursor = 0;
  bool _isClosed = false;

  @override
  int get currentCursor {
    return _nextCursor;
  }

  @override
  void record(InkEditorRealtimeEvent trace) {
    if (_isClosed) {
      return;
    }
    _entries.addLast(_RecordedRealtimeTrace(cursor: _nextCursor, trace: trace));
    _nextCursor += 1;
    if (_entries.length <= maxEntries) {
      return;
    }
    _entries.removeFirst();
    _firstCursor += 1;
  }

  @override
  InkEditorTraceReadResult readSince(int cursor) {
    if (_isClosed) {
      return InkEditorTraceReadResult(
        traces: const <InkEditorRealtimeEvent>[],
        nextCursor: _nextCursor,
        isTerminal: true,
      );
    }
    final bool hasGap = cursor < _firstCursor;
    final int effectiveCursor = hasGap ? _firstCursor : cursor;
    final List<InkEditorRealtimeEvent> traces = _entries
        .where(
          (_RecordedRealtimeTrace entry) => entry.cursor >= effectiveCursor,
        )
        .map((_RecordedRealtimeTrace entry) => entry.trace)
        .toList(growable: false);
    return InkEditorTraceReadResult(
      traces: traces,
      nextCursor: _nextCursor,
      hasGap: hasGap,
      droppedCount: hasGap ? _firstCursor - cursor : 0,
    );
  }

  @override
  void close() {
    _isClosed = true;
    _entries.clear();
  }
}

/// Rejection code emitted by authoritative ingress validation.
enum EditorIngressRejectionCode {
  /// The incoming envelope targeted the wrong session.
  wrongSession,

  /// The incoming envelope targeted the wrong document.
  wrongDocument,

  /// The incoming payload schema version is unsupported.
  unsupportedSchemaVersion,
}

/// Validation result returned by authoritative ingress.
class EditorIngressDecision<T> {
  /// Creates an accepted ingress decision.
  const EditorIngressDecision.accepted(this.value)
    : rejectionCode = null,
      message = null;

  /// Creates a rejected ingress decision.
  const EditorIngressDecision.rejected({
    required this.rejectionCode,
    required this.message,
  }) : value = null;

  /// Accepted normalized value, when validation succeeds.
  final T? value;

  /// Rejection code, when validation fails.
  final EditorIngressRejectionCode? rejectionCode;

  /// Human-readable validation detail.
  final String? message;

  /// Whether the ingress decision accepted the payload.
  bool get isAccepted {
    return value != null;
  }
}

/// Signature used to migrate a serialized document to the current schema.
typedef InkDocumentMigration =
    InkNoteDocument Function(InkNoteDocument document);

/// Root contract that validates authoritative editor ingress.
abstract interface class EditorAuthoritativeIngress {
  /// Decodes and validates one serialized document restore payload.
  EditorIngressDecision<InkNoteDocument> decodeRestoredDocument({
    required JsonMap documentJson,
    String? expectedSessionId,
  });

  /// Validates and normalizes one serialized document restore payload.
  EditorIngressDecision<InkNoteDocument> validateRestoredDocument({
    required InkNoteDocument document,
    String? expectedSessionId,
  });

  /// Validates one authoritative public-event envelope before replay.
  EditorIngressDecision<InkEditorPublicEvent> validateAuthoritativeEvent({
    required InkEditorPublicEvent event,
    required String expectedSessionId,
    required String expectedDocumentId,
  });
}

/// Ink-specific authoritative ingress used by restore and replay flows.
class InkEditorAuthoritativeIngress implements EditorAuthoritativeIngress {
  /// Creates an authoritative ingress validator.
  InkEditorAuthoritativeIngress({
    this.currentSchemaVersion = 1,
    Map<int, InkDocumentMigration> migrations =
        const <int, InkDocumentMigration>{},
  }) : _migrations = Map<int, InkDocumentMigration>.unmodifiable(migrations);

  /// Current schema version accepted by the editor.
  final int currentSchemaVersion;

  final Map<int, InkDocumentMigration> _migrations;

  @override
  EditorIngressDecision<InkNoteDocument> decodeRestoredDocument({
    required JsonMap documentJson,
    String? expectedSessionId,
  }) {
    final JsonDecodeResult<InkNoteDocument> decodeResult =
        guardedJsonDecode<InkNoteDocument>(
          decode: () => InkNoteDocument.fromJson(documentJson),
          malformedMessage: 'restore payload is malformed',
        );
    if (!decodeResult.isSuccess) {
      return EditorIngressDecision<InkNoteDocument>.rejected(
        rejectionCode: null,
        message: decodeResult.message!,
      );
    }
    return validateRestoredDocument(
      document: decodeResult.value!,
      expectedSessionId: expectedSessionId,
    );
  }

  @override
  EditorIngressDecision<InkNoteDocument> validateRestoredDocument({
    required InkNoteDocument document,
    String? expectedSessionId,
  }) {
    InkNoteDocument migratedDocument = document;
    while (migratedDocument.schemaVersion < currentSchemaVersion) {
      final InkDocumentMigration? migration =
          _migrations[migratedDocument.schemaVersion];
      if (migration == null) {
        return const EditorIngressDecision<InkNoteDocument>.rejected(
          rejectionCode: EditorIngressRejectionCode.unsupportedSchemaVersion,
          message: 'restore payload schema version is unsupported',
        );
      }
      migratedDocument = migration(migratedDocument);
    }
    if (migratedDocument.schemaVersion != currentSchemaVersion) {
      return const EditorIngressDecision<InkNoteDocument>.rejected(
        rejectionCode: EditorIngressRejectionCode.unsupportedSchemaVersion,
        message: 'restore payload schema version is unsupported',
      );
    }
    return EditorIngressDecision<InkNoteDocument>.accepted(migratedDocument);
  }

  @override
  EditorIngressDecision<InkEditorPublicEvent> validateAuthoritativeEvent({
    required InkEditorPublicEvent event,
    required String expectedSessionId,
    required String expectedDocumentId,
  }) {
    final Object? targetSessionId = event.payload['targetSessionId'];
    if (targetSessionId is String && targetSessionId != expectedSessionId) {
      return const EditorIngressDecision<InkEditorPublicEvent>.rejected(
        rejectionCode: EditorIngressRejectionCode.wrongSession,
        message: 'authoritative event targeted a different session',
      );
    }
    final String? documentId = event.entityIds['documentId'];
    if (documentId != expectedDocumentId) {
      return const EditorIngressDecision<InkEditorPublicEvent>.rejected(
        rejectionCode: EditorIngressRejectionCode.wrongDocument,
        message: 'authoritative event targeted a different document',
      );
    }
    return EditorIngressDecision<InkEditorPublicEvent>.accepted(event);
  }
}

class _RecordedRealtimeTrace {
  const _RecordedRealtimeTrace({required this.cursor, required this.trace});

  final int cursor;
  final InkEditorRealtimeEvent trace;
}
