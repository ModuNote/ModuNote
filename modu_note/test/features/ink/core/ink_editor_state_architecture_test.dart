import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/editor_core/infrastructure/runtime/ink_editor_event_component.dart';
import 'package:modu_note/editor_core/infrastructure/runtime/ink_editor_event_dispatch_frame.dart';
import 'package:modu_note/editor_core/infrastructure/runtime/ink_editor_event_filter.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_event_scope.dart';
import 'package:modu_note/editor_core/infrastructure/runtime/ink_editor_event_runtime.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_internal_signal.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_public_event.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_realtime_event.dart';
import 'package:modu_note/editor_core/domain/commands/ink_editor_command.dart';
import 'package:modu_note/editor_core/domain/commands/ink_editor_command_result.dart';
import 'package:modu_note/editor_core/session/ink_editor_controller.dart';
import 'package:modu_note/editor_core/domain/state/ink_editor_state.dart';
import 'package:modu_note/editor_core/infrastructure/ids/ink_id_generator.dart';
import 'package:modu_note/editor_core/domain/entities/ink_note_document.dart';
import 'package:modu_note/editor_core/domain/entities/ink_page.dart';
import 'package:modu_note/editor_core/domain/entities/ink_stroke.dart';
import 'package:modu_note/editor_core/domain/entities/ink_eraser_mode.dart';
import 'package:modu_note/editor_core/domain/entities/ink_tool.dart';

