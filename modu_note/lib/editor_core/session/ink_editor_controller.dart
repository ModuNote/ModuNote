import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:modu_note/editor_core/infrastructure/runtime/ink_editor_event_runtime.dart';
import 'package:modu_note/editor_core/infrastructure/runtime/ink_editor_event_dispatch_frame.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_event_scope.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_internal_signal.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_public_event.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_realtime_event.dart';
import 'package:modu_note/editor_core/domain/commands/ink_editor_command.dart';
import 'package:modu_note/editor_core/domain/commands/ink_editor_command_result.dart';
import 'package:modu_note/editor_core/domain/state/ink_editor_state.dart';
import 'package:modu_note/editor_core/domain/policies/ink_input_policy.dart';
import 'package:modu_note/editor_core/domain/entities/ink_brush_style.dart';
import 'package:modu_note/editor_core/domain/entities/ink_erase_hit_profile.dart';
import 'package:modu_note/editor_core/domain/entities/ink_eraser_mode.dart';
import 'package:modu_note/editor_core/infrastructure/ids/ink_id_generator.dart';
import 'package:modu_note/editor_core/infrastructure/persistence/ink_json.dart';
import 'package:modu_note/editor_core/domain/entities/ink_note_document.dart';
import 'package:modu_note/editor_core/domain/entities/ink_page.dart';
import 'package:modu_note/editor_core/domain/entities/ink_pdf_attachment.dart';
import 'package:modu_note/editor_core/domain/entities/ink_stroke.dart';
import 'package:modu_note/editor_core/domain/entities/ink_stroke_point.dart';
import 'package:modu_note/editor_core/domain/entities/ink_tool.dart';

/// Immutable UI-facing editor state for the blank-note workspace.
class InkEditorUiState {
  /// Creates a UI state snapshot.
  const InkEditorUiState({
    required this.selectedTool,
    required this.selectedBrushStyle,
    required this.selectedEraserMode,
    required this.isDrawing,
    required this.committedStrokeCount,
    required this.selectedObjectCount,
    required this.canUndo,
    required this.canRedo,
  });

  /// Currently selected tool.
  final InkTool selectedTool;

  /// Effective brush snapshot for the active stroke-capable tool.
  final InkBrushStyle selectedBrushStyle;

  /// Active eraser mode for destructive editing.
  final InkEraserMode selectedEraserMode;

  /// Whether the editor currently has an active stroke buffer.
  final bool isDrawing;

  /// Number of committed strokes on the active page.
  final int committedStrokeCount;

  /// Number of committed objects currently selected in the session.
  final int selectedObjectCount;

  /// Whether undo is currently available.
  final bool canUndo;

  /// Whether redo is currently available.
  final bool canRedo;

  /// Human-readable status label used by the workspace HUD.
  String get statusLabel {
    if (selectedObjectCount > 0) {
      return 'Selected $selectedObjectCount';
    }
    return isDrawing ? 'Inking' : 'Ready';
  }

  /// Whether the session currently has an active selection.
  bool get hasSelection {
    return selectedObjectCount > 0;
  }

  /// Creates a modified copy of the UI state.
  InkEditorUiState copyWith({
    InkTool? selectedTool,
    InkBrushStyle? selectedBrushStyle,
    InkEraserMode? selectedEraserMode,
    bool? isDrawing,
    int? committedStrokeCount,
    int? selectedObjectCount,
    bool? canUndo,
    bool? canRedo,
  }) {
    return InkEditorUiState(
      selectedTool: selectedTool ?? this.selectedTool,
      selectedBrushStyle: selectedBrushStyle ?? this.selectedBrushStyle,
      selectedEraserMode: selectedEraserMode ?? this.selectedEraserMode,
      isDrawing: isDrawing ?? this.isDrawing,
      committedStrokeCount: committedStrokeCount ?? this.committedStrokeCount,
      selectedObjectCount: selectedObjectCount ?? this.selectedObjectCount,
      canUndo: canUndo ?? this.canUndo,
      canRedo: canRedo ?? this.canRedo,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is InkEditorUiState &&
        other.selectedTool == selectedTool &&
        other.selectedBrushStyle == selectedBrushStyle &&
        other.selectedEraserMode == selectedEraserMode &&
        other.isDrawing == isDrawing &&
        other.committedStrokeCount == committedStrokeCount &&
        other.selectedObjectCount == selectedObjectCount &&
        other.canUndo == canUndo &&
        other.canRedo == canRedo;
  }

  @override
  int get hashCode {
    return Object.hash(
      selectedTool,
      selectedBrushStyle,
      selectedEraserMode,
      isDrawing,
      committedStrokeCount,
      selectedObjectCount,
      canUndo,
      canRedo,
    );
  }
}

/// Controller for the blank-note editor interaction pipeline.
class InkEditorController {
  /// Creates an editor controller with an in-memory document.
  InkEditorController({
    InkNoteDocument? initialDocument,
    InkTool initialTool = InkTool.pen,
    InkEditorEventRuntime? eventRuntime,
    InkIdGenerator? idGenerator,
    InkInputPolicy? inputPolicy,
    DateTime Function()? now,
    this.actorId,
    String? sessionId,
    bool rawTraceCaptureEnabled = false,
    int maxRawTraceEntriesPerStroke = 48,
    int maxRecordedTraceEntries = 256,
    bool sessionLifecycleEventsEnabled = false,
    bool sessionNavigationEventsEnabled = false,
    InkEditorAuthoritativeIngress? authoritativeIngress,
    List<EditorTransform> transforms = const <EditorTransform>[],
  }) : _idGenerator = idGenerator ?? TimestampInkIdGenerator(now: now),
       _inputPolicy = inputPolicy ?? const MvpInkInputPolicy(),
       _eventRuntime = eventRuntime ?? StreamInkEditorEventRuntime(),
       _ownsEventRuntime = eventRuntime == null,
       _now = now ?? DateTime.now,
       _rawTraceCaptureEnabled = rawTraceCaptureEnabled,
       _maxRawTraceEntriesPerStroke = maxRawTraceEntriesPerStroke,
       _traceRecorder = InkEditorRealtimeTraceRecorder(
         maxEntries: maxRecordedTraceEntries,
       ),
       _sessionLifecycleEventsEnabled = sessionLifecycleEventsEnabled,
       _sessionNavigationEventsEnabled = sessionNavigationEventsEnabled,
       _authoritativeIngress =
           authoritativeIngress ?? InkEditorAuthoritativeIngress(),
       _transforms = List<EditorTransform>.unmodifiable(
         List<EditorTransform>.from(transforms)
           ..sort((EditorTransform left, EditorTransform right) {
             return right.priority.compareTo(left.priority);
           }),
       ),
       _uiStateNotifier = ValueNotifier<InkEditorUiState>(
         InkEditorUiState(
           selectedTool: initialTool,
           selectedBrushStyle: _defaultUiBrushStyleForTool(initialTool),
           selectedEraserMode: InkEraserMode.segment,
           isDrawing: false,
           committedStrokeCount: 0,
           selectedObjectCount: 0,
           canUndo: false,
           canRedo: false,
         ),
       ),
       _canvasRevisionNotifier = ValueNotifier<int>(0) {
    final InkNoteDocument document = initialDocument ?? _buildEmptyDocument();
    final String resolvedSessionId =
        sessionId ?? 'session-${_now().microsecondsSinceEpoch.toString()}';
    _currentState = InkEditorState(
      document: InkDocumentState(noteDocument: document),
      session: InkSessionState(
        sessionId: resolvedSessionId,
        activePageId: document.firstPage.id,
        selectedTool: initialTool,
        selectedBrushStyle: _defaultUiBrushStyleForTool(initialTool),
        selectedEraserMode: InkEraserMode.segment,
        retainedBrushStyles: <InkTool, InkBrushStyle>{
          InkTool.pen: const InkBrushStyle.pen(),
          InkTool.highlighter: const InkBrushStyle.highlighter(),
        },
      ),
      interaction: const InkInteractionState(),
    );
    _commitLedger = InkEditorCommitLedger();
    _syncUiState();
  }

  final InkIdGenerator _idGenerator;
  final InkInputPolicy _inputPolicy;
  final InkEditorEventRuntime _eventRuntime;
  final bool _ownsEventRuntime;
  final DateTime Function() _now;
  final bool _rawTraceCaptureEnabled;
  final int _maxRawTraceEntriesPerStroke;
  final bool _sessionLifecycleEventsEnabled;
  final bool _sessionNavigationEventsEnabled;
  final InkEditorRealtimeTraceRecorder _traceRecorder;
  final InkEditorAuthoritativeIngress _authoritativeIngress;
  final List<EditorTransform> _transforms;
  final ValueNotifier<InkEditorUiState> _uiStateNotifier;
  final ValueNotifier<int> _canvasRevisionNotifier;
  final List<EditorDiagnosticRecord> _recentDiagnostics =
      <EditorDiagnosticRecord>[];

  /// Optional actor identifier included in emitted public envelopes.
  final String? actorId;

  late InkEditorState _currentState;
  late InkEditorCommitLedger _commitLedger;
  InkEditorLifecyclePhase _lifecyclePhase = InkEditorLifecyclePhase.idle;
  String? _collaborationHistoryPeerId;
  int _eventCounter = 0;

  InkDocumentState get _documentState {
    return _currentState.document;
  }

  InkSessionState get _sessionState {
    return _currentState.session;
  }

  InkInteractionState get _interactionState {
    return _currentState.interaction;
  }

  InkNoteDocument get _document {
    return _documentState.noteDocument;
  }

  set _document(InkNoteDocument value) {
    _currentState = _currentState.copyWith(
      document: _documentState.copyWith(noteDocument: value),
    );
  }

  String get _activePageId {
    return _sessionState.activePageId;
  }

  set _activePageId(String value) {
    _currentState = _currentState.copyWith(
      session: _sessionState.copyWith(activePageId: value),
    );
  }

  String get _sessionId {
    return _sessionState.sessionId;
  }

  InkTool get _selectedTool {
    return _sessionState.selectedTool;
  }

  set _selectedTool(InkTool value) {
    _currentState = _currentState.copyWith(
      session: _sessionState.copyWith(selectedTool: value),
    );
  }

  InkBrushStyle get _selectedBrushStyle {
    return _sessionState.selectedBrushStyle;
  }

  set _selectedBrushStyle(InkBrushStyle value) {
    _currentState = _currentState.copyWith(
      session: _sessionState.copyWith(selectedBrushStyle: value),
    );
  }

  InkEraserMode get _selectedEraserMode {
    return _sessionState.selectedEraserMode;
  }

  set _selectedEraserMode(InkEraserMode value) {
    _currentState = _currentState.copyWith(
      session: _sessionState.copyWith(selectedEraserMode: value),
    );
  }

  Map<InkTool, InkBrushStyle> get _retainedBrushStyles {
    return _sessionState.retainedBrushStyles;
  }

  void _replaceRetainedBrushStyles(Map<InkTool, InkBrushStyle> value) {
    _currentState = _currentState.copyWith(
      session: _sessionState.copyWith(retainedBrushStyles: value),
    );
  }

  Set<String> get _selectedStrokeIds {
    return _sessionState.selectedStrokeIds;
  }

  void _replaceSelectedStrokeIds(Set<String> value) {
    _currentState = _currentState.copyWith(
      session: _sessionState.copyWith(selectedStrokeIds: value),
    );
  }

  InkActiveStrokeSession? get _activeStroke {
    return _interactionState.activeStroke;
  }

  set _activeStroke(InkActiveStrokeSession? value) {
    _currentState = _currentState.copyWith(
      interaction: _interactionState.copyWith(
        activeStroke: value,
        clearActiveStroke: value == null,
      ),
    );
  }

  int get _documentRevision {
    return _commitLedger.documentRevision;
  }

  set _documentRevision(int value) {
    _commitLedger = _commitLedger.copyWith(documentRevision: value);
  }

  List<InkPageHistoryEntry> get _undoStack {
    return _commitLedger.undoStack;
  }

  void _replaceUndoStack(List<InkPageHistoryEntry> value) {
    _commitLedger = _commitLedger.copyWith(undoStack: value);
  }

  List<InkPageHistoryEntry> get _redoStack {
    return _commitLedger.redoStack;
  }

  void _replaceRedoStack(List<InkPageHistoryEntry> value) {
    _commitLedger = _commitLedger.copyWith(redoStack: value);
  }

  Set<String> get _appliedEventIds {
    return _commitLedger.appliedAuthoritativeEventIds;
  }

  void _replaceAppliedEventIds(Set<String> value) {
    _commitLedger = _commitLedger.copyWith(appliedAuthoritativeEventIds: value);
  }

  InkNoteDocument _buildEmptyDocument() {
    final String documentId = _idGenerator.newDocumentId();
    final String pageId = _idGenerator.newPageId(documentId: documentId);
    return InkNoteDocument.empty(documentId: documentId, firstPageId: pageId);
  }

  InkBrushStyle _defaultBrushStyleForTool(InkTool tool) {
    switch (tool) {
      case InkTool.pen:
        return const InkBrushStyle.pen();
      case InkTool.highlighter:
        return const InkBrushStyle.highlighter();
      case InkTool.eraser:
      case InkTool.selection:
      case InkTool.idle:
        return const InkBrushStyle.pen();
    }
  }

  static InkBrushStyle _defaultUiBrushStyleForTool(InkTool tool) {
    switch (tool) {
      case InkTool.pen:
        return const InkBrushStyle.pen();
      case InkTool.highlighter:
        return const InkBrushStyle.highlighter();
      case InkTool.eraser:
      case InkTool.selection:
      case InkTool.idle:
        return const InkBrushStyle.pen();
    }
  }

  bool _toolSupportsStrokeInput(InkTool tool) {
    return tool == InkTool.pen || tool == InkTool.highlighter;
  }

  bool _toolSupportsBrushPresets(InkTool tool) {
    return tool == InkTool.pen || tool == InkTool.highlighter;
  }

  /// Listenable used by painters on the canvas hot path.
  Listenable get canvasListenable {
    return _canvasRevisionNotifier;
  }

  /// ValueListenable used by shell widgets and tool controls.
  ValueListenable<InkEditorUiState> get uiStateListenable {
    return _uiStateNotifier;
  }

  /// Stream of optional raw trace samples.
  Stream<InkEditorRealtimeEvent> get rawTraces {
    return _eventRuntime.rawTraces;
  }

  /// Stream of internal hot-path signals.
  Stream<InkEditorInternalSignal> get internalSignals {
    return _eventRuntime.internalSignals;
  }

  /// Stream of serializable public domain events.
  Stream<InkEditorPublicEvent> get publicEvents {
    return _eventRuntime.publicEvents;
  }

  /// Observer-only runtime view for the current editor session.
  EditorObserverRuntime get observerRuntime {
    return _eventRuntime;
  }

  /// Full runtime owned by this editor session.
  InkEditorEventRuntime get eventRuntime {
    return _eventRuntime;
  }

  /// Current committed root editor state.
  EditorState get currentState {
    return _currentState;
  }

  /// Enables collaboration-aware history ownership filtering.
  void setCollaborationHistoryPeerId(String? peerId) {
    if (_lifecyclePhase == InkEditorLifecyclePhase.closing ||
        _lifecyclePhase == InkEditorLifecyclePhase.disposed) {
      return;
    }
    if (_collaborationHistoryPeerId == peerId) {
      return;
    }
    _collaborationHistoryPeerId = peerId;
    _syncUiState();
  }

  /// Tags the local history entry represented by a public event.
  void markCollaborationHistoryEntry({
    required InkEditorPublicEvent event,
    required String originPeerId,
    required String commandId,
    required bool accepted,
  }) {
    final int undoIndex = _findMatchingHistoryIndex(
      historyEntries: _undoStack,
      event: event,
    );
    if (undoIndex >= 0) {
      final List<InkPageHistoryEntry> nextUndoStack =
          List<InkPageHistoryEntry>.from(_undoStack);
      nextUndoStack[undoIndex] = nextUndoStack[undoIndex].copyWith(
        originPeerId: originPeerId,
        commandId: commandId,
        isCollaborativeAccepted: accepted,
      );
      _replaceUndoStack(nextUndoStack);
    }

    final int redoIndex = _findMatchingHistoryIndex(
      historyEntries: _redoStack,
      event: event,
    );
    if (redoIndex >= 0) {
      final List<InkPageHistoryEntry> nextRedoStack =
          List<InkPageHistoryEntry>.from(_redoStack);
      nextRedoStack[redoIndex] = nextRedoStack[redoIndex].copyWith(
        originPeerId: originPeerId,
        commandId: commandId,
        isCollaborativeAccepted: accepted,
      );
      _replaceRedoStack(nextRedoStack);
    }

    if (undoIndex >= 0 || redoIndex >= 0) {
      _syncUiState();
    }
  }

  /// Current committed root ledger state.
  EditorCommitLedger get commitLedger {
    return _commitLedger;
  }

  /// Current controller lifecycle phase.
  InkEditorLifecyclePhase get lifecyclePhase {
    return _lifecyclePhase;
  }

  /// Recent structured diagnostics emitted by the controller.
  List<EditorDiagnosticRecord> get recentDiagnostics {
    return List<EditorDiagnosticRecord>.unmodifiable(_recentDiagnostics);
  }

  /// Current in-memory note document.
  InkNoteDocument get document {
    return _document;
  }

  /// Current active page used by the workspace.
  InkPage get currentPage {
    return _document.pages.firstWhere(
      (InkPage page) => page.id == _activePageId,
    );
  }

  /// Current active page identifier.
  String get activePageId {
    return _activePageId;
  }

  /// Currently selected editor tool.
  InkTool get selectedTool {
    return _selectedTool;
  }

  /// Current selected brush preset for stroke-capable tools.
  InkBrushStyle get selectedBrushStyle {
    return _selectedBrushStyle;
  }

  /// Current selected eraser mode for destructive edits.
  InkEraserMode get selectedEraserMode {
    return _selectedEraserMode;
  }

  /// Current selected committed stroke identifiers.
  List<String> get selectedStrokeIds {
    return List<String>.unmodifiable(
      _selectedStrokeIds.toList(growable: false),
    );
  }

  /// Whether the provided stroke is currently selected.
  bool isStrokeSelected(String strokeId) {
    return _selectedStrokeIds.contains(strokeId);
  }

  /// Current durable document revision known to the controller.
  int get documentRevision {
    return _documentRevision;
  }

  /// Active in-progress stroke points for the painter layer.
  List<InkStrokePoint> get activeStrokePoints {
    final InkActiveStrokeSession? activeStroke = _activeStroke;
    return activeStroke == null
        ? const <InkStrokePoint>[]
        : activeStroke.points;
  }

  /// Active brush style preview for the painter layer.
  InkBrushStyle? get activeBrushStyle {
    final InkActiveStrokeSession? activeStroke = _activeStroke;
    return activeStroke?.brushStyle;
  }

  /// Whether the editor currently has an in-progress stroke.
  bool get isDrawing {
    return _activeStroke != null;
  }

  /// Reads deferred realtime traces after the provided cursor.
  InkEditorTraceReadResult readRecordedTraces({int cursor = 0}) {
    return _traceRecorder.readSince(cursor);
  }

  void _clearSelectedStrokeIds() {
    _replaceSelectedStrokeIds(<String>{});
  }

  void _selectOnlyStrokeId(String strokeId) {
    _replaceSelectedStrokeIds(<String>{strokeId});
  }

  void _removeSelectedStrokeId(String strokeId) {
    _replaceSelectedStrokeIds(
      _selectedStrokeIds.where((String value) => value != strokeId).toSet(),
    );
  }

  void _removeSelectedStrokeIdsWhere(bool Function(String strokeId) test) {
    _replaceSelectedStrokeIds(
      _selectedStrokeIds.where((String strokeId) => !test(strokeId)).toSet(),
    );
  }

  void _clearUndoStack() {
    _replaceUndoStack(const <InkPageHistoryEntry>[]);
  }

  void _appendUndoEntry(InkPageHistoryEntry entry) {
    _replaceUndoStack(<InkPageHistoryEntry>[..._undoStack, entry]);
  }

  void _clearRedoStack() {
    _replaceRedoStack(const <InkPageHistoryEntry>[]);
  }

  void _appendRedoEntry(InkPageHistoryEntry entry) {
    _replaceRedoStack(<InkPageHistoryEntry>[..._redoStack, entry]);
  }

  void _clearAppliedEventIds() {
    _replaceAppliedEventIds(<String>{});
  }

  void _appendAppliedEventId(String eventId) {
    _replaceAppliedEventIds(<String>{..._appliedEventIds, eventId});
  }

  void _incrementDocumentRevision() {
    _documentRevision = _documentRevision + 1;
  }

  void _recordCommandName(String commandName) {
    final List<String> nextCommandNames = <String>[
      ..._commitLedger.recentCommandNames,
      commandName,
    ];
    while (nextCommandNames.length > 12) {
      nextCommandNames.removeAt(0);
    }
    _commitLedger = _commitLedger.copyWith(
      recentCommandNames: nextCommandNames,
    );
  }

  void _recordDiagnostic(EditorDiagnosticRecord diagnostic) {
    _recentDiagnostics.add(diagnostic);
    while (_recentDiagnostics.length > 16) {
      _recentDiagnostics.removeAt(0);
    }
  }

  /// Selects the current editor tool for future pointer sequences.
  ///
  /// Active interactions keep the mode that was established on pointer-down and
  /// are not retroactively rewritten by later tool changes.
  InkEditorCommandResult selectTool(InkTool tool, {String source = 'toolbar'}) {
    return _runCommand(
      command: InkEditorCommand(
        commandName: 'tool.select',
        lane: EditorCommandLane.transaction,
        updateTags: const <EditorUpdateTag>{EditorUpdateTag.sessionProjection},
      ),
      action: () {
        if (_selectedTool == tool) {
          return InkEditorCommandResult.ignored(
            message: 'tool already selected',
          );
        }

        _selectedTool = tool;
        if (_toolSupportsStrokeInput(tool)) {
          _selectedBrushStyle = _retainedBrushStyleForTool(tool);
        }
        _syncUiState();

        final List<InkEditorPublicEvent> publicEvents =
            <InkEditorPublicEvent>[];
        final InkEditorPublicEvent event = _createPublicEvent(
          eventName: 'tool.selected',
          eventScope: InkEditorEventScope.session,
          entityIds: <String, String>{'documentId': _document.id},
          occurredAt: _now(),
          source: source,
          payload: <String, Object?>{
            'tool': tool.toJsonValue(),
            if (_toolSupportsStrokeInput(tool))
              'brushSnapshot': _selectedBrushStyle.toJson(),
            if (tool == InkTool.eraser)
              'eraserMode': _selectedEraserMode.toJsonValue(),
          },
        );
        _publishPublicEvent(publicEvents: publicEvents, event: event);

        return _buildAppliedResult(
          internalSignals: const <InkEditorInternalSignal>[],
          publicEvents: publicEvents,
          rawTraces: const <InkEditorRealtimeEvent>[],
        );
      },
    );
  }

  /// Returns whether the current input policy accepts the pointer kind.
  ///
  /// Compatibility seams use this to keep destructive and selection paths
  /// aligned with the same MVP device policy used for stroke creation.
  bool allowsPointerKind(PointerDeviceKind kind) {
    final InkInputPolicyDecision decision = _inputPolicy.classify(kind);
    return decision.allowsInking;
  }

  /// Applies a saved brush preset to the current tool.
  InkEditorCommandResult applyBrushPreset({
    required String presetId,
    required InkBrushStyle brushStyle,
    String source = 'toolbar',
  }) {
    return _runCommand(
      command: InkEditorCommand(
        commandName: 'brush.preset.apply',
        lane: EditorCommandLane.transaction,
        updateTags: const <EditorUpdateTag>{EditorUpdateTag.sessionProjection},
      ),
      action: () {
        if (presetId.trim().isEmpty) {
          return InkEditorCommandResult.rejected(
            rejectionReason: InkEditorCommandRejectionReason.invalidPreset,
            message: 'preset identifier must not be empty',
          );
        }
        if (!_toolSupportsBrushPresets(_selectedTool)) {
          return InkEditorCommandResult.rejected(
            rejectionReason: InkEditorCommandRejectionReason.unsupportedTool,
            message: 'current tool does not accept brush presets',
          );
        }
        if (brushStyle.tool != _selectedTool) {
          return InkEditorCommandResult.rejected(
            rejectionReason: InkEditorCommandRejectionReason.invalidPreset,
            message: 'preset tool does not match the active tool',
          );
        }

        _selectedBrushStyle = brushStyle;
        _rememberBrushStyle(brushStyle);
        _syncUiState();

        final List<InkEditorPublicEvent> publicEvents =
            <InkEditorPublicEvent>[];
        final InkEditorPublicEvent event = _createPublicEvent(
          eventName: 'brush.preset.applied',
          eventScope: InkEditorEventScope.session,
          entityIds: <String, String>{'documentId': _document.id},
          occurredAt: _now(),
          source: source,
          payload: <String, Object?>{
            'presetId': presetId,
            'tool': brushStyle.tool.toJsonValue(),
            'brushSnapshot': brushStyle.toJson(),
          },
        );
        _publishPublicEvent(publicEvents: publicEvents, event: event);

        return _buildAppliedResult(
          internalSignals: const <InkEditorInternalSignal>[],
          publicEvents: publicEvents,
          rawTraces: const <InkEditorRealtimeEvent>[],
        );
      },
    );
  }

  /// Updates the effective brush settings for the active stroke-capable tool.
  InkEditorCommandResult updateBrushStyle({
    required InkBrushStyle brushStyle,
    String source = 'toolbar',
  }) {
    return _runCommand(
      command: InkEditorCommand(
        commandName: 'brush.update',
        lane: EditorCommandLane.transaction,
        updateTags: const <EditorUpdateTag>{EditorUpdateTag.sessionProjection},
      ),
      action: () {
        if (!_toolSupportsBrushPresets(_selectedTool)) {
          return InkEditorCommandResult.rejected(
            rejectionReason: InkEditorCommandRejectionReason.unsupportedTool,
            message: 'current tool does not accept brush changes',
          );
        }
        if (brushStyle.tool != _selectedTool) {
          return InkEditorCommandResult.rejected(
            rejectionReason: InkEditorCommandRejectionReason.unsupportedTool,
            message: 'brush tool does not match the active tool',
          );
        }

        _selectedBrushStyle = brushStyle;
        _rememberBrushStyle(brushStyle);
        _syncUiState();

        final List<InkEditorPublicEvent> publicEvents =
            <InkEditorPublicEvent>[];
        final InkEditorPublicEvent event = _createPublicEvent(
          eventName: 'brush.changed',
          eventScope: InkEditorEventScope.session,
          entityIds: <String, String>{'documentId': _document.id},
          occurredAt: _now(),
          source: source,
          payload: <String, Object?>{
            'tool': brushStyle.tool.toJsonValue(),
            'brushSnapshot': brushStyle.toJson(),
          },
        );
        _publishPublicEvent(publicEvents: publicEvents, event: event);

        return _buildAppliedResult(
          internalSignals: const <InkEditorInternalSignal>[],
          publicEvents: publicEvents,
          rawTraces: const <InkEditorRealtimeEvent>[],
        );
      },
    );
  }

  /// Updates the active eraser mode for destructive edits.
  InkEditorCommandResult setEraserMode(
    InkEraserMode mode, {
    String source = 'toolbar',
  }) {
    return _runCommand(
      command: InkEditorCommand(
        commandName: 'eraser.mode.set',
        lane: EditorCommandLane.transaction,
        updateTags: const <EditorUpdateTag>{EditorUpdateTag.sessionProjection},
      ),
      action: () {
        if (_selectedEraserMode == mode) {
          return InkEditorCommandResult.ignored(
            message: 'eraser mode already selected',
          );
        }

        _selectedEraserMode = mode;
        _syncUiState();

        final List<InkEditorPublicEvent> publicEvents =
            <InkEditorPublicEvent>[];
        final InkEditorPublicEvent event = _createPublicEvent(
          eventName: 'tool.state.changed',
          eventScope: InkEditorEventScope.session,
          entityIds: <String, String>{'documentId': _document.id},
          occurredAt: _now(),
          source: source,
          payload: <String, Object?>{
            'tool': InkTool.eraser.toJsonValue(),
            'eraserMode': mode.toJsonValue(),
          },
        );
        _publishPublicEvent(publicEvents: publicEvents, event: event);

        return _buildAppliedResult(
          internalSignals: const <InkEditorInternalSignal>[],
          publicEvents: publicEvents,
          rawTraces: const <InkEditorRealtimeEvent>[],
        );
      },
    );
  }

  /// Begins a stroke if the input policy allows the pointer source.
  InkEditorCommandResult handlePointerDown({
    required int pointerId,
    required PointerDeviceKind kind,
    required Offset localPosition,
    required Duration timeStamp,
  }) {
    return _runCommand(
      command: InkEditorCommand(
        commandName: 'stroke.preview.start',
        lane: EditorCommandLane.realtime,
        updateTags: const <EditorUpdateTag>{EditorUpdateTag.interactionPreview},
      ),
      action: () {
        final InkInputPolicyDecision decision = _inputPolicy.classify(kind);
        if (!decision.allowsInking) {
          return InkEditorCommandResult.rejected(
            rejectionReason: InkEditorCommandRejectionReason.unsupportedInput,
          );
        }
        if (!_toolSupportsStrokeInput(_selectedTool)) {
          return InkEditorCommandResult.rejected(
            rejectionReason: InkEditorCommandRejectionReason.unsupportedTool,
          );
        }
        if (_activeStroke != null) {
          return InkEditorCommandResult.rejected(
            rejectionReason:
                InkEditorCommandRejectionReason.activeStrokeInProgress,
          );
        }

        final InkStrokePoint initialPoint = _buildPoint(
          localPosition: localPosition,
          timeOffset: Duration.zero,
          decision: decision,
          pressure: 1.0,
          tilt: 0.0,
          orientation: 0.0,
        );
        final InkBrushStyle brushStyle = _resolveBrushStyleForActiveTool();
        _activeStroke = InkActiveStrokeSession(
          pointerId: pointerId,
          startTime: timeStamp,
          brushStyle: brushStyle,
          points: <InkStrokePoint>[initialPoint],
        );

        final List<InkEditorInternalSignal> internalSignals =
            <InkEditorInternalSignal>[];
        final List<InkEditorPublicEvent> publicEvents =
            <InkEditorPublicEvent>[];
        final List<InkEditorRealtimeEvent> rawTraces =
            <InkEditorRealtimeEvent>[];

        final InkEditorInternalSignal signal = InkEditorInternalSignal(
          type: InkEditorInternalSignalType.activeStrokeUpdated,
          pointerId: pointerId,
          activePointCount: 1,
        );
        _publishInternalSignal(
          internalSignals: internalSignals,
          signal: signal,
        );

        if (_sessionLifecycleEventsEnabled) {
          final InkEditorPublicEvent event = _createPublicEvent(
            eventName: 'stroke.started',
            eventScope: InkEditorEventScope.session,
            entityIds: <String, String>{
              'documentId': _document.id,
              'pageId': currentPage.id,
            },
            occurredAt: _now(),
            source: _sourceForDecision(decision),
            payload: <String, Object?>{
              'tool': _selectedTool.toJsonValue(),
              'brushSnapshot': brushStyle.toJson(),
            },
          );
          _publishPublicEvent(publicEvents: publicEvents, event: event);
        }

        _publishRawTraceIfEnabled(
          rawTraces: rawTraces,
          activeStroke: _activeStroke!,
          phase: InkEditorRealtimeEventPhase.started,
          sampleIndex: 0,
          source: _sourceForDecision(decision),
          point: initialPoint,
        );

        _syncUiState();
        _bumpCanvas();

        return _buildAppliedResult(
          internalSignals: internalSignals,
          publicEvents: publicEvents,
          rawTraces: rawTraces,
        );
      },
    );
  }