/// Verifies the editor-state architecture contracts introduced by the spec.
void main() {
  test('preserves unchanged partition identity across committed snapshots', () {
    final InkEditorController controller = InkEditorController(
      idGenerator: _FakeInkIdGenerator(
        documentIds: <String>['document-state-1'],
        pageIds: <String>['page-state-1'],
        strokeIds: <String>['stroke-state-1'],
      ),
    );

    final EditorState beforeToolChange = controller.currentState;
    final InkEditorCommandResult toolResult = controller.selectTool(
      InkTool.highlighter,
    );
    final EditorState afterToolChange = controller.currentState;

    expect(toolResult.isApplied, isTrue);
    expect(afterToolChange.document, same(beforeToolChange.document));
    expect(afterToolChange.interaction, same(beforeToolChange.interaction));
    expect(afterToolChange.session, isNot(same(beforeToolChange.session)));

    final EditorState beforePreview = controller.currentState;
    final InkEditorCommandResult downResult = controller.handlePointerDown(
      pointerId: 1,
      kind: PointerDeviceKind.stylus,
      localPosition: const Offset(10, 10),
      timeStamp: Duration.zero,
    );
    final EditorState afterPreview = controller.currentState;

    expect(downResult.isApplied, isTrue);
    expect(afterPreview.document, same(beforePreview.document));
    expect(afterPreview.session, same(beforePreview.session));
    expect(afterPreview.interaction, isNot(same(beforePreview.interaction)));
  });

  test('commits state and ledger together for durable stroke mutations', () {
    final InkEditorController controller = InkEditorController(
      idGenerator: _FakeInkIdGenerator(
        documentIds: <String>['document-state-2'],
        pageIds: <String>['page-state-2'],
        strokeIds: <String>['stroke-state-2'],
      ),
      now: () => DateTime.utc(2026, 3, 25, 10),
    );

    controller.handlePointerDown(
      pointerId: 2,
      kind: PointerDeviceKind.stylus,
      localPosition: const Offset(12, 18),
      timeStamp: Duration.zero,
    );
    final InkEditorCommandResult upResult = controller.handlePointerUp(
      pointerId: 2,
      kind: PointerDeviceKind.stylus,
      localPosition: const Offset(24, 36),
      timeStamp: const Duration(milliseconds: 8),
      pressure: 0.9,
      tilt: 0.1,
      orientation: 0.0,
    );

    expect(upResult.isApplied, isTrue);
    expect(upResult.updateTags, contains(EditorUpdateTag.historyPush));
    expect(controller.currentPage.strokes, hasLength(1));
    expect(controller.commitLedger.documentRevision, equals(1));
  });

  test(
    'records deferred traces even when raw runtime publication is disabled',
    () {
      final InkEditorController controller = InkEditorController(
        rawTraceCaptureEnabled: false,
        idGenerator: _FakeInkIdGenerator(
          documentIds: <String>['document-state-3'],
          pageIds: <String>['page-state-3'],
          strokeIds: <String>['stroke-state-3'],
        ),
      );

      final InkEditorCommandResult downResult = controller.handlePointerDown(
        pointerId: 3,
        kind: PointerDeviceKind.stylus,
        localPosition: const Offset(5, 5),
        timeStamp: Duration.zero,
      );
      final InkEditorCommandResult moveResult = controller.handlePointerMove(
        pointerId: 3,
        kind: PointerDeviceKind.stylus,
        localPosition: const Offset(10, 12),
        timeStamp: const Duration(milliseconds: 4),
        pressure: 0.8,
        tilt: 0.0,
        orientation: 0.0,
      );
      final InkEditorTraceReadResult traceRead = controller
          .readRecordedTraces();

      expect(downResult.rawTraces, isEmpty);
      expect(moveResult.rawTraces, isEmpty);
      expect(traceRead.traces.length, equals(2));
      expect(traceRead.nextCursor, equals(2));
    },
  );

  test('surfaces recorder gaps and terminal reads for deferred consumers', () {
    final InkEditorRealtimeTraceRecorder recorder =
        InkEditorRealtimeTraceRecorder(maxEntries: 2);

    recorder.record(
      const InkEditorPenRealtimeEvent(
        pointerId: 1,
        phase: InkEditorRealtimeEventPhase.started,
        sampleIndex: 0,
        source: 'stylus',
        x: 0,
        y: 0,
        timeOffset: Duration.zero,
      ),
    );
    recorder.record(
      const InkEditorPenRealtimeEvent(
        pointerId: 1,
        phase: InkEditorRealtimeEventPhase.sampled,
        sampleIndex: 1,
        source: 'stylus',
        x: 1,
        y: 1,
        timeOffset: Duration(milliseconds: 2),
      ),
    );
    recorder.record(
      const InkEditorPenRealtimeEvent(
        pointerId: 1,
        phase: InkEditorRealtimeEventPhase.ended,
        sampleIndex: 2,
        source: 'stylus',
        x: 2,
        y: 2,
        timeOffset: Duration(milliseconds: 4),
      ),
    );

    final InkEditorTraceReadResult gappedRead = recorder.readSince(0);
    expect(gappedRead.hasGap, isTrue);
    expect(gappedRead.droppedCount, equals(1));
    expect(gappedRead.traces, hasLength(2));

    recorder.close();
    final InkEditorTraceReadResult terminalRead = recorder.readSince(
      gappedRead.nextCursor,
    );
    expect(terminalRead.isTerminal, isTrue);
    expect(terminalRead.traces, isEmpty);
  });

  test(
    'resets ledger epoch and drops incompatible history on full replacement',
    () {
      final InkPageHistoryEntry historyEntry = InkPageHistoryEntry(
        pageId: 'page-ledger-1',
        previousPage: InkPage(
          id: 'page-ledger-1',
          strokes: const <InkStroke>[],
        ),
        nextPage: InkPage(id: 'page-ledger-1', strokes: const <InkStroke>[]),
        operation: 'stroke.committed',
        entityIds: const <String, String>{
          'documentId': 'document-ledger-1',
          'pageId': 'page-ledger-1',
        },
        payload: const <String, Object?>{'kind': 'history'},
      );
      final InkEditorCommitLedger ledger = InkEditorCommitLedger(
        documentRevision: 4,
        undoStack: <InkPageHistoryEntry>[historyEntry],
        redoStack: <InkPageHistoryEntry>[historyEntry],
        appliedAuthoritativeEventIds: const <String>{'event-ledger-1'},
        authoritativeEpoch: 2,
      );

      final InkEditorCommitLedger nextLedger = ledger
          .resetForDocumentReplacement(nextDocumentRevision: 0);

      expect(nextLedger.documentRevision, equals(0));
      expect(nextLedger.undoStack, isEmpty);
      expect(nextLedger.redoStack, isEmpty);
      expect(nextLedger.appliedAuthoritativeEventIds, isEmpty);
      expect(nextLedger.authoritativeEpoch, equals(3));
    },
  );

  test('rejects unsupported restore schemas through authoritative ingress', () {
    final InkEditorController controller = InkEditorController(
      idGenerator: _FakeInkIdGenerator(
        documentIds: <String>['document-state-4'],
        pageIds: <String>['page-state-4'],
        strokeIds: <String>['stroke-state-4'],
      ),
    );
    final InkNoteDocument unsupportedDocument = InkNoteDocument(
      id: 'document-state-4b',
      schemaVersion: 2,
      pages: <InkPage>[
        InkPage(id: 'page-state-4b', strokes: const <InkStroke>[]),
      ],
    );

    final InkEditorCommandResult result = controller.loadDocument(
      document: unsupportedDocument,
    );

    expect(result.isRejected, isTrue);
    expect(
      result.rejectionReason,
      equals(InkEditorCommandRejectionReason.invalidSchemaVersion),
    );
    expect(
      result.diagnostics.single.rejectionCode,
      equals('invalidSchemaVersion'),
    );
    expect(controller.document.id, equals('document-state-4'));
  });

  test(
    'rejects malformed serialized restore payloads through the restore ingress',
    () {
      final InkEditorController sourceController = InkEditorController(
        idGenerator: _FakeInkIdGenerator(
          documentIds: <String>['document-state-4c'],
          pageIds: <String>['page-state-4c'],
          strokeIds: <String>['stroke-state-4c'],
        ),
        now: () => DateTime.utc(2026, 3, 26, 9),
      );
      sourceController.handlePointerDown(
        pointerId: 40,
        kind: PointerDeviceKind.stylus,
        localPosition: const Offset(8, 12),
        timeStamp: Duration.zero,
      );
      sourceController.handlePointerUp(
        pointerId: 40,
        kind: PointerDeviceKind.stylus,
        localPosition: const Offset(16, 24),
        timeStamp: const Duration(milliseconds: 8),
        pressure: 0.7,
        tilt: 0.0,
        orientation: 0.0,
      );

      final Map<String, Object?> malformedDocumentJson =
          Map<String, Object?>.from(sourceController.document.toJson());
      final List<Object?> pages = List<Object?>.from(
        malformedDocumentJson['pages']! as List<Object?>,
      );
      final Map<String, Object?> firstPage = Map<String, Object?>.from(
        pages.first! as Map<Object?, Object?>,
      );
      final List<Object?> strokes = List<Object?>.from(
        firstPage['strokes']! as List<Object?>,
      );
      final Map<String, Object?> firstStroke = Map<String, Object?>.from(
        strokes.first! as Map<Object?, Object?>,
      );
      final List<Object?> points = List<Object?>.from(
        firstStroke['points']! as List<Object?>,
      );
      final Map<String, Object?> firstPoint = Map<String, Object?>.from(
        points.first! as Map<Object?, Object?>,
      );
      firstPoint['x'] = 'bad-x';
      points[0] = firstPoint;
      firstStroke['points'] = points;
      strokes[0] = firstStroke;
      firstPage['strokes'] = strokes;
      pages[0] = firstPage;
      malformedDocumentJson['pages'] = pages;

      final InkEditorController targetController = InkEditorController(
        idGenerator: _FakeInkIdGenerator(
          documentIds: <String>['document-state-4d'],
          pageIds: <String>['page-state-4d'],
          strokeIds: <String>['stroke-state-4d'],
        ),
      );

      final InkEditorCommandResult result = targetController
          .loadSerializedDocument(documentJson: malformedDocumentJson);

      expect(result.isRejected, isTrue);
      expect(
        result.rejectionReason,
        equals(InkEditorCommandRejectionReason.unsupportedAuthoritativeEvent),
      );
      expect(
        result.diagnostics.single.commandName,
        equals('document.loadSerialized'),
      );
      expect(
        result.diagnostics.single.rejectionCode,
        equals('unsupportedAuthoritativeEvent'),
      );
      expect(targetController.document.id, equals('document-state-4d'));
      expect(targetController.currentPage.strokes, isEmpty);
      expect(
        targetController.recentDiagnostics.single.rejectionCode,
        equals('unsupportedAuthoritativeEvent'),
      );
    },
  );

  test('rejects authoritative envelopes bound to the wrong session', () {
    final InkEditorController controller = InkEditorController(
      idGenerator: _FakeInkIdGenerator(
        documentIds: <String>['document-state-5'],
        pageIds: <String>['page-state-5'],
        strokeIds: <String>['stroke-state-5'],
      ),
      sessionId: 'session-state-5',
    );

    final InkEditorCommandResult result = controller.applyAuthoritativeEvent(
      event: InkEditorPublicEvent(
        eventId: 'event-state-5',
        eventName: 'tool.selected',
        eventVersion: 1,
        eventScope: InkEditorEventScope.session,
        entityIds: const <String, String>{'documentId': 'document-state-5'},
        occurredAt: DateTime.utc(2026, 3, 25, 11),
        source: 'sync',
        sessionId: 'remote-session',
        payload: const <String, Object?>{
          'tool': 'pen',
          'targetSessionId': 'wrong-session',
        },
      ),
    );

    expect(result.isRejected, isTrue);
    expect(
      result.rejectionReason,
      equals(InkEditorCommandRejectionReason.wrongSession),
    );
    expect(result.diagnostics.single.eventId, equals('event-state-5'));
  });

  test(
    'rejects reentrant commands while a transaction is already mutating',
    () {
      late InkEditorController controller;
      InkEditorCommandResult? nestedResult;
      final _RecordingRuntime runtime = _RecordingRuntime();
      final _CallbackTransform transform = _CallbackTransform(
        transformName: 'reentrant',
        priority: 20,
        onApply: (EditorTransformContext context) {
          nestedResult = controller.selectTool(InkTool.eraser);
        },
      );

      controller = InkEditorController(
        eventRuntime: runtime,
        initialTool: InkTool.pen,
        transforms: <EditorTransform>[transform],
        idGenerator: _FakeInkIdGenerator(
          documentIds: <String>['document-state-6'],
          pageIds: <String>['page-state-6'],
          strokeIds: <String>['stroke-state-6'],
        ),
      );

      final InkEditorCommandResult result = controller.selectTool(
        InkTool.highlighter,
      );

      expect(result.isApplied, isTrue);
      expect(nestedResult, isNotNull);
      expect(nestedResult!.isRejected, isTrue);
      expect(
        nestedResult!.rejectionReason,
        equals(InkEditorCommandRejectionReason.busy),
      );
    },
  );

  test(
    'runs transforms before runtime dispatch in deterministic priority order',
    () {
      final List<String> order = <String>[];
      final _RecordingRuntime runtime = _RecordingRuntime(
        onDispatch: () {
          order.add('dispatch');
        },
      );
      final InkEditorController controller = InkEditorController(
        eventRuntime: runtime,
        transforms: <EditorTransform>[
          _CallbackTransform(
            transformName: 'low',
            priority: 10,
            onApply: (EditorTransformContext context) {
              order.add('low');
            },
          ),
          _CallbackTransform(
            transformName: 'high',
            priority: 20,
            onApply: (EditorTransformContext context) {
              order.add('high');
            },
          ),
        ],
        idGenerator: _FakeInkIdGenerator(
          documentIds: <String>['document-state-7'],
          pageIds: <String>['page-state-7'],
          strokeIds: <String>['stroke-state-7'],
        ),
      );

      controller.selectTool(InkTool.highlighter);

      expect(order, equals(<String>['high', 'low', 'dispatch']));
    },
  );

  test('terminates deferred recorder reads after controller disposal', () {
    final InkEditorController controller = InkEditorController(
      idGenerator: _FakeInkIdGenerator(
        documentIds: <String>['document-state-8'],
        pageIds: <String>['page-state-8'],
        strokeIds: <String>['stroke-state-8'],
      ),
    );

    controller.handlePointerDown(
      pointerId: 8,
      kind: PointerDeviceKind.stylus,
      localPosition: const Offset(4, 4),
      timeStamp: Duration.zero,
    );
    controller.dispose();

    final InkEditorTraceReadResult result = controller.readRecordedTraces();
    expect(result.isTerminal, isTrue);
  });

  test('applies authoritative batches with one dispatch boundary', () {
    int dispatchCount = 0;
    final _RecordingRuntime runtime = _RecordingRuntime(
      onDispatch: () {
        dispatchCount += 1;
      },
    );
    final InkEditorController controller = InkEditorController(
      eventRuntime: runtime,
      sessionId: 'session-state-9',
      idGenerator: _FakeInkIdGenerator(
        documentIds: <String>['document-state-9'],
        pageIds: <String>['page-state-9'],
        strokeIds: <String>['stroke-state-9'],
      ),
    );

    final InkEditorCommandResult result = controller.applyAuthoritativeEvents(
      events: <InkEditorPublicEvent>[
        InkEditorPublicEvent(
          eventId: 'event-state-9a',
          eventName: 'tool.selected',
          eventVersion: 1,
          eventScope: InkEditorEventScope.session,
          entityIds: const <String, String>{'documentId': 'document-state-9'},
          occurredAt: DateTime.utc(2026, 3, 25, 12),
          source: 'sync',
          sessionId: 'remote-session',
          payload: const <String, Object?>{'tool': 'eraser'},
        ),
        InkEditorPublicEvent(
          eventId: 'event-state-9b',
          eventName: 'tool.state.changed',
          eventVersion: 1,
          eventScope: InkEditorEventScope.session,
          entityIds: const <String, String>{'documentId': 'document-state-9'},
          occurredAt: DateTime.utc(2026, 3, 25, 12, 1),
          source: 'sync',
          sessionId: 'remote-session',
          payload: const <String, Object?>{
            'tool': 'eraser',
            'eraserMode': 'stroke',
          },
        ),
      ],
    );

    expect(result.isApplied, isTrue);
    expect(result.updateTags, contains(EditorUpdateTag.batch));
    expect(dispatchCount, equals(1));
    expect(controller.selectedTool, equals(InkTool.eraser));
    expect(controller.selectedEraserMode, equals(InkEraserMode.stroke));
  });
}