  /// Appends a sampled point to the active stroke buffer.
  InkEditorCommandResult handlePointerMove({
    required int pointerId,
    required PointerDeviceKind kind,
    required Offset localPosition,
    required Duration timeStamp,
    required double pressure,
    required double tilt,
    required double orientation,
  }) {
    return _runCommand(
      command: InkEditorCommand(
        commandName: 'stroke.preview.sample',
        lane: EditorCommandLane.realtime,
        updateTags: const <EditorUpdateTag>{EditorUpdateTag.interactionPreview},
      ),
      action: () {
        final InkActiveStrokeSession? activeStroke = _activeStroke;
        if (activeStroke == null || activeStroke.pointerId != pointerId) {
          return InkEditorCommandResult.ignored(
            message: 'pointer move ignored without matching active stroke',
          );
        }

        final InkInputPolicyDecision decision = _inputPolicy.classify(kind);
        if (!decision.allowsInking) {
          return InkEditorCommandResult.rejected(
            rejectionReason: InkEditorCommandRejectionReason.unsupportedInput,
          );
        }

        final Duration timeOffset = timeStamp - activeStroke.startTime;
        final InkStrokePoint point = _buildPoint(
          localPosition: localPosition,
          timeOffset: timeOffset,
          decision: decision,
          pressure: pressure,
          tilt: tilt,
          orientation: orientation,
        );
        _activeStroke = activeStroke.appendPoint(point);

        final List<InkEditorInternalSignal> internalSignals =
            <InkEditorInternalSignal>[];
        final List<InkEditorRealtimeEvent> rawTraces =
            <InkEditorRealtimeEvent>[];

        final InkEditorInternalSignal signal = InkEditorInternalSignal(
          type: InkEditorInternalSignalType.activeStrokeUpdated,
          pointerId: pointerId,
          activePointCount: _activeStroke!.points.length,
        );
        _publishInternalSignal(
          internalSignals: internalSignals,
          signal: signal,
        );

        _publishRawTraceIfEnabled(
          rawTraces: rawTraces,
          activeStroke: _activeStroke!,
          phase: InkEditorRealtimeEventPhase.sampled,
          sampleIndex: _activeStroke!.points.length - 1,
          source: _sourceForDecision(decision),
          point: point,
        );

        _bumpCanvas();

        return _buildAppliedResult(
          internalSignals: internalSignals,
          publicEvents: const <InkEditorPublicEvent>[],
          rawTraces: rawTraces,
        );
      },
    );
  }

  /// Commits the active stroke on a clean pointer-up boundary.
  InkEditorCommandResult handlePointerUp({
    required int pointerId,
    required PointerDeviceKind kind,
    required Offset localPosition,
    required Duration timeStamp,
    required double pressure,
    required double tilt,
    required double orientation,
  }) {
    return _runCommand(
      command: InkEditorCommand(
        commandName: 'stroke.commit',
        lane: EditorCommandLane.transaction,
        updateTags: const <EditorUpdateTag>{
          EditorUpdateTag.historyPush,
          EditorUpdateTag.interactionPreview,
        },
      ),
      action: () {
        final InkActiveStrokeSession? activeStroke = _activeStroke;
        if (activeStroke == null || activeStroke.pointerId != pointerId) {
          return InkEditorCommandResult.ignored(
            message: 'pointer up ignored without matching active stroke',
          );
        }

        final InkInputPolicyDecision decision = _inputPolicy.classify(kind);
        if (!decision.allowsInking) {
          return _cancelActiveStroke(
            pointerId: pointerId,
            source: 'unsupported-input',
            lifecycleReason: 'policy-rejected',
          );
        }

        final Duration timeOffset = timeStamp - activeStroke.startTime;
        final InkStrokePoint point = _buildPoint(
          localPosition: localPosition,
          timeOffset: timeOffset,
          decision: decision,
          pressure: pressure,
          tilt: tilt,
          orientation: orientation,
        );
        _activeStroke = activeStroke.appendPoint(point);

        final InkStroke finalizedStroke = InkStroke(
          id: _idGenerator.newStrokeId(
            documentId: document.id,
            pageId: currentPage.id,
          ),
          createdAt: _now(),
          points: List<InkStrokePoint>.from(_activeStroke!.points),
          brushStyle: _activeStroke!.brushStyle,
        );

        final InkPage previousPage = currentPage;
        final InkPage nextPage = previousPage.appendStroke(finalizedStroke);
        _commitPageMutation(
          previousPage: previousPage,
          nextPage: nextPage,
          operation: 'stroke.committed',
          entityIds: <String, String>{
            'documentId': _document.id,
            'pageId': nextPage.id,
            'strokeId': finalizedStroke.id,
          },
          payload: <String, Object?>{
            'pointCount': finalizedStroke.points.length,
            'tool': finalizedStroke.brushStyle.tool.toJsonValue(),
            'brushSnapshot': finalizedStroke.brushStyle.toJson(),
            'stroke': finalizedStroke.toJson(),
          },
        );
        final InkActiveStrokeSession committedStroke = _activeStroke!;
        _activeStroke = null;

        final List<InkEditorInternalSignal> internalSignals =
            <InkEditorInternalSignal>[];
        final List<InkEditorPublicEvent> publicEvents =
            <InkEditorPublicEvent>[];
        final List<InkEditorRealtimeEvent> rawTraces =
            <InkEditorRealtimeEvent>[];

        final InkEditorInternalSignal signal = InkEditorInternalSignal(
          type: InkEditorInternalSignalType.activeStrokeCleared,
          pointerId: pointerId,
          activePointCount: 0,
        );
        _publishInternalSignal(
          internalSignals: internalSignals,
          signal: signal,
        );

        _publishRawTraceIfEnabled(
          rawTraces: rawTraces,
          activeStroke: committedStroke,
          phase: InkEditorRealtimeEventPhase.ended,
          sampleIndex: committedStroke.points.length - 1,
          source: _sourceForDecision(decision),
          point: point,
        );

        final InkEditorPublicEvent event = _createPublicEvent(
          eventName: 'stroke.committed',
          eventScope: InkEditorEventScope.document,
          entityIds: <String, String>{
            'documentId': _document.id,
            'pageId': nextPage.id,
            'strokeId': finalizedStroke.id,
          },
          occurredAt: finalizedStroke.createdAt,
          source: _sourceForDecision(decision),
          documentRevision: _documentRevision,
          payload: <String, Object?>{
            'pointCount': finalizedStroke.points.length,
            'tool': finalizedStroke.brushStyle.tool.toJsonValue(),
            'brushSnapshot': finalizedStroke.brushStyle.toJson(),
            'stroke': finalizedStroke.toJson(),
          },
        );
        _publishPublicEvent(publicEvents: publicEvents, event: event);

        _syncUiState();
        _bumpCanvas();

        return _buildAppliedResult(
          internalSignals: internalSignals,
          publicEvents: publicEvents,
          rawTraces: rawTraces,
        );
      },
    );
  }

  /// Discards the active stroke when the pointer sequence is canceled.
  InkEditorCommandResult handlePointerCancel({required int pointerId}) {
    return _runCommand(
      command: InkEditorCommand(
        commandName: 'stroke.preview.cancel',
        lane: EditorCommandLane.realtime,
        updateTags: const <EditorUpdateTag>{EditorUpdateTag.interactionPreview},
      ),
      action: () {
        if (_activeStroke == null || _activeStroke!.pointerId != pointerId) {
          return InkEditorCommandResult.ignored(
            message: 'pointer cancel ignored without matching active stroke',
          );
        }

        return _cancelActiveStroke(
          pointerId: pointerId,
          source: 'pointer-cancel',
          lifecycleReason: 'cancelled',
        );
      },
    );
  }

  /// Selects the nearest committed stroke at the provided location.
  InkEditorCommandResult selectStrokeAtPoint({
    required Offset localPosition,
    String source = 'selection',
  }) {
    final _StrokeHitTarget? hitTarget = _findStrokeHitTarget(
      page: currentPage,
      localPosition: localPosition,
      hitProfile: const InkEraseHitProfile.standard(),
    );
    if (hitTarget == null) {
      return clearSelection(source: source);
    }

    final String strokeId = hitTarget.stroke.id;
    if (_selectedStrokeIds.length == 1 &&
        _selectedStrokeIds.contains(strokeId)) {
      return clearSelection(source: source);
    }

    _selectOnlyStrokeId(strokeId);
    _syncUiState();
    _bumpCanvas();

    return _publishSelectionChanged(source: source);
  }

  /// Clears the current committed-stroke selection.
  InkEditorCommandResult clearSelection({String source = 'selection'}) {
    if (_selectedStrokeIds.isEmpty) {
      return InkEditorCommandResult.ignored(message: 'selection already empty');
    }

    _clearSelectedStrokeIds();
    _syncUiState();
    _bumpCanvas();

    return _publishSelectionChanged(source: source);
  }

  /// Translates the current selection by the provided offset.
  InkEditorCommandResult translateSelection({
    required Offset translation,
    String source = 'selection',
    int? expectedDocumentRevision,
  }) {
    return transformSelection(
      strokeIds: selectedStrokeIds,
      translation: translation,
      source: source,
      expectedDocumentRevision: expectedDocumentRevision,
    );
  }

  /// Deletes the current committed-stroke selection.
  InkEditorCommandResult deleteSelection({
    String source = 'selection',
    int? expectedDocumentRevision,
  }) {
    if (!_matchesExpectedRevision(expectedDocumentRevision)) {
      return _staleRevisionResult(expectedDocumentRevision);
    }
    if (_selectedStrokeIds.isEmpty) {
      return InkEditorCommandResult.rejected(
        rejectionReason: InkEditorCommandRejectionReason.emptySelection,
      );
    }

    final Set<String> selectedIds = Set<String>.from(_selectedStrokeIds);
    final List<InkStroke> removedStrokes = currentPage.strokes
        .where((InkStroke stroke) => selectedIds.contains(stroke.id))
        .toList(growable: false);
    if (removedStrokes.length != selectedIds.length) {
      return InkEditorCommandResult.rejected(
        rejectionReason: InkEditorCommandRejectionReason.objectNotFound,
        message: 'one or more selection targets are missing',
      );
    }

    final InkPage previousPage = currentPage;
    final InkPage nextPage = previousPage.copyWith(
      strokes: previousPage.strokes
          .where((InkStroke stroke) => !selectedIds.contains(stroke.id))
          .toList(growable: false),
    );
    _clearSelectedStrokeIds();
    _commitPageMutation(
      previousPage: previousPage,
      nextPage: nextPage,
      operation: 'selection.delete',
      entityIds: <String, String>{
        'documentId': _document.id,
        'pageId': nextPage.id,
      },
      payload: <String, Object?>{
        'objectIds': removedStrokes
            .map((InkStroke stroke) => stroke.id)
            .toList(growable: false),
        'operation': 'delete',
        'strokes': removedStrokes
            .map((InkStroke stroke) => stroke.toJson())
            .toList(growable: false),
      },
    );

    final List<InkEditorPublicEvent> publicEvents = <InkEditorPublicEvent>[];
    final InkEditorPublicEvent event = _createPublicEvent(
      eventName: 'selection.transformed',
      eventScope: InkEditorEventScope.document,
      entityIds: <String, String>{
        'documentId': _document.id,
        'pageId': nextPage.id,
      },
      occurredAt: _now(),
      source: source,
      documentRevision: _documentRevision,
      payload: <String, Object?>{
        'objectIds': removedStrokes
            .map((InkStroke stroke) => stroke.id)
            .toList(growable: false),
        'operation': 'delete',
        'strokes': removedStrokes
            .map((InkStroke stroke) => stroke.toJson())
            .toList(growable: false),
      },
    );
    _publishPublicEvent(publicEvents: publicEvents, event: event);

    _syncUiState();
    _bumpCanvas();

    return _buildAppliedResult(
      internalSignals: const <InkEditorInternalSignal>[],
      publicEvents: publicEvents,
      rawTraces: const <InkEditorRealtimeEvent>[],
    );
  }

  /// Erases the stroke hit by the provided position using the active mode.
  InkEditorCommandResult eraseAtPoint({
    required Offset localPosition,
    InkEraseHitProfile? hitProfile,
    String source = 'eraser',
    int? expectedDocumentRevision,
  }) {
    if (!_matchesExpectedRevision(expectedDocumentRevision)) {
      return _staleRevisionResult(expectedDocumentRevision);
    }

    final InkEraseHitProfile effectiveHitProfile =
        hitProfile ?? const InkEraseHitProfile.standard();
    final _StrokeHitTarget? hitTarget = _findStrokeHitTarget(
      page: currentPage,
      localPosition: localPosition,
      hitProfile: effectiveHitProfile,
    );
    if (hitTarget == null) {
      return InkEditorCommandResult.ignored(message: 'no stroke hit for erase');
    }

    if (_selectedEraserMode == InkEraserMode.stroke ||
        hitTarget.segmentIndex == null) {
      return eraseStroke(
        strokeId: hitTarget.stroke.id,
        source: source,
        expectedDocumentRevision: expectedDocumentRevision,
      );
    }

    return _eraseStrokeSegment(
      targetStroke: hitTarget.stroke,
      segmentIndex: hitTarget.segmentIndex!,
      hitProfile: effectiveHitProfile,
      source: source,
      expectedDocumentRevision: expectedDocumentRevision,
    );
  }

  /// Undoes the most recently committed stroke on the active page.
  InkEditorCommandResult undo({
    String source = 'toolbar',
    int? expectedDocumentRevision,
  }) {
    if (!_matchesExpectedRevision(expectedDocumentRevision)) {
      return _staleRevisionResult(expectedDocumentRevision);
    }
    final int undoIndex = _findHistoryIndex(
      historyEntries: _undoStack,
      pageId: currentPage.id,
      collaborationPeerId: _collaborationHistoryPeerId,
    );
    if (undoIndex < 0) {
      return InkEditorCommandResult.ignored(message: 'no stroke to undo');
    }

    final InkPageHistoryEntry entry = _undoStack[undoIndex];
    _replaceUndoStack(
      List<InkPageHistoryEntry>.from(_undoStack)..removeAt(undoIndex),
    );
    _document = _document.replacePage(entry.previousPage);
    _clearSelectedStrokeIds();
    _appendRedoEntry(entry);
    _incrementDocumentRevision();

    final List<InkEditorPublicEvent> publicEvents = <InkEditorPublicEvent>[];
    final InkEditorPublicEvent event = _createPublicEvent(
      eventName: 'history.undo',
      eventScope: InkEditorEventScope.document,
      entityIds: entry.entityIds,
      occurredAt: _now(),
      source: source,
      documentRevision: _documentRevision,
      payload: _historyPayload(entry: entry),
    );
    _publishPublicEvent(publicEvents: publicEvents, event: event);

    _syncUiState();
    _bumpCanvas();

    return _buildAppliedResult(
      internalSignals: const <InkEditorInternalSignal>[],
      publicEvents: publicEvents,
      rawTraces: const <InkEditorRealtimeEvent>[],
    );
  }

  /// Restores the most recently undone stroke on the active page.
  InkEditorCommandResult redo({
    String source = 'toolbar',
    int? expectedDocumentRevision,
  }) {
    if (!_matchesExpectedRevision(expectedDocumentRevision)) {
      return _staleRevisionResult(expectedDocumentRevision);
    }

    final int redoIndex = _findHistoryIndex(
      historyEntries: _redoStack,
      pageId: currentPage.id,
      collaborationPeerId: _collaborationHistoryPeerId,
    );
    if (redoIndex < 0) {
      return InkEditorCommandResult.ignored(message: 'no stroke to redo');
    }

    final InkPageHistoryEntry entry = _redoStack[redoIndex];
    _replaceRedoStack(
      List<InkPageHistoryEntry>.from(_redoStack)..removeAt(redoIndex),
    );
    _document = _document.replacePage(entry.nextPage);
    _clearSelectedStrokeIds();
    _appendUndoEntry(entry);
    _incrementDocumentRevision();

    final List<InkEditorPublicEvent> publicEvents = <InkEditorPublicEvent>[];
    final InkEditorPublicEvent event = _createPublicEvent(
      eventName: 'history.redo',
      eventScope: InkEditorEventScope.document,
      entityIds: entry.entityIds,
      occurredAt: _now(),
      source: source,
      documentRevision: _documentRevision,
      payload: _historyPayload(entry: entry),
    );
    _publishPublicEvent(publicEvents: publicEvents, event: event);

    _syncUiState();
    _bumpCanvas();

    return _buildAppliedResult(
      internalSignals: const <InkEditorInternalSignal>[],
      publicEvents: publicEvents,
      rawTraces: const <InkEditorRealtimeEvent>[],
    );
  }

  /// Erases a committed stroke from the current page.
  InkEditorCommandResult eraseStroke({
    required String strokeId,
    String source = 'eraser',
    int? expectedDocumentRevision,
  }) {
    if (!_matchesExpectedRevision(expectedDocumentRevision)) {
      return _staleRevisionResult(expectedDocumentRevision);
    }

    final InkStroke? removedStroke = _strokeById(
      page: currentPage,
      strokeId: strokeId,
    );
    if (removedStroke == null) {
      return InkEditorCommandResult.rejected(
        rejectionReason: InkEditorCommandRejectionReason.objectNotFound,
        message: 'stroke not found for erase',
      );
    }

    final InkPage previousPage = currentPage;
    final List<InkStroke> nextStrokes = previousPage.strokes
        .where((InkStroke stroke) => stroke.id != strokeId)
        .toList(growable: false);
    final InkPage nextPage = previousPage.copyWith(strokes: nextStrokes);
    _removeSelectedStrokeId(strokeId);
    _commitPageMutation(
      previousPage: previousPage,
      nextPage: nextPage,
      operation: 'stroke.erased',
      entityIds: <String, String>{
        'documentId': _document.id,
        'pageId': nextPage.id,
        'strokeId': strokeId,
      },
      payload: <String, Object?>{
        'eraseMode': InkEraserMode.stroke.toJsonValue(),
        'stroke': removedStroke.toJson(),
      },
    );

    final List<InkEditorPublicEvent> publicEvents = <InkEditorPublicEvent>[];
    final InkEditorPublicEvent event = _createPublicEvent(
      eventName: 'stroke.erased',
      eventScope: InkEditorEventScope.document,
      entityIds: <String, String>{
        'documentId': _document.id,
        'pageId': nextPage.id,
        'strokeId': strokeId,
      },
      occurredAt: _now(),
      source: source,
      documentRevision: _documentRevision,
      payload: <String, Object?>{
        'eraseMode': InkEraserMode.stroke.toJsonValue(),
        'stroke': removedStroke.toJson(),
      },
    );
    _publishPublicEvent(publicEvents: publicEvents, event: event);

    _syncUiState();
    _bumpCanvas();

    return _buildAppliedResult(
      internalSignals: const <InkEditorInternalSignal>[],
      publicEvents: publicEvents,
      rawTraces: const <InkEditorRealtimeEvent>[],
    );
  }

  /// Applies a translation transform to a selected set of strokes.
  InkEditorCommandResult transformSelection({
    required List<String> strokeIds,
    required Offset translation,
    String source = 'selection',
    int? expectedDocumentRevision,
  }) {
    if (!_matchesExpectedRevision(expectedDocumentRevision)) {
      return _staleRevisionResult(expectedDocumentRevision);
    }
    if (strokeIds.isEmpty) {
      return InkEditorCommandResult.rejected(
        rejectionReason: InkEditorCommandRejectionReason.emptySelection,
      );
    }

    final Set<String> selectedIds = strokeIds.toSet();
    final InkPage previousPage = currentPage;
    final List<InkStroke> selectedStrokes = previousPage.strokes
        .where((InkStroke stroke) => selectedIds.contains(stroke.id))
        .toList(growable: false);
    if (selectedStrokes.length != selectedIds.length) {
      return InkEditorCommandResult.rejected(
        rejectionReason: InkEditorCommandRejectionReason.objectNotFound,
        message: 'one or more selection targets are missing',
      );
    }

    final List<InkStroke> nextStrokes = previousPage.strokes
        .map((InkStroke stroke) {
          if (!selectedIds.contains(stroke.id)) {
            return stroke;
          }
          return stroke.translate(dx: translation.dx, dy: translation.dy);
        })
        .toList(growable: false);

    final InkPage nextPage = previousPage.copyWith(strokes: nextStrokes);
    _commitPageMutation(
      previousPage: previousPage,
      nextPage: nextPage,
      operation: 'selection.transformed',
      entityIds: <String, String>{
        'documentId': _document.id,
        'pageId': nextPage.id,
      },
      payload: <String, Object?>{
        'objectIds': strokeIds,
        'operation': 'translate',
        'dx': translation.dx,
        'dy': translation.dy,
      },
    );

    final List<InkEditorPublicEvent> publicEvents = <InkEditorPublicEvent>[];
    final InkEditorPublicEvent event = _createPublicEvent(
      eventName: 'selection.transformed',
      eventScope: InkEditorEventScope.document,
      entityIds: <String, String>{
        'documentId': _document.id,
        'pageId': nextPage.id,
      },
      occurredAt: _now(),
      source: source,
      documentRevision: _documentRevision,
      payload: <String, Object?>{
        'objectIds': strokeIds,
        'operation': 'translate',
        'dx': translation.dx,
        'dy': translation.dy,
      },
    );
    _publishPublicEvent(publicEvents: publicEvents, event: event);

    _syncUiState();
    _bumpCanvas();

    return _buildAppliedResult(
      internalSignals: const <InkEditorInternalSignal>[],
      publicEvents: publicEvents,
      rawTraces: const <InkEditorRealtimeEvent>[],
    );
  }

  /// Creates a new page and focuses it.
  InkEditorCommandResult createPage({
    String source = 'toolbar',
    int? expectedDocumentRevision,
  }) {
    if (!_matchesExpectedRevision(expectedDocumentRevision)) {
      return _staleRevisionResult(expectedDocumentRevision);
    }

    final String pageId = _idGenerator.newPageId(documentId: _document.id);
    final InkPage nextPage = InkPage(id: pageId, strokes: const <InkStroke>[]);
    final List<InkPage> nextPages = <InkPage>[..._document.pages, nextPage];
    _document = _document.replacePages(nextPages);
    _activePageId = pageId;
    _clearSelectedStrokeIds();
    _clearRedoStack();
    _incrementDocumentRevision();

    final List<InkEditorPublicEvent> publicEvents = <InkEditorPublicEvent>[];
    final InkEditorPublicEvent createdEvent = _createPublicEvent(
      eventName: 'page.created',
      eventScope: InkEditorEventScope.document,
      entityIds: <String, String>{'documentId': _document.id, 'pageId': pageId},
      occurredAt: _now(),
      source: source,
      documentRevision: _documentRevision,
      sequenceInMutation: 0,
      payload: <String, Object?>{
        'page': nextPage.toJson(),
        'pageOrder': _pageOrder(),
      },
    );
    _publishPublicEvent(publicEvents: publicEvents, event: createdEvent);

    if (_sessionNavigationEventsEnabled) {
      final InkEditorPublicEvent focusEvent = _createPublicEvent(
        eventName: 'page.focused',
        eventScope: InkEditorEventScope.session,
        entityIds: <String, String>{
          'documentId': _document.id,
          'pageId': pageId,
        },
        occurredAt: _now(),
        source: source,
        sequenceInMutation: 1,
        payload: _pageFocusPayload(),
      );
      _publishPublicEvent(publicEvents: publicEvents, event: focusEvent);
    }

    _syncUiState();
    _bumpCanvas();

    return _buildAppliedResult(
      internalSignals: const <InkEditorInternalSignal>[],
      publicEvents: publicEvents,
      rawTraces: const <InkEditorRealtimeEvent>[],
    );
  }

  /// Focuses an existing page.
  InkEditorCommandResult selectPage({
    required String pageId,
    String source = 'toolbar',
  }) {
    if (!_containsPage(pageId)) {
      return InkEditorCommandResult.rejected(
        rejectionReason: InkEditorCommandRejectionReason.pageNotFound,
      );
    }
    if (_activePageId == pageId) {
      return InkEditorCommandResult.ignored(message: 'page already focused');
    }

    _activePageId = pageId;
    _clearSelectedStrokeIds();
    _syncUiState();
    _bumpCanvas();

    if (!_sessionNavigationEventsEnabled) {
      return _buildAppliedResult(
        internalSignals: const <InkEditorInternalSignal>[],
        publicEvents: const <InkEditorPublicEvent>[],
        rawTraces: const <InkEditorRealtimeEvent>[],
      );
    }

    final List<InkEditorPublicEvent> publicEvents = <InkEditorPublicEvent>[];
    final InkEditorPublicEvent event = _createPublicEvent(
      eventName: 'page.focused',
      eventScope: InkEditorEventScope.session,
      entityIds: <String, String>{'documentId': _document.id, 'pageId': pageId},
      occurredAt: _now(),
      source: source,
      payload: _pageFocusPayload(),
    );
    _publishPublicEvent(publicEvents: publicEvents, event: event);

    return _buildAppliedResult(
      internalSignals: const <InkEditorInternalSignal>[],
      publicEvents: publicEvents,
      rawTraces: const <InkEditorRealtimeEvent>[],
    );
  }

  /// Deletes an existing page from the document.
  InkEditorCommandResult deletePage({
    required String pageId,
    String source = 'toolbar',
    int? expectedDocumentRevision,
  }) {
    if (!_matchesExpectedRevision(expectedDocumentRevision)) {
      return _staleRevisionResult(expectedDocumentRevision);
    }
    if (!_containsPage(pageId)) {
      return InkEditorCommandResult.rejected(
        rejectionReason: InkEditorCommandRejectionReason.pageNotFound,
      );
    }
    if (_document.pages.length == 1) {
      return InkEditorCommandResult.rejected(
        rejectionReason: InkEditorCommandRejectionReason.cannotDeleteLastPage,
      );
    }

    final List<InkPage> nextPages = _document.pages
        .where((InkPage page) => page.id != pageId)
        .toList(growable: false);
    _document = _document.replacePages(nextPages);
    if (_activePageId == pageId) {
      _activePageId = nextPages.first.id;
    }
    _clearSelectedStrokeIds();
    _clearRedoStack();
    _incrementDocumentRevision();

    final List<InkEditorPublicEvent> publicEvents = <InkEditorPublicEvent>[];
    final InkEditorPublicEvent deletedEvent = _createPublicEvent(
      eventName: 'page.deleted',
      eventScope: InkEditorEventScope.document,
      entityIds: <String, String>{'documentId': _document.id, 'pageId': pageId},
      occurredAt: _now(),
      source: source,
      documentRevision: _documentRevision,
      sequenceInMutation: 0,
      payload: <String, Object?>{'pageOrder': _pageOrder()},
    );
    _publishPublicEvent(publicEvents: publicEvents, event: deletedEvent);

    if (_sessionNavigationEventsEnabled) {
      final InkEditorPublicEvent focusEvent = _createPublicEvent(
        eventName: 'page.focused',
        eventScope: InkEditorEventScope.session,
        entityIds: <String, String>{
          'documentId': _document.id,
          'pageId': _activePageId,
        },
        occurredAt: _now(),
        source: source,
        sequenceInMutation: 1,
        payload: _pageFocusPayload(),
      );
      _publishPublicEvent(publicEvents: publicEvents, event: focusEvent);
    }

    _syncUiState();
    _bumpCanvas();

    return _buildAppliedResult(
      internalSignals: const <InkEditorInternalSignal>[],
      publicEvents: publicEvents,
      rawTraces: const <InkEditorRealtimeEvent>[],
    );
  }

  /// Reorders a page to a target index.
  InkEditorCommandResult reorderPage({
    required String pageId,
    required int targetIndex,
    String source = 'toolbar',
    int? expectedDocumentRevision,
  }) {
    if (!_matchesExpectedRevision(expectedDocumentRevision)) {
      return _staleRevisionResult(expectedDocumentRevision);
    }
    final int sourceIndex = _document.pages.indexWhere(
      (InkPage page) => page.id == pageId,
    );
    if (sourceIndex < 0) {
      return InkEditorCommandResult.rejected(
        rejectionReason: InkEditorCommandRejectionReason.pageNotFound,
      );
    }
    if (targetIndex < 0 || targetIndex >= _document.pages.length) {
      return InkEditorCommandResult.rejected(
        rejectionReason: InkEditorCommandRejectionReason.invalidPageOrder,
      );
    }
    if (sourceIndex == targetIndex) {
      return InkEditorCommandResult.ignored(message: 'page already ordered');
    }

    final List<InkPage> nextPages = List<InkPage>.from(_document.pages);
    final InkPage movedPage = nextPages.removeAt(sourceIndex);
    nextPages.insert(targetIndex, movedPage);
    _document = _document.replacePages(nextPages);
    _clearSelectedStrokeIds();
    _clearRedoStack();
    _incrementDocumentRevision();

    final List<InkEditorPublicEvent> publicEvents = <InkEditorPublicEvent>[];
    final InkEditorPublicEvent event = _createPublicEvent(
      eventName: 'page.reordered',
      eventScope: InkEditorEventScope.document,
      entityIds: <String, String>{'documentId': _document.id, 'pageId': pageId},
      occurredAt: _now(),
      source: source,
      documentRevision: _documentRevision,
      payload: <String, Object?>{
        'pageOrder': _pageOrder(),
        'targetIndex': targetIndex,
      },
    );
    _publishPublicEvent(publicEvents: publicEvents, event: event);

    _syncUiState();
    _bumpCanvas();

    return _buildAppliedResult(
      internalSignals: const <InkEditorInternalSignal>[],
      publicEvents: publicEvents,
      rawTraces: const <InkEditorRealtimeEvent>[],
    );
  }

  /// Creates a new blank document and focuses its first page.
  InkEditorCommandResult createDocument({String source = 'system'}) {
    _document = _buildEmptyDocument();
    _activePageId = _document.firstPage.id;
    _clearSelectedStrokeIds();
    _activeStroke = null;
    _clearUndoStack();
    _clearRedoStack();
    _clearAppliedEventIds();
    _documentRevision = 1;

    final List<InkEditorPublicEvent> publicEvents = <InkEditorPublicEvent>[];
    final InkEditorPublicEvent event = _createPublicEvent(
      eventName: 'document.created',
      eventScope: InkEditorEventScope.document,
      entityIds: <String, String>{'documentId': _document.id},
      occurredAt: _now(),
      source: source,
      documentRevision: _documentRevision,
      payload: <String, Object?>{
        'pageOrder': _pageOrder(),
        'metadata': _document.metadata,
      },
    );
    _publishPublicEvent(publicEvents: publicEvents, event: event);

    _syncUiState();
    _bumpCanvas();

    return _buildAppliedResult(
      internalSignals: const <InkEditorInternalSignal>[],
      publicEvents: publicEvents,
      rawTraces: const <InkEditorRealtimeEvent>[],
    );
  }

  /// Loads a document into the current editor session.
  InkEditorCommandResult loadDocument({
    required InkNoteDocument document,
    String source = 'system',
  }) {
    return _runCommand(
      command: InkEditorCommand(
        commandName: 'document.load',
        lane: EditorCommandLane.transaction,
        updateTags: const <EditorUpdateTag>{EditorUpdateTag.restore},
      ),
      action: () {
        final EditorIngressDecision<InkNoteDocument> ingressDecision =
            _authoritativeIngress.validateRestoredDocument(document: document);
        return _completeDocumentLoad(
          commandName: 'document.load',
          ingressDecision: ingressDecision,
          source: source,
        );
      },
    );
  }

  /// Loads a serialized document payload into the current editor session.
  InkEditorCommandResult loadSerializedDocument({
    required JsonMap documentJson,
    String source = 'system',
  }) {
    return _runCommand(
      command: InkEditorCommand(
        commandName: 'document.loadSerialized',
        lane: EditorCommandLane.transaction,
        updateTags: const <EditorUpdateTag>{EditorUpdateTag.restore},
      ),
      action: () {
        final EditorIngressDecision<InkNoteDocument> ingressDecision =
            _authoritativeIngress.decodeRestoredDocument(
              documentJson: documentJson,
            );
        return _completeDocumentLoad(
          commandName: 'document.loadSerialized',
          ingressDecision: ingressDecision,
          source: source,
        );
      },
    );
  }