class _CallbackTransform implements EditorTransform {
  _CallbackTransform({
    required this.transformName,
    required this.priority,
    required this.onApply,
  });

  @override
  final String transformName;

  @override
  final int priority;

  final void Function(EditorTransformContext context) onApply;

  @override
  void apply(EditorTransformContext context) {
    onApply(context);
  }
}

class _RecordingRuntime implements InkEditorEventRuntime {
  _RecordingRuntime({this.onDispatch});

  final void Function()? onDispatch;

  @override
  Stream<InkEditorRealtimeEvent> get rawTraces {
    return Stream<InkEditorRealtimeEvent>.empty();
  }

  @override
  Stream<InkEditorInternalSignal> get internalSignals {
    return Stream<InkEditorInternalSignal>.empty();
  }

  @override
  Stream<InkEditorPublicEvent> get publicEvents {
    return Stream<InkEditorPublicEvent>.empty();
  }

  @override
  InkEditorEventSubscription registerComponent({
    required InkEditorEventComponent component,
    InkEditorEventFilter filter = const InkEditorEventFilter(),
    int priority = 0,
  }) {
    return _NoOpSubscription();
  }

  @override
  void dispatchFrame(InkEditorEventDispatchFrame frame) {
    onDispatch?.call();
  }

  @override
  void dispose() {}
}

class _NoOpSubscription implements InkEditorEventSubscription {
  @override
  void dispose() {}
}

class _FakeInkIdGenerator implements InkIdGenerator {
  _FakeInkIdGenerator({
    required List<String> documentIds,
    required List<String> pageIds,
    required List<String> strokeIds,
  }) : _documentIds = List<String>.from(documentIds),
       _pageIds = List<String>.from(pageIds),
       _strokeIds = List<String>.from(strokeIds);

  final List<String> _documentIds;
  final List<String> _pageIds;
  final List<String> _strokeIds;

  @override
  String newDocumentId() {
    return _documentIds.removeAt(0);
  }

  @override
  String newPageId({required String documentId}) {
    return _pageIds.removeAt(0);
  }

  @override
  String newStrokeId({required String documentId, required String pageId}) {
    return _strokeIds.removeAt(0);
  }
}