  /// Emits a successful save lifecycle event for the current document.
  InkEditorCommandResult saveDocument({
    String source = 'save',
    int? expectedDocumentRevision,
  }) {
    if (!_matchesExpectedRevision(expectedDocumentRevision)) {
      return _staleRevisionResult(expectedDocumentRevision);
    }

    final List<InkEditorPublicEvent> publicEvents = <InkEditorPublicEvent>[];
    final InkEditorPublicEvent event = _createPublicEvent(
      eventName: 'document.saved',
      eventScope: InkEditorEventScope.document,
      entityIds: <String, String>{'documentId': _document.id},
      occurredAt: _now(),
      source: source,
      documentRevision: _documentRevision,
      payload: <String, Object?>{
        'pageCount': _document.pages.length,
        'metadata': _document.metadata,
      },
    );
    _publishPublicEvent(publicEvents: publicEvents, event: event);

    return _buildAppliedResult(
      internalSignals: const <InkEditorInternalSignal>[],
      publicEvents: publicEvents,
      rawTraces: const <InkEditorRealtimeEvent>[],
    );
  }

  /// Emits a close lifecycle event for the current document session.
  InkEditorCommandResult closeDocument({String source = 'shell'}) {
    final List<InkEditorInternalSignal> internalSignals =
        <InkEditorInternalSignal>[];
    final List<InkEditorPublicEvent> publicEvents = <InkEditorPublicEvent>[];
    final List<InkEditorRealtimeEvent> rawTraces = <InkEditorRealtimeEvent>[];
    if (_activeStroke != null) {
      final InkEditorCommandResult cancelResult = _cancelActiveStroke(
        pointerId: _activeStroke!.pointerId,
        source: source,
        lifecycleReason: 'document-closed',
      );
      internalSignals.addAll(cancelResult.internalSignals);
      publicEvents.addAll(cancelResult.publicEvents);
      rawTraces.addAll(cancelResult.rawTraces);
    }

    final InkEditorPublicEvent event = _createPublicEvent(
      eventName: 'document.closed',
      eventScope: InkEditorEventScope.session,
      entityIds: <String, String>{'documentId': _document.id},
      occurredAt: _now(),
      source: source,
      sequenceInMutation: publicEvents.length,
      payload: <String, Object?>{'pageCount': _document.pages.length},
    );
    _publishPublicEvent(publicEvents: publicEvents, event: event);

    return _buildAppliedResult(
      internalSignals: internalSignals,
      publicEvents: publicEvents,
      rawTraces: rawTraces,
    );
  }

  /// Applies a metadata patch to the current document.
  InkEditorCommandResult updateDocumentMetadata({
    required Map<String, String> metadataPatch,
    String source = 'toolbar',
    int? expectedDocumentRevision,
  }) {
    if (!_matchesExpectedRevision(expectedDocumentRevision)) {
      return _staleRevisionResult(expectedDocumentRevision);
    }
    if (metadataPatch.isEmpty) {
      return InkEditorCommandResult.ignored(message: 'metadata patch is empty');
    }

    final Map<String, String> nextMetadata = Map<String, String>.from(
      _document.metadata,
    )..addAll(metadataPatch);
    _document = _document.replaceMetadata(nextMetadata);
    _incrementDocumentRevision();

    final List<InkEditorPublicEvent> publicEvents = <InkEditorPublicEvent>[];
    final InkEditorPublicEvent event = _createPublicEvent(
      eventName: 'document.metadata.updated',
      eventScope: InkEditorEventScope.document,
      entityIds: <String, String>{'documentId': _document.id},
      occurredAt: _now(),
      source: source,
      documentRevision: _documentRevision,
      payload: <String, Object?>{
        'patch': metadataPatch,
        'metadata': _document.metadata,
      },
    );
    _publishPublicEvent(publicEvents: publicEvents, event: event);

    return _buildAppliedResult(
      internalSignals: const <InkEditorInternalSignal>[],
      publicEvents: publicEvents,
      rawTraces: const <InkEditorRealtimeEvent>[],
    );
  }

  /// Attaches a PDF background to a page.
  InkEditorCommandResult attachPdfToPage({
    required String pageId,
    required InkPdfAttachment attachment,
    String source = 'pdf',
    int? expectedDocumentRevision,
  }) {
    if (!_matchesExpectedRevision(expectedDocumentRevision)) {
      return _staleRevisionResult(expectedDocumentRevision);
    }
    if (attachment.assetId.trim().isEmpty || attachment.pageNumber < 0) {
      return InkEditorCommandResult.rejected(
        rejectionReason: InkEditorCommandRejectionReason.invalidPdfAttachment,
      );
    }

    final InkPage? page = _pageById(pageId);
    if (page == null) {
      return InkEditorCommandResult.rejected(
        rejectionReason: InkEditorCommandRejectionReason.pageNotFound,
      );
    }

    _document = _document.replacePage(page.copyWith(pdfAttachment: attachment));
    _incrementDocumentRevision();

    final List<InkEditorPublicEvent> publicEvents = <InkEditorPublicEvent>[];
    final InkEditorPublicEvent event = _createPublicEvent(
      eventName: 'pdf.attached',
      eventScope: InkEditorEventScope.document,
      entityIds: <String, String>{'documentId': _document.id, 'pageId': pageId},
      occurredAt: _now(),
      source: source,
      documentRevision: _documentRevision,
      payload: <String, Object?>{'attachment': attachment.toJson()},
    );
    _publishPublicEvent(publicEvents: publicEvents, event: event);

    _bumpCanvas();

    return _buildAppliedResult(
      internalSignals: const <InkEditorInternalSignal>[],
      publicEvents: publicEvents,
      rawTraces: const <InkEditorRealtimeEvent>[],
    );
  }

  /// Emits a PDF export lifecycle event.
  InkEditorCommandResult exportDocumentAsPdf({
    required String exportId,
    String source = 'pdf',
    int? expectedDocumentRevision,
  }) {
    if (!_matchesExpectedRevision(expectedDocumentRevision)) {
      return _staleRevisionResult(expectedDocumentRevision);
    }
    if (exportId.trim().isEmpty) {
      return InkEditorCommandResult.rejected(
        rejectionReason: InkEditorCommandRejectionReason.invalidPdfAttachment,
      );
    }

    final List<InkEditorPublicEvent> publicEvents = <InkEditorPublicEvent>[];
    final InkEditorPublicEvent event = _createPublicEvent(
      eventName: 'pdf.exported',
      eventScope: InkEditorEventScope.document,
      entityIds: <String, String>{'documentId': _document.id},
      occurredAt: _now(),
      source: source,
      documentRevision: _documentRevision,
      payload: <String, Object?>{
        'exportId': exportId,
        'pageCount': _document.pages.length,
      },
    );
    _publishPublicEvent(publicEvents: publicEvents, event: event);

    return _buildAppliedResult(
      internalSignals: const <InkEditorInternalSignal>[],
      publicEvents: publicEvents,
      rawTraces: const <InkEditorRealtimeEvent>[],
    );
  }

  /// Records sync-layer bookkeeping without mutating editor state.
  InkEditorCommandResult recordSyncDelivery({
    required String action,
    String source = 'sync',
    String? correlationId,
  }) {
    final List<InkEditorPublicEvent> publicEvents = <InkEditorPublicEvent>[];
    final InkEditorPublicEvent event = _createPublicEvent(
      eventName: 'sync.delivery.recorded',
      eventScope: InkEditorEventScope.session,
      entityIds: <String, String>{'documentId': _document.id},
      occurredAt: _now(),
      source: source,
      correlationId: correlationId,
      payload: <String, Object?>{'action': action},
    );
    _publishPublicEvent(publicEvents: publicEvents, event: event);

    return _buildAppliedResult(
      internalSignals: const <InkEditorInternalSignal>[],
      publicEvents: publicEvents,
      rawTraces: const <InkEditorRealtimeEvent>[],
    );
  }

  /// Records extension-layer bookkeeping without mutating editor state.
  InkEditorCommandResult recordExtensionCommandExecution({
    required String commandName,
    String source = 'extension',
    String? causationId,
  }) {
    final List<InkEditorPublicEvent> publicEvents = <InkEditorPublicEvent>[];
    final InkEditorPublicEvent event = _createPublicEvent(
      eventName: 'extension.command.executed',
      eventScope: InkEditorEventScope.session,
      entityIds: <String, String>{'documentId': _document.id},
      occurredAt: _now(),
      source: source,
      causationId: causationId,
      payload: <String, Object?>{'commandName': commandName},
    );
    _publishPublicEvent(publicEvents: publicEvents, event: event);

    return _buildAppliedResult(
      internalSignals: const <InkEditorInternalSignal>[],
      publicEvents: publicEvents,
      rawTraces: const <InkEditorRealtimeEvent>[],
    );
  }

  /// Applies a previously authored core event to the editor state.
  InkEditorCommandResult applyAuthoritativeEvent({
    required InkEditorPublicEvent event,
  }) {
    return _runCommand(
      command: InkEditorCommand(
        commandName: 'authoritative.apply',
        lane: EditorCommandLane.transaction,
        updateTags: const <EditorUpdateTag>{
          EditorUpdateTag.authoritativeReplay,
        },
      ),
      metadata: <String, Object?>{'eventId': event.eventId},
      action: () {
        if (event.eventName.startsWith('sync.') ||
            event.eventName.startsWith('extension.')) {
          return InkEditorCommandResult.rejected(
            rejectionReason:
                InkEditorCommandRejectionReason.unsupportedAuthoritativeEvent,
            message: 'integration events cannot mutate editor state directly',
          );
        }

        final EditorIngressDecision<InkEditorPublicEvent> ingressDecision =
            _authoritativeIngress.validateAuthoritativeEvent(
              event: event,
              expectedSessionId: _sessionId,
              expectedDocumentId: _document.id,
            );
        if (!ingressDecision.isAccepted) {
          final InkEditorCommandRejectionReason rejectionReason =
              switch (ingressDecision.rejectionCode) {
                EditorIngressRejectionCode.wrongSession =>
                  InkEditorCommandRejectionReason.wrongSession,
                EditorIngressRejectionCode.wrongDocument =>
                  InkEditorCommandRejectionReason.wrongDocument,
                EditorIngressRejectionCode.unsupportedSchemaVersion =>
                  InkEditorCommandRejectionReason.invalidSchemaVersion,
                null =>
                  InkEditorCommandRejectionReason.unsupportedAuthoritativeEvent,
              };
          return _diagnosticRejectedResult(
            commandName: 'authoritative.apply',
            rejectionReason: rejectionReason,
            message:
                ingressDecision.message ??
                'authoritative envelope validation failed',
            eventId: event.eventId,
          );
        }
        final InkEditorCommandResult result =
            _applyValidatedAuthoritativeEventSafely(
              event: event,
              commandName: 'authoritative.apply',
            );

        if (result.isApplied) {
          _syncUiState();
          _bumpCanvas();
        }
        return result;
      },
    );
  }

  /// Applies a validated authoritative batch with one projection flush.
  InkEditorCommandResult applyAuthoritativeEvents({
    required List<InkEditorPublicEvent> events,
  }) {
    return _runCommand(
      command: InkEditorCommand(
        commandName: 'authoritative.applyBatch',
        lane: EditorCommandLane.transaction,
        updateTags: const <EditorUpdateTag>{
          EditorUpdateTag.authoritativeReplay,
          EditorUpdateTag.batch,
        },
      ),
      metadata: <String, Object?>{
        if (events.isNotEmpty) 'eventId': events.first.eventId,
      },
      action: () {
        if (events.isEmpty) {
          return InkEditorCommandResult.ignored(
            message: 'authoritative batch is empty',
          );
        }

        final List<InkEditorInternalSignal> internalSignals =
            <InkEditorInternalSignal>[];
        final List<InkEditorPublicEvent> publicEvents =
            <InkEditorPublicEvent>[];
        final List<InkEditorRealtimeEvent> rawTraces =
            <InkEditorRealtimeEvent>[];

        for (final InkEditorPublicEvent event in events) {
          final EditorIngressDecision<InkEditorPublicEvent> ingressDecision =
              _authoritativeIngress.validateAuthoritativeEvent(
                event: event,
                expectedSessionId: _sessionId,
                expectedDocumentId: _document.id,
              );
          if (!ingressDecision.isAccepted) {
            final InkEditorCommandRejectionReason
            rejectionReason = switch (ingressDecision.rejectionCode) {
              EditorIngressRejectionCode.wrongSession =>
                InkEditorCommandRejectionReason.wrongSession,
              EditorIngressRejectionCode.wrongDocument =>
                InkEditorCommandRejectionReason.wrongDocument,
              EditorIngressRejectionCode.unsupportedSchemaVersion =>
                InkEditorCommandRejectionReason.invalidSchemaVersion,
              null =>
                InkEditorCommandRejectionReason.unsupportedAuthoritativeEvent,
            };
            return _diagnosticRejectedResult(
              commandName: 'authoritative.applyBatch',
              rejectionReason: rejectionReason,
              message:
                  ingressDecision.message ??
                  'authoritative envelope validation failed',
              eventId: event.eventId,
            );
          }

          final InkEditorCommandResult result =
              _applyValidatedAuthoritativeEventSafely(
                event: event,
                commandName: 'authoritative.applyBatch',
              );
          if (!result.isApplied) {
            return result;
          }
          internalSignals.addAll(result.internalSignals);
          publicEvents.addAll(result.publicEvents);
          rawTraces.addAll(result.rawTraces);
        }

        _syncUiState();
        _bumpCanvas();
        return _buildAppliedResult(
          internalSignals: internalSignals,
          publicEvents: publicEvents,
          rawTraces: rawTraces,
        );
      },
    );
  }

  InkEditorCommandResult _completeDocumentLoad({
    required String commandName,
    required EditorIngressDecision<InkNoteDocument> ingressDecision,
    required String source,
  }) {
    if (!ingressDecision.isAccepted) {
      return _rejectedRestoreIngressResult(
        commandName: commandName,
        ingressDecision: ingressDecision,
      );
    }

    final InkNoteDocument acceptedDocument = ingressDecision.value!;
    _document = acceptedDocument;
    _activePageId = acceptedDocument.firstPage.id;
    _clearSelectedStrokeIds();
    _activeStroke = null;
    _commitLedger = _commitLedger.resetForDocumentReplacement(
      nextDocumentRevision: 0,
    );

    final List<InkEditorPublicEvent> publicEvents = <InkEditorPublicEvent>[];
    final InkEditorPublicEvent event = _createPublicEvent(
      eventName: 'document.loaded',
      eventScope: InkEditorEventScope.session,
      entityIds: <String, String>{'documentId': _document.id},
      occurredAt: _now(),
      source: source,
      payload: <String, Object?>{
        'pageCount': _document.pages.length,
        'metadata': _document.metadata,
      },
    );
    _publishPublicEvent(publicEvents: publicEvents, event: event);

    _syncUiState();
    _bumpCanvas();

    return _buildAppliedResult(
      internalSignals: const <InkEditorInternalSignal>[],
      publicEvents: publicEvents,
      rawTraces: const <InkEditorRealtimeEvent>[],
    );
  }

  InkEditorCommandResult _rejectedRestoreIngressResult({
    required String commandName,
    required EditorIngressDecision<InkNoteDocument> ingressDecision,
  }) {
    final InkEditorCommandRejectionReason rejectionReason =
        ingressDecision.rejectionCode ==
            EditorIngressRejectionCode.unsupportedSchemaVersion
        ? InkEditorCommandRejectionReason.invalidSchemaVersion
        : InkEditorCommandRejectionReason.unsupportedAuthoritativeEvent;
    return _diagnosticRejectedResult(
      commandName: commandName,
      rejectionReason: rejectionReason,
      message: ingressDecision.message ?? 'restore payload was rejected',
    );
  }

  InkEditorCommandResult _applyValidatedAuthoritativeEventSafely({
    required InkEditorPublicEvent event,
    required String commandName,
  }) {
    final JsonDecodeResult<InkEditorCommandResult> decodeResult =
        guardedJsonDecode<InkEditorCommandResult>(
          decode: () => _applyValidatedAuthoritativeEvent(event),
          malformedMessage: 'authoritative event payload is malformed',
        );
    if (!decodeResult.isSuccess) {
      return _diagnosticRejectedResult(
        commandName: commandName,
        rejectionReason:
            InkEditorCommandRejectionReason.unsupportedAuthoritativeEvent,
        message: decodeResult.message!,
        eventId: event.eventId,
      );
    }
    return decodeResult.value!;
  }

  /// Releases editor resources owned by the controller.
  void dispose() {
    _lifecyclePhase = InkEditorLifecyclePhase.closing;
    _activeStroke = null;
    _traceRecorder.close();
    _uiStateNotifier.dispose();
    _canvasRevisionNotifier.dispose();
    if (_ownsEventRuntime) {
      _eventRuntime.dispose();
    }
    _lifecyclePhase = InkEditorLifecyclePhase.disposed;
  }

  InkEditorCommandResult _applyValidatedAuthoritativeEvent(
    InkEditorPublicEvent event,
  ) {
    if (_appliedEventIds.contains(event.eventId)) {
      return InkEditorCommandResult.rejected(
        rejectionReason:
            InkEditorCommandRejectionReason.duplicateAuthoritativeEvent,
      );
    }
    if (event.documentRevision != null &&
        event.documentRevision! < _documentRevision) {
      return InkEditorCommandResult.rejected(
        rejectionReason: InkEditorCommandRejectionReason.staleRevision,
      );
    }

    return switch (event.eventName) {
      'stroke.committed' => _applyAuthoritativeStrokeCommitted(event),
      'history.undo' => _applyAuthoritativeHistoryUndo(event),
      'history.redo' => _applyAuthoritativeHistoryRedo(event),
      'tool.selected' => _applyAuthoritativeToolSelection(event),
      'tool.state.changed' => _applyAuthoritativeToolStateChanged(event),
      'selection.changed' => _publishAuthoritativeSessionEvent(event),
      'page.focused' => _applyAuthoritativePageFocus(event),
      'page.created' => _applyAuthoritativePageCreated(event),
      'page.deleted' => _applyAuthoritativePageDeleted(event),
      'page.reordered' => _applyAuthoritativePageReordered(event),
      'stroke.erased' => _applyAuthoritativeStrokeErased(event),
      'selection.transformed' => _applyAuthoritativeSelectionTransformed(event),
      'document.metadata.updated' => _applyAuthoritativeDocumentMetadataUpdate(
        event,
      ),
      'pdf.attached' => _applyAuthoritativePdfAttached(event),
      'document.saved' => _publishAuthoritativeNoOpEvent(event),
      'pdf.exported' => _publishAuthoritativeNoOpEvent(event),
      _ => InkEditorCommandResult.rejected(
        rejectionReason:
            InkEditorCommandRejectionReason.unsupportedAuthoritativeEvent,
        message: 'unsupported authoritative event ${event.eventName}',
      ),
    };
  }

  InkEditorCommandResult _applyAuthoritativeStrokeCommitted(
    InkEditorPublicEvent event,
  ) {
    final String? pageId = event.entityIds['pageId'];
    if (pageId == null) {
      return InkEditorCommandResult.rejected(
        rejectionReason:
            InkEditorCommandRejectionReason.unsupportedAuthoritativeEvent,
      );
    }
    final InkPage? page = _pageById(pageId);
    if (page == null) {
      return InkEditorCommandResult.rejected(
        rejectionReason: InkEditorCommandRejectionReason.pageNotFound,
      );
    }
    final Object? strokeJson = event.payload['stroke'];
    if (strokeJson is! Map<Object?, Object?>) {
      return InkEditorCommandResult.rejected(
        rejectionReason:
            InkEditorCommandRejectionReason.unsupportedAuthoritativeEvent,
      );
    }

    final InkStroke stroke = InkStroke.fromJson(
      Map<String, Object?>.from(strokeJson),
    );
    if (page.strokes.any((InkStroke existing) => existing.id == stroke.id)) {
      return InkEditorCommandResult.rejected(
        rejectionReason:
            InkEditorCommandRejectionReason.duplicateAuthoritativeEvent,
      );
    }

    _document = _document.replacePage(page.appendStroke(stroke));
    _documentRevision = event.documentRevision ?? _documentRevision;

    return _publishAuthoritativeDocumentEvent(event);
  }

  InkEditorCommandResult _applyAuthoritativeHistoryUndo(
    InkEditorPublicEvent event,
  ) {
    final Object? previousPageValue = event.payload['previousPage'];
    if (previousPageValue is Map<Object?, Object?>) {
      final InkPage previousPage = InkPage.fromJson(
        Map<String, Object?>.from(previousPageValue),
      );
      _document = _document.replacePage(previousPage);
      _documentRevision = event.documentRevision ?? _documentRevision;
      _clearSelectedStrokeIds();
      return _publishAuthoritativeDocumentEvent(event);
    }

    final String? pageId = event.entityIds['pageId'];
    final String? strokeId = event.entityIds['strokeId'];
    if (pageId == null || strokeId == null) {
      return InkEditorCommandResult.rejected(
        rejectionReason:
            InkEditorCommandRejectionReason.unsupportedAuthoritativeEvent,
      );
    }
    final InkPage? page = _pageById(pageId);
    if (page == null) {
      return InkEditorCommandResult.rejected(
        rejectionReason: InkEditorCommandRejectionReason.pageNotFound,
      );
    }
    final InkStroke? removedStroke = _strokeById(
      page: page,
      strokeId: strokeId,
    );
    if (removedStroke == null) {
      return InkEditorCommandResult.rejected(
        rejectionReason: InkEditorCommandRejectionReason.objectNotFound,
      );
    }

    final List<InkStroke> nextStrokes = page.strokes
        .where((InkStroke stroke) => stroke.id != strokeId)
        .toList(growable: false);
    _document = _document.replacePage(page.copyWith(strokes: nextStrokes));
    _documentRevision = event.documentRevision ?? _documentRevision;

    return _publishAuthoritativeDocumentEvent(event);
  }

  InkEditorCommandResult _applyAuthoritativeHistoryRedo(
    InkEditorPublicEvent event,
  ) {
    final Object? nextPageValue = event.payload['nextPage'];
    if (nextPageValue is Map<Object?, Object?>) {
      final InkPage nextPage = InkPage.fromJson(
        Map<String, Object?>.from(nextPageValue),
      );
      _document = _document.replacePage(nextPage);
      _documentRevision = event.documentRevision ?? _documentRevision;
      _clearSelectedStrokeIds();
      return _publishAuthoritativeDocumentEvent(event);
    }

    return _applyAuthoritativeStrokeCommitted(event);
  }

  /// Applies an authoritative stroke erase event to the current document.
  InkEditorCommandResult _applyAuthoritativeStrokeErased(
    InkEditorPublicEvent event,
  ) {
    final String? pageId = event.entityIds['pageId'];
    final String? strokeId = event.entityIds['strokeId'];
    if (pageId == null || strokeId == null) {
      return InkEditorCommandResult.rejected(
        rejectionReason:
            InkEditorCommandRejectionReason.unsupportedAuthoritativeEvent,
      );
    }
    final InkPage? page = _pageById(pageId);
    if (page == null) {
      return InkEditorCommandResult.rejected(
        rejectionReason: InkEditorCommandRejectionReason.pageNotFound,
      );
    }
    final int strokeIndex = page.strokes.indexWhere(
      (InkStroke stroke) => stroke.id == strokeId,
    );
    if (strokeIndex < 0) {
      return InkEditorCommandResult.rejected(
        rejectionReason: InkEditorCommandRejectionReason.objectNotFound,
      );
    }
    final String? eraseModeValue = event.payload['eraseMode'] as String?;
    final InkEraserMode eraseMode = eraseModeValue == null
        ? InkEraserMode.stroke
        : inkEraserModeFromJson(eraseModeValue);
    if (eraseMode == InkEraserMode.segment) {
      final Object? replacementValue = event.payload['replacementStrokes'];
      if (replacementValue is! List<Object?>) {
        return InkEditorCommandResult.rejected(
          rejectionReason:
              InkEditorCommandRejectionReason.unsupportedAuthoritativeEvent,
        );
      }
      final List<InkStroke> replacementStrokes = <InkStroke>[];
      for (final Object? value in replacementValue) {
        if (value is! Map<Object?, Object?>) {
          return InkEditorCommandResult.rejected(
            rejectionReason:
                InkEditorCommandRejectionReason.unsupportedAuthoritativeEvent,
          );
        }
        replacementStrokes.add(
          InkStroke.fromJson(Map<String, Object?>.from(value)),
        );
      }
      final List<InkStroke> nextStrokes = <InkStroke>[
        ...page.strokes.take(strokeIndex),
        ...replacementStrokes,
        ...page.strokes.skip(strokeIndex + 1),
      ];
      _document = _document.replacePage(page.copyWith(strokes: nextStrokes));
    } else {
      final List<InkStroke> nextStrokes = page.strokes
          .where((InkStroke stroke) => stroke.id != strokeId)
          .toList(growable: false);
      _document = _document.replacePage(page.copyWith(strokes: nextStrokes));
    }
    _documentRevision = event.documentRevision ?? _documentRevision;
    _clearSelectedStrokeIds();

    return _publishAuthoritativeDocumentEvent(event);
  }

  /// Applies an authoritative selection transform event to the current document.
  InkEditorCommandResult _applyAuthoritativeSelectionTransformed(
    InkEditorPublicEvent event,
  ) {
    final String? pageId = event.entityIds['pageId'];
    if (pageId == null) {
      return InkEditorCommandResult.rejected(
        rejectionReason: InkEditorCommandRejectionReason.pageNotFound,
      );
    }
    final InkPage? page = _pageById(pageId);
    if (page == null) {
      return InkEditorCommandResult.rejected(
        rejectionReason: InkEditorCommandRejectionReason.pageNotFound,
      );
    }

    final Object? objectIdsValue = event.payload['objectIds'];
    if (objectIdsValue is! List<Object?>) {
      return InkEditorCommandResult.rejected(
        rejectionReason:
            InkEditorCommandRejectionReason.unsupportedAuthoritativeEvent,
      );
    }
    final List<String> strokeIds = <String>[];
    for (final Object? value in objectIdsValue) {
      if (value is! String) {
        return InkEditorCommandResult.rejected(
          rejectionReason:
              InkEditorCommandRejectionReason.unsupportedAuthoritativeEvent,
        );
      }
      strokeIds.add(value);
    }
    if (strokeIds.isEmpty) {
      return InkEditorCommandResult.rejected(
        rejectionReason: InkEditorCommandRejectionReason.emptySelection,
      );
    }

    final String? operation = event.payload['operation'] as String?;
    final Set<String> selectedIds = strokeIds.toSet();
    final List<InkStroke> selectedStrokes = page.strokes
        .where((InkStroke stroke) => selectedIds.contains(stroke.id))
        .toList(growable: false);
    if (selectedStrokes.length != selectedIds.length) {
      return InkEditorCommandResult.rejected(
        rejectionReason: InkEditorCommandRejectionReason.objectNotFound,
      );
    }

    late final List<InkStroke> nextStrokes;
    if (operation == 'translate') {
      final Object? dxValue = event.payload['dx'];
      final Object? dyValue = event.payload['dy'];
      if (dxValue is! num || dyValue is! num) {
        return InkEditorCommandResult.rejected(
          rejectionReason:
              InkEditorCommandRejectionReason.unsupportedAuthoritativeEvent,
        );
      }
      nextStrokes = page.strokes
          .map((InkStroke stroke) {
            if (!selectedIds.contains(stroke.id)) {
              return stroke;
            }
            return stroke.translate(
              dx: dxValue.toDouble(),
              dy: dyValue.toDouble(),
            );
          })
          .toList(growable: false);
    } else if (operation == 'delete') {
      nextStrokes = page.strokes
          .where((InkStroke stroke) => !selectedIds.contains(stroke.id))
          .toList(growable: false);
    } else {
      return InkEditorCommandResult.rejected(
        rejectionReason:
            InkEditorCommandRejectionReason.unsupportedAuthoritativeEvent,
      );
    }
    _document = _document.replacePage(page.copyWith(strokes: nextStrokes));
    _documentRevision = event.documentRevision ?? _documentRevision;
    _clearSelectedStrokeIds();

    return _publishAuthoritativeDocumentEvent(event);
  }

  InkEditorCommandResult _applyAuthoritativeToolSelection(
    InkEditorPublicEvent event,
  ) {
    final String? toolValue = event.payload['tool'] as String?;
    if (toolValue == null) {
      return InkEditorCommandResult.rejected(
        rejectionReason:
            InkEditorCommandRejectionReason.unsupportedAuthoritativeEvent,
      );
    }
    _selectedTool = inkToolFromJson(toolValue);
    if (_toolSupportsStrokeInput(_selectedTool)) {
      final Object? brushValue = event.payload['brushSnapshot'];
      if (brushValue is Map<Object?, Object?>) {
        _selectedBrushStyle = InkBrushStyle.fromJson(
          Map<String, Object?>.from(brushValue),
        );
        _rememberBrushStyle(_selectedBrushStyle);
      } else {
        _selectedBrushStyle = _retainedBrushStyleForTool(_selectedTool);
      }
    }
    final String? eraserModeValue = event.payload['eraserMode'] as String?;
    if (eraserModeValue != null) {
      _selectedEraserMode = inkEraserModeFromJson(eraserModeValue);
    }

    return _publishAuthoritativeSessionEvent(event);
  }

  InkEditorCommandResult _applyAuthoritativeToolStateChanged(
    InkEditorPublicEvent event,
  ) {
    final String? toolValue = event.payload['tool'] as String?;
    if (toolValue == null) {
      return InkEditorCommandResult.rejected(
        rejectionReason:
            InkEditorCommandRejectionReason.unsupportedAuthoritativeEvent,
      );
    }
    final InkTool tool = inkToolFromJson(toolValue);
    if (_toolSupportsStrokeInput(tool)) {
      final Object? brushValue = event.payload['brushSnapshot'];
      if (brushValue is Map<Object?, Object?>) {
        final InkBrushStyle brushStyle = InkBrushStyle.fromJson(
          Map<String, Object?>.from(brushValue),
        );
        _rememberBrushStyle(brushStyle);
        if (_selectedTool == tool) {
          _selectedBrushStyle = brushStyle;
        }
      }
    }
    final String? eraserModeValue = event.payload['eraserMode'] as String?;
    if (eraserModeValue != null) {
      _selectedEraserMode = inkEraserModeFromJson(eraserModeValue);
    }

    return _publishAuthoritativeSessionEvent(event);
  }

  InkEditorCommandResult _applyAuthoritativePageFocus(
    InkEditorPublicEvent event,
  ) {
    final String? pageId = event.entityIds['pageId'];
    if (pageId == null || !_containsPage(pageId)) {
      return InkEditorCommandResult.rejected(
        rejectionReason: InkEditorCommandRejectionReason.pageNotFound,
      );
    }
    _activePageId = pageId;
    _clearSelectedStrokeIds();

    return _publishAuthoritativeSessionEvent(event);
  }

  InkEditorCommandResult _applyAuthoritativePageCreated(
    InkEditorPublicEvent event,
  ) {
    final Object? pageJson = event.payload['page'];
    if (pageJson is! Map<Object?, Object?>) {
      return InkEditorCommandResult.rejected(
        rejectionReason:
            InkEditorCommandRejectionReason.unsupportedAuthoritativeEvent,
      );
    }
    final InkPage page = InkPage.fromJson(Map<String, Object?>.from(pageJson));
    if (_containsPage(page.id)) {
      return InkEditorCommandResult.rejected(
        rejectionReason:
            InkEditorCommandRejectionReason.duplicateAuthoritativeEvent,
      );
    }
    _document = _document.replacePages(<InkPage>[..._document.pages, page]);
    _documentRevision = event.documentRevision ?? _documentRevision;
    _clearSelectedStrokeIds();

    return _publishAuthoritativeDocumentEvent(event);
  }

  InkEditorCommandResult _applyAuthoritativePageDeleted(
    InkEditorPublicEvent event,
  ) {
    final String? pageId = event.entityIds['pageId'];
    if (pageId == null || !_containsPage(pageId)) {
      return InkEditorCommandResult.rejected(
        rejectionReason: InkEditorCommandRejectionReason.pageNotFound,
      );
    }
    final List<InkPage> nextPages = _document.pages
        .where((InkPage page) => page.id != pageId)
        .toList(growable: false);
    if (nextPages.isEmpty) {
      return InkEditorCommandResult.rejected(
        rejectionReason: InkEditorCommandRejectionReason.cannotDeleteLastPage,
      );
    }
    _document = _document.replacePages(nextPages);
    if (_activePageId == pageId) {
      _activePageId = nextPages.first.id;
    }
    _documentRevision = event.documentRevision ?? _documentRevision;

    return _publishAuthoritativeDocumentEvent(event);
  }

  InkEditorCommandResult _applyAuthoritativePageReordered(
    InkEditorPublicEvent event,
  ) {
    final Object? pageOrderValue = event.payload['pageOrder'];
    if (pageOrderValue is! List<Object?>) {
      return InkEditorCommandResult.rejected(
        rejectionReason:
            InkEditorCommandRejectionReason.unsupportedAuthoritativeEvent,
      );
    }

    final List<String> pageOrder = pageOrderValue
        .map((Object? value) => value as String)
        .toList(growable: false);
    if (!_isValidPageOrder(pageOrder: pageOrder)) {
      return InkEditorCommandResult.rejected(
        rejectionReason: InkEditorCommandRejectionReason.invalidPageOrder,
      );
    }

    final Map<String, InkPage> pageLookup = <String, InkPage>{
      for (final InkPage page in _document.pages) page.id: page,
    };
    final List<InkPage> nextPages = <InkPage>[];
    for (final String pageId in pageOrder) {
      final InkPage? page = pageLookup[pageId];
      if (page == null) {
        return InkEditorCommandResult.rejected(
          rejectionReason: InkEditorCommandRejectionReason.invalidPageOrder,
        );
      }
      nextPages.add(page);
    }

    _document = _document.replacePages(nextPages);
    _documentRevision = event.documentRevision ?? _documentRevision;

    return _publishAuthoritativeDocumentEvent(event);
  }

  InkEditorCommandResult _applyAuthoritativeDocumentMetadataUpdate(
    InkEditorPublicEvent event,
  ) {
    final Object? metadataValue = event.payload['metadata'];
    if (metadataValue is! Map<Object?, Object?>) {
      return InkEditorCommandResult.rejected(
        rejectionReason:
            InkEditorCommandRejectionReason.unsupportedAuthoritativeEvent,
      );
    }
    final Map<String, String> metadata = Map<String, String>.from(
      Map<String, Object?>.from(metadataValue),
    );
    _document = _document.replaceMetadata(metadata);
    _documentRevision = event.documentRevision ?? _documentRevision;

    return _publishAuthoritativeDocumentEvent(event);
  }

  InkEditorCommandResult _applyAuthoritativePdfAttached(
    InkEditorPublicEvent event,
  ) {
    final String? pageId = event.entityIds['pageId'];
    if (pageId == null) {
      return InkEditorCommandResult.rejected(
        rejectionReason: InkEditorCommandRejectionReason.pageNotFound,
      );
    }
    final InkPage? page = _pageById(pageId);
    if (page == null) {
      return InkEditorCommandResult.rejected(
        rejectionReason: InkEditorCommandRejectionReason.pageNotFound,
      );
    }
    final Object? attachmentValue = event.payload['attachment'];
    if (attachmentValue is! Map<Object?, Object?>) {
      return InkEditorCommandResult.rejected(
        rejectionReason:
            InkEditorCommandRejectionReason.unsupportedAuthoritativeEvent,
      );
    }
    final InkPdfAttachment attachment = InkPdfAttachment.fromJson(
      Map<String, Object?>.from(attachmentValue),
    );
    _document = _document.replacePage(page.copyWith(pdfAttachment: attachment));
    _documentRevision = event.documentRevision ?? _documentRevision;

    return _publishAuthoritativeDocumentEvent(event);
  }

  InkEditorCommandResult _publishAuthoritativeNoOpEvent(
    InkEditorPublicEvent event,
  ) {
    if (event.documentRevision != null) {
      _documentRevision = event.documentRevision!;
    }
    if (event.eventScope == InkEditorEventScope.document) {
      return _publishAuthoritativeDocumentEvent(event);
    }
    return _publishAuthoritativeSessionEvent(event);
  }

  InkEditorCommandResult _publishAuthoritativeDocumentEvent(
    InkEditorPublicEvent event,
  ) {
    final List<InkEditorPublicEvent> publicEvents = <InkEditorPublicEvent>[];
    _publishPublicEvent(publicEvents: publicEvents, event: event);
    return _buildAppliedResult(
      internalSignals: const <InkEditorInternalSignal>[],
      publicEvents: publicEvents,
      rawTraces: const <InkEditorRealtimeEvent>[],
    );
  }

  InkEditorCommandResult _publishAuthoritativeSessionEvent(
    InkEditorPublicEvent event,
  ) {
    final List<InkEditorPublicEvent> publicEvents = <InkEditorPublicEvent>[];
    _publishPublicEvent(publicEvents: publicEvents, event: event);
    return _buildAppliedResult(
      internalSignals: const <InkEditorInternalSignal>[],
      publicEvents: publicEvents,
      rawTraces: const <InkEditorRealtimeEvent>[],
    );
  }

  InkEditorCommandResult _cancelActiveStroke({
    required int pointerId,
    required String source,
    required String lifecycleReason,
  }) {
    final InkActiveStrokeSession? activeStroke = _activeStroke;
    if (activeStroke == null) {
      return InkEditorCommandResult.ignored(message: 'no active stroke');
    }

    final List<InkEditorInternalSignal> internalSignals =
        <InkEditorInternalSignal>[];
    final List<InkEditorPublicEvent> publicEvents = <InkEditorPublicEvent>[];
    final List<InkEditorRealtimeEvent> rawTraces = <InkEditorRealtimeEvent>[];

    _activeStroke = null;
    final InkEditorInternalSignal signal = InkEditorInternalSignal(
      type: InkEditorInternalSignalType.activeStrokeCleared,
      pointerId: pointerId,
      activePointCount: 0,
    );
    _publishInternalSignal(internalSignals: internalSignals, signal: signal);

    final InkStrokePoint lastPoint = activeStroke.points.last;
    _publishRawTraceIfEnabled(
      rawTraces: rawTraces,
      activeStroke: activeStroke,
      phase: InkEditorRealtimeEventPhase.cancelled,
      sampleIndex: activeStroke.points.length - 1,
      source: source,
      point: lastPoint,
    );

    if (_sessionLifecycleEventsEnabled) {
      final InkEditorPublicEvent event = _createPublicEvent(
        eventName: 'stroke.cancelled',
        eventScope: InkEditorEventScope.session,
        entityIds: <String, String>{
          'documentId': _document.id,
          'pageId': currentPage.id,
        },
        occurredAt: _now(),
        source: source,
        payload: <String, Object?>{
          'tool': activeStroke.brushStyle.tool.toJsonValue(),
          'reason': lifecycleReason,
        },
      );
      _publishPublicEvent(publicEvents: publicEvents, event: event);
    }

    _syncUiState();
    _bumpCanvas();

    return _buildAppliedResult(
      internalSignals: internalSignals,
      publicEvents: publicEvents,
      rawTraces: rawTraces,
    );
  }

  InkEditorPublicEvent _createPublicEvent({
    required String eventName,
    required InkEditorEventScope eventScope,
    required Map<String, String> entityIds,
    required DateTime occurredAt,
    required String source,
    required Map<String, Object?> payload,
    int? documentRevision,
    int sequenceInMutation = 0,
    String? eventId,
    String? actorId,
    String? sessionId,
    String? causationId,
    String? correlationId,
  }) {
    return InkEditorPublicEvent(
      eventId: eventId ?? _nextEventId(),
      eventName: eventName,
      eventVersion: 2,
      eventScope: eventScope,
      entityIds: entityIds,
      occurredAt: occurredAt,
      source: source,
      documentRevision: documentRevision,
      sequenceInMutation: sequenceInMutation,
      actorId: actorId ?? this.actorId,
      sessionId: sessionId ?? _sessionId,
      causationId: causationId,
      correlationId: correlationId,
      payload: payload,
    );
  }

  String _nextEventId() {
    _eventCounter += 1;
    return 'event-${_now().microsecondsSinceEpoch}--$_eventCounter';
  }

  InkStrokePoint _buildPoint({
    required Offset localPosition,
    required Duration timeOffset,
    required InkInputPolicyDecision decision,
    required double pressure,
    required double tilt,
    required double orientation,
  }) {
    return InkStrokePoint(
      x: localPosition.dx,
      y: localPosition.dy,
      timeOffset: timeOffset,
      pressure: decision.preservesStylusMetrics ? pressure : null,
      tilt: decision.preservesStylusMetrics ? tilt : null,
      orientation: decision.preservesStylusMetrics ? orientation : null,
    );
  }

  String _sourceForDecision(InkInputPolicyDecision decision) {
    return decision.eventSource;
  }

  bool _matchesExpectedRevision(int? expectedDocumentRevision) {
    return expectedDocumentRevision == null ||
        expectedDocumentRevision == _documentRevision;
  }

  InkEditorCommandResult _staleRevisionResult(int? expectedDocumentRevision) {
    return InkEditorCommandResult.rejected(
      rejectionReason: InkEditorCommandRejectionReason.staleRevision,
      message:
          'expected revision $expectedDocumentRevision but found $_documentRevision',
    );
  }

  InkBrushStyle _retainedBrushStyleForTool(InkTool tool) {
    return _retainedBrushStyles[tool] ?? _defaultBrushStyleForTool(tool);
  }

  void _rememberBrushStyle(InkBrushStyle brushStyle) {
    if (_toolSupportsStrokeInput(brushStyle.tool)) {
      _replaceRetainedBrushStyles(<InkTool, InkBrushStyle>{
        ..._retainedBrushStyles,
        brushStyle.tool: brushStyle,
      });
    }
  }

  InkBrushStyle _resolveBrushStyleForActiveTool() {
    if (_selectedBrushStyle.tool == _selectedTool) {
      return _selectedBrushStyle;
    }
    return _retainedBrushStyleForTool(_selectedTool);
  }

  bool _containsPage(String pageId) {
    return _document.pages.any((InkPage page) => page.id == pageId);
  }

  InkPage? _pageById(String pageId) {
    for (final InkPage page in _document.pages) {
      if (page.id == pageId) {
        return page;
      }
    }
    return null;
  }

  InkStroke? _strokeById({required InkPage page, required String strokeId}) {
    for (final InkStroke stroke in page.strokes) {
      if (stroke.id == strokeId) {
        return stroke;
      }
    }
    return null;
  }

  List<String> _pageOrder() {
    return _document.pages.map((InkPage page) => page.id).toList();
  }

  /// Builds the stable payload for a session-scoped page focus event.
  JsonMap _pageFocusPayload() {
    return <String, Object?>{
      'pageOrder': _pageOrder(),
      'selectionContext': _selectionContextPayload(),
    };
  }

  /// Builds an explicit empty selection payload for page focus events.
  JsonMap _selectionContextPayload() {
    return <String, Object?>{
      'selectedObjectIds': selectedStrokeIds,
      'mode': _selectedStrokeIds.isEmpty ? 'none' : 'stroke',
    };
  }

  /// Returns whether a replayed page order is a one-to-one page permutation.
  bool _isValidPageOrder({required List<String> pageOrder}) {
    if (pageOrder.length != _document.pages.length) {
      return false;
    }

    final Set<String> currentIds = _document.pages
        .map((InkPage page) => page.id)
        .toSet();
    final Set<String> nextIds = pageOrder.toSet();
    if (nextIds.length != pageOrder.length) {
      return false;
    }

    return setEquals<String>(currentIds, nextIds);
  }

  int _findHistoryIndex({
    required List<InkPageHistoryEntry> historyEntries,
    required String pageId,
    String? collaborationPeerId,
  }) {
    for (int index = historyEntries.length - 1; index >= 0; index -= 1) {
      final InkPageHistoryEntry entry = historyEntries[index];
      if (entry.pageId != pageId) {
        continue;
      }
      if (collaborationPeerId != null &&
          (entry.originPeerId != collaborationPeerId ||
              !entry.isCollaborativeAccepted)) {
        continue;
      }
      if (entry.pageId == pageId) {
        return index;
      }
    }
    return -1;
  }

  int _findMatchingHistoryIndex({
    required List<InkPageHistoryEntry> historyEntries,
    required InkEditorPublicEvent event,
  }) {
    final String? pageId = event.entityIds['pageId'];
    if (pageId == null) {
      return -1;
    }
    final Object? operationValue = event.payload['operation'];
    final String operation = operationValue is String
        ? operationValue
        : event.eventName;
    for (int index = historyEntries.length - 1; index >= 0; index -= 1) {
      final InkPageHistoryEntry entry = historyEntries[index];
      if (entry.pageId == pageId &&
          entry.operation == operation &&
          _historyEntityIdsMatchEvent(entry: entry, event: event)) {
        return index;
      }
    }
    return -1;
  }

  bool _historyEntityIdsMatchEvent({
    required InkPageHistoryEntry entry,
    required InkEditorPublicEvent event,
  }) {
    for (final MapEntry<String, String> entityId in entry.entityIds.entries) {
      final String? eventValue = event.entityIds[entityId.key];
      if (eventValue != null && eventValue != entityId.value) {
        return false;
      }
    }
    return true;
  }

  void _commitPageMutation({
    required InkPage previousPage,
    required InkPage nextPage,
    required String operation,
    required Map<String, String> entityIds,
    required JsonMap payload,
  }) {
    _document = _document.replacePage(nextPage);
    _trimSelectionToCurrentPage();
    _appendUndoEntry(
      InkPageHistoryEntry(
        pageId: nextPage.id,
        previousPage: previousPage,
        nextPage: nextPage,
        operation: operation,
        entityIds: entityIds,
        payload: payload,
      ),
    );
    _clearRedoStack();
    _incrementDocumentRevision();
  }

  JsonMap _historyPayload({required InkPageHistoryEntry entry}) {
    return <String, Object?>{
      'operation': entry.operation,
      'committedStrokeCount': currentPage.strokes.length,
      'previousPage': entry.previousPage.toJson(),
      'nextPage': entry.nextPage.toJson(),
      'mutation': entry.payload,
    };
  }

  void _trimSelectionToCurrentPage() {
    final Set<String> currentIds = currentPage.strokes
        .map((InkStroke stroke) => stroke.id)
        .toSet();
    _removeSelectedStrokeIdsWhere((String strokeId) {
      return !currentIds.contains(strokeId);
    });
  }

  InkEditorCommandResult _publishSelectionChanged({required String source}) {
    final List<InkEditorPublicEvent> publicEvents = <InkEditorPublicEvent>[];
    final InkEditorPublicEvent event = _createPublicEvent(
      eventName: 'selection.changed',
      eventScope: InkEditorEventScope.session,
      entityIds: <String, String>{
        'documentId': _document.id,
        'pageId': currentPage.id,
      },
      occurredAt: _now(),
      source: source,
      payload: <String, Object?>{
        'selectionContext': _selectionContextPayload(),
      },
    );
    _publishPublicEvent(publicEvents: publicEvents, event: event);

    return _buildAppliedResult(
      internalSignals: const <InkEditorInternalSignal>[],
      publicEvents: publicEvents,
      rawTraces: const <InkEditorRealtimeEvent>[],
    );
  }

  InkEditorCommandResult _eraseStrokeSegment({
    required InkStroke targetStroke,
    required int segmentIndex,
    required InkEraseHitProfile hitProfile,
    required String source,
    int? expectedDocumentRevision,
  }) {
    if (!_matchesExpectedRevision(expectedDocumentRevision)) {
      return _staleRevisionResult(expectedDocumentRevision);
    }

    if (targetStroke.points.length < 2) {
      return eraseStroke(
        strokeId: targetStroke.id,
        source: source,
        expectedDocumentRevision: expectedDocumentRevision,
      );
    }

    final int splitIndex = segmentIndex + 1;
    final List<InkStrokePoint> leadingPoints = targetStroke.points
        .take(splitIndex)
        .toList(growable: false);
    final List<InkStrokePoint> trailingPoints = targetStroke.points
        .skip(splitIndex)
        .toList(growable: false);
    final List<InkStroke> replacementStrokes = <InkStroke>[
      if (leadingPoints.isNotEmpty)
        InkStroke(
          id: _idGenerator.newStrokeId(
            documentId: _document.id,
            pageId: currentPage.id,
          ),
          createdAt: targetStroke.createdAt,
          points: leadingPoints,
          brushStyle: targetStroke.brushStyle,
        ),
      if (trailingPoints.isNotEmpty)
        InkStroke(
          id: _idGenerator.newStrokeId(
            documentId: _document.id,
            pageId: currentPage.id,
          ),
          createdAt: targetStroke.createdAt,
          points: trailingPoints,
          brushStyle: targetStroke.brushStyle,
        ),
    ];

    final int strokeIndex = currentPage.strokes.indexWhere(
      (InkStroke stroke) => stroke.id == targetStroke.id,
    );
    if (strokeIndex < 0) {
      return InkEditorCommandResult.rejected(
        rejectionReason: InkEditorCommandRejectionReason.objectNotFound,
        message: 'stroke not found for segment erase',
      );
    }

    final InkPage previousPage = currentPage;
    final List<InkStroke> nextStrokes = <InkStroke>[
      ...previousPage.strokes.take(strokeIndex),
      ...replacementStrokes,
      ...previousPage.strokes.skip(strokeIndex + 1),
    ];
    final InkPage nextPage = previousPage.copyWith(strokes: nextStrokes);
    final bool wasTargetSelected = _selectedStrokeIds.contains(targetStroke.id);
    final List<String> replacementStrokeIds = replacementStrokes
        .map((InkStroke stroke) => stroke.id)
        .toList(growable: false);
    if (wasTargetSelected) {
      _replaceSelectedStrokeIds(<String>{
        ..._selectedStrokeIds.where((String strokeId) {
          return strokeId != targetStroke.id;
        }),
        ...replacementStrokeIds,
      });
    }
    _commitPageMutation(
      previousPage: previousPage,
      nextPage: nextPage,
      operation: 'stroke.erased',
      entityIds: <String, String>{
        'documentId': _document.id,
        'pageId': nextPage.id,
        'strokeId': targetStroke.id,
      },
      payload: <String, Object?>{
        'eraseMode': InkEraserMode.segment.toJsonValue(),
        'stroke': targetStroke.toJson(),
        'replacementStrokes': replacementStrokes
            .map((InkStroke stroke) => stroke.toJson())
            .toList(growable: false),
        'hitProfile': hitProfile.toJson(),
      },
    );

    final List<InkEditorPublicEvent> publicEvents = <InkEditorPublicEvent>[];
    final InkEditorPublicEvent event = _createPublicEvent(
      eventName: 'stroke.erased',
      eventScope: InkEditorEventScope.document,
      entityIds: <String, String>{
        'documentId': _document.id,
        'pageId': nextPage.id,
        'strokeId': targetStroke.id,
      },
      occurredAt: _now(),
      source: source,
      documentRevision: _documentRevision,
      payload: <String, Object?>{
        'eraseMode': InkEraserMode.segment.toJsonValue(),
        'stroke': targetStroke.toJson(),
        'replacementStrokes': replacementStrokes
            .map((InkStroke stroke) => stroke.toJson())
            .toList(growable: false),
        'hitProfile': hitProfile.toJson(),
      },
    );
    _publishPublicEvent(publicEvents: publicEvents, event: event);

    _syncUiState();
    _bumpCanvas();

    return _buildAppliedResult(
      internalSignals: const <InkEditorInternalSignal>[],
      publicEvents: publicEvents,
      rawTraces: const <InkEditorRealtimeEvent>[],
    );
  }

  _StrokeHitTarget? _findStrokeHitTarget({
    required InkPage page,
    required Offset localPosition,
    required InkEraseHitProfile hitProfile,
  }) {
    _StrokeHitTarget? bestTarget;
    for (final InkStroke stroke in page.strokes) {
      final _StrokeHitTarget? candidate = _strokeHitTarget(
        stroke: stroke,
        localPosition: localPosition,
        hitProfile: hitProfile,
      );
      if (candidate == null) {
        continue;
      }
      if (bestTarget == null ||
          candidate.distanceSquared < bestTarget.distanceSquared) {
        bestTarget = candidate;
      }
    }
    return bestTarget;
  }

  _StrokeHitTarget? _strokeHitTarget({
    required InkStroke stroke,
    required Offset localPosition,
    required InkEraseHitProfile hitProfile,
  }) {
    if (stroke.points.isEmpty) {
      return null;
    }

    final double targetRadius =
        hitProfile.radius + (stroke.brushStyle.size * 0.5);
    final double maxDistanceSquared = targetRadius * targetRadius;
    if (stroke.points.length == 1) {
      final InkStrokePoint point = stroke.points.first;
      final double distanceSquared = _distanceSquaredBetweenPoints(
        localPosition,
        Offset(point.x, point.y),
      );
      if (distanceSquared > maxDistanceSquared) {
        return null;
      }
      return _StrokeHitTarget(stroke: stroke, distanceSquared: distanceSquared);
    }

    double? bestDistanceSquared;
    int? bestSegmentIndex;
    for (int index = 0; index < stroke.points.length - 1; index += 1) {
      final InkStrokePoint startPoint = stroke.points[index];
      final InkStrokePoint endPoint = stroke.points[index + 1];
      final double distanceSquared = _distanceSquaredToSegment(
        point: localPosition,
        segmentStart: Offset(startPoint.x, startPoint.y),
        segmentEnd: Offset(endPoint.x, endPoint.y),
      );
      if (distanceSquared > maxDistanceSquared) {
        continue;
      }
      if (bestDistanceSquared == null ||
          distanceSquared < bestDistanceSquared) {
        bestDistanceSquared = distanceSquared;
        bestSegmentIndex = index;
      }
    }

    if (bestDistanceSquared == null) {
      return null;
    }
    return _StrokeHitTarget(
      stroke: stroke,
      segmentIndex: bestSegmentIndex,
      distanceSquared: bestDistanceSquared,
    );
  }

  double _distanceSquaredBetweenPoints(Offset left, Offset right) {
    final double dx = left.dx - right.dx;
    final double dy = left.dy - right.dy;
    return (dx * dx) + (dy * dy);
  }

  double _distanceSquaredToSegment({
    required Offset point,
    required Offset segmentStart,
    required Offset segmentEnd,
  }) {
    final Offset segment = segmentEnd - segmentStart;
    final double segmentLengthSquared = segment.distanceSquared;
    if (segmentLengthSquared == 0) {
      return _distanceSquaredBetweenPoints(point, segmentStart);
    }

    final double projection =
        ((point.dx - segmentStart.dx) * segment.dx +
            (point.dy - segmentStart.dy) * segment.dy) /
        segmentLengthSquared;
    final double clampedProjection = projection.clamp(0.0, 1.0);
    final Offset projectedPoint = Offset(
      segmentStart.dx + (segment.dx * clampedProjection),
      segmentStart.dy + (segment.dy * clampedProjection),
    );
    return _distanceSquaredBetweenPoints(point, projectedPoint);
  }

  InkEditorCommandResult _runCommand({
    required InkEditorCommand command,
    required InkEditorCommandResult Function() action,
    Map<String, Object?> metadata = const <String, Object?>{},
  }) {
    final InkEditorCommandResult? lifecycleRejection = _beginCommand(
      command: command,
      eventId: metadata['eventId'] as String?,
    );
    if (lifecycleRejection != null) {
      return lifecycleRejection;
    }

    try {
      final InkEditorCommandResult result = action();
      return _finishCommand(
        command: command,
        result: result,
        metadata: metadata,
      );
    } catch (_) {
      if (_lifecyclePhase != InkEditorLifecyclePhase.closing &&
          _lifecyclePhase != InkEditorLifecyclePhase.disposed) {
        _lifecyclePhase = InkEditorLifecyclePhase.idle;
      }
      rethrow;
    }
  }

  InkEditorCommandResult? _beginCommand({
    required InkEditorCommand command,
    String? eventId,
  }) {
    switch (_lifecyclePhase) {
      case InkEditorLifecyclePhase.idle:
        _lifecyclePhase = command.lane == EditorCommandLane.realtime
            ? InkEditorLifecyclePhase.realtime
            : InkEditorLifecyclePhase.mutating;
        return null;
      case InkEditorLifecyclePhase.closing:
        return _diagnosticRejectedResult(
          commandName: command.commandName,
          rejectionReason: InkEditorCommandRejectionReason.closed,
          message: 'editor session is closing',
          eventId: eventId,
        );
      case InkEditorLifecyclePhase.disposed:
        return _diagnosticRejectedResult(
          commandName: command.commandName,
          rejectionReason: InkEditorCommandRejectionReason.disposed,
          message: 'editor session is disposed',
          eventId: eventId,
        );
      case InkEditorLifecyclePhase.realtime:
      case InkEditorLifecyclePhase.mutating:
      case InkEditorLifecyclePhase.dispatching:
        return _diagnosticRejectedResult(
          commandName: command.commandName,
          rejectionReason: InkEditorCommandRejectionReason.busy,
          message: 'another editor command is already in flight',
          eventId: eventId,
        );
    }
  }

  InkEditorCommandResult _finishCommand({
    required InkEditorCommand command,
    required InkEditorCommandResult result,
    required Map<String, Object?> metadata,
  }) {
    if (result.status == EditorCommandStatus.applied &&
        command.lane == EditorCommandLane.transaction &&
        _transforms.isNotEmpty) {
      final EditorTransformContext transformContext = EditorTransformContext(
        command: command,
        state: _currentState,
        ledger: _commitLedger,
        metadata: metadata,
      );
      for (final EditorTransform transform in _transforms) {
        transform.apply(transformContext);
      }
      _currentState = transformContext.state;
      _commitLedger = transformContext.ledger;
    }

    final InkEditorCommandResult normalizedResult = _normalizeResult(
      result: result,
      updateTags: command.updateTags,
    );
    _recordCommandName(command.commandName);
    if (normalizedResult.isRejected) {
      for (final EditorDiagnosticRecord diagnostic
          in normalizedResult.diagnostics) {
        _recordDiagnostic(diagnostic);
      }
    }

    if (normalizedResult.status == EditorCommandStatus.applied) {
      final InkEditorEventDispatchFrame frame = InkEditorEventDispatchFrame(
        rawTraces: normalizedResult.rawTraces,
        internalSignals: normalizedResult.internalSignals,
        publicEvents: normalizedResult.publicEvents,
      );
      if (!frame.isEmpty) {
        _lifecyclePhase = InkEditorLifecyclePhase.dispatching;
        _dispatchCommandResult(normalizedResult);
      }
    }

    if (_lifecyclePhase != InkEditorLifecyclePhase.closing &&
        _lifecyclePhase != InkEditorLifecyclePhase.disposed) {
      _lifecyclePhase = InkEditorLifecyclePhase.idle;
    }
    return normalizedResult;
  }

  InkEditorCommandResult _normalizeResult({
    required InkEditorCommandResult result,
    required Set<EditorUpdateTag> updateTags,
  }) {
    switch (result.status) {
      case EditorCommandStatus.applied:
        return InkEditorCommandResult.applied(
          internalSignals: result.internalSignals,
          publicEvents: result.publicEvents,
          rawTraces: result.rawTraces,
          message: result.message,
          updateTags: updateTags,
          diagnostics: result.diagnostics,
        );
      case EditorCommandStatus.ignored:
        return InkEditorCommandResult.ignored(
          message: result.message,
          internalSignals: result.internalSignals,
          publicEvents: result.publicEvents,
          rawTraces: result.rawTraces,
          updateTags: updateTags,
          diagnostics: result.diagnostics,
        );
      case EditorCommandStatus.rejected:
        return InkEditorCommandResult.rejected(
          rejectionReason: result.rejectionReason!,
          message: result.message,
          internalSignals: result.internalSignals,
          publicEvents: result.publicEvents,
          rawTraces: result.rawTraces,
          updateTags: updateTags,
          diagnostics: result.diagnostics,
        );
    }
  }

  InkEditorCommandResult _diagnosticRejectedResult({
    required String commandName,
    required InkEditorCommandRejectionReason rejectionReason,
    required String message,
    String? eventId,
  }) {
    final EditorDiagnosticRecord diagnostic = EditorDiagnosticRecord(
      sessionId: _sessionId,
      documentId: _document.id,
      commandName: commandName,
      message: message,
      revision: _documentRevision,
      eventId: eventId,
      rejectionCode: rejectionReason.name,
    );
    return InkEditorCommandResult.rejected(
      rejectionReason: rejectionReason,
      message: message,
      diagnostics: <EditorDiagnosticRecord>[diagnostic],
    );
  }

  InkEditorCommandResult _buildAppliedResult({
    required List<InkEditorInternalSignal> internalSignals,
    required List<InkEditorPublicEvent> publicEvents,
    required List<InkEditorRealtimeEvent> rawTraces,
    String? message,
  }) {
    final InkEditorCommandResult result = InkEditorCommandResult.applied(
      internalSignals: internalSignals,
      publicEvents: publicEvents,
      rawTraces: rawTraces,
      message: message,
    );
    if (_lifecyclePhase == InkEditorLifecyclePhase.idle) {
      _dispatchCommandResult(result);
    }
    return result;
  }

  void _dispatchCommandResult(InkEditorCommandResult result) {
    final InkEditorEventDispatchFrame frame = InkEditorEventDispatchFrame(
      rawTraces: result.rawTraces,
      internalSignals: result.internalSignals,
      publicEvents: result.publicEvents,
    );
    if (frame.isEmpty) {
      return;
    }
    _eventRuntime.dispatchFrame(frame);
  }

  void _publishInternalSignal({
    required List<InkEditorInternalSignal> internalSignals,
    required InkEditorInternalSignal signal,
  }) {
    internalSignals.add(signal);
  }

  void _publishPublicEvent({
    required List<InkEditorPublicEvent> publicEvents,
    required InkEditorPublicEvent event,
  }) {
    _appendAppliedEventId(event.eventId);
    publicEvents.add(event);
  }

  void _publishRawTraceIfEnabled({
    required List<InkEditorRealtimeEvent> rawTraces,
    required InkActiveStrokeSession activeStroke,
    required InkEditorRealtimeEventPhase phase,
    required int sampleIndex,
    required String source,
    required InkStrokePoint point,
  }) {
    final bool isTerminal =
        phase == InkEditorRealtimeEventPhase.ended ||
        phase == InkEditorRealtimeEventPhase.cancelled;
    final InkEditorRealtimeEvent trace = InkEditorPenRealtimeEvent(
      pointerId: activeStroke.pointerId,
      phase: phase,
      sampleIndex: sampleIndex,
      source: source,
      x: point.x,
      y: point.y,
      timeOffset: point.timeOffset,
      pressure: point.pressure,
      tilt: point.tilt,
      orientation: point.orientation,
    );
    _traceRecorder.record(trace);
    if (!_rawTraceCaptureEnabled) {
      return;
    }
    if (!isTerminal &&
        activeStroke.emittedRawTraceCount >= _maxRawTraceEntriesPerStroke) {
      return;
    }
    rawTraces.add(trace);
    if (!isTerminal) {
      _activeStroke = activeStroke.copyWith(
        emittedRawTraceCount: activeStroke.emittedRawTraceCount + 1,
      );
    }
  }

  void _syncUiState() {
    final InkEditorUiState nextState = InkEditorUiState(
      selectedTool: _selectedTool,
      selectedBrushStyle: _selectedBrushStyle,
      selectedEraserMode: _selectedEraserMode,
      isDrawing: _activeStroke != null,
      committedStrokeCount: currentPage.strokes.length,
      selectedObjectCount: _selectedStrokeIds.length,
      canUndo:
          _findHistoryIndex(
            historyEntries: _undoStack,
            pageId: currentPage.id,
            collaborationPeerId: _collaborationHistoryPeerId,
          ) >=
          0,
      canRedo:
          _findHistoryIndex(
            historyEntries: _redoStack,
            pageId: currentPage.id,
            collaborationPeerId: _collaborationHistoryPeerId,
          ) >=
          0,
    );
    if (_uiStateNotifier.value != nextState) {
      _uiStateNotifier.value = nextState;
    }
  }

  void _bumpCanvas() {
    _canvasRevisionNotifier.value = _canvasRevisionNotifier.value + 1;
  }
}

class _StrokeHitTarget {
  const _StrokeHitTarget({
    required this.stroke,
    required this.distanceSquared,
    this.segmentIndex,
  });

  final InkStroke stroke;
  final int? segmentIndex;
  final double distanceSquared;
}
