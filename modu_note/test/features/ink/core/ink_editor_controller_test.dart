import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/editor_core/infrastructure/runtime/ink_editor_event_component.dart';
import 'package:modu_note/editor_core/infrastructure/runtime/ink_editor_event_dispatch_frame.dart';
import 'package:modu_note/editor_core/infrastructure/runtime/ink_editor_event_filter.dart';
import 'package:modu_note/editor_core/infrastructure/runtime/ink_editor_event_runtime.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_event_scope.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_internal_signal.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_public_event.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_realtime_event.dart';
import 'package:modu_note/editor_core/domain/commands/ink_editor_command_result.dart';
import 'package:modu_note/editor_core/session/ink_editor_controller.dart';
import 'package:modu_note/editor_core/domain/entities/ink_brush_style.dart';
import 'package:modu_note/editor_core/domain/entities/ink_erase_hit_profile.dart';
import 'package:modu_note/editor_core/domain/entities/ink_eraser_mode.dart';
import 'package:modu_note/editor_core/infrastructure/ids/ink_id_generator.dart';
import 'package:modu_note/editor_core/domain/entities/ink_note_document.dart';
import 'package:modu_note/editor_core/domain/entities/ink_page.dart';
import 'package:modu_note/editor_core/domain/entities/ink_pdf_attachment.dart';
import 'package:modu_note/editor_core/domain/entities/ink_stroke.dart';
import 'package:modu_note/editor_core/domain/entities/ink_tool.dart';

/// Verifies controller behavior for the editor interaction pipeline.
void main() {
  test(
    'creates generated document and page identifiers for a new workspace',
    () {
      final _FakeInkIdGenerator idGenerator = _FakeInkIdGenerator(
        documentIds: <String>['document-a'],
        pageIds: <String>['page-a'],
        strokeIds: <String>['stroke-a'],
      );

      final InkEditorController controller = InkEditorController(
        idGenerator: idGenerator,
      );

      expect(controller.document.id, equals('document-a'));
      expect(controller.currentPage.id, equals('page-a'));
    },
  );

  test(
    'commits a stroke with document-scoped metadata and no default raw traces',
    () {
      final _FakeInkEditorEventRuntime publisher = _FakeInkEditorEventRuntime();
      final InkEditorController controller = InkEditorController(
        eventRuntime: publisher,
        idGenerator: _FakeInkIdGenerator(
          documentIds: <String>['document-1'],
          pageIds: <String>['page-1'],
          strokeIds: <String>['stroke-1'],
        ),
        now: () => DateTime.utc(2026, 3, 11, 9, 0),
      );

      final InkEditorCommandResult downResult = controller.handlePointerDown(
        pointerId: 1,
        kind: PointerDeviceKind.stylus,
        localPosition: const Offset(24, 40),
        timeStamp: Duration.zero,
      );
      controller.handlePointerMove(
        pointerId: 1,
        kind: PointerDeviceKind.stylus,
        localPosition: const Offset(48, 64),
        timeStamp: const Duration(milliseconds: 8),
        pressure: 0.7,
        tilt: 0.3,
        orientation: 0.1,
      );
      final InkEditorCommandResult upResult = controller.handlePointerUp(
        pointerId: 1,
        kind: PointerDeviceKind.stylus,
        localPosition: const Offset(72, 96),
        timeStamp: const Duration(milliseconds: 16),
        pressure: 0.8,
        tilt: 0.35,
        orientation: 0.2,
      );

      expect(downResult.isApplied, isTrue);
      expect(downResult.rawTraces, isEmpty);
      expect(controller.currentPage.strokes, hasLength(1));
      expect(controller.documentRevision, equals(1));
      expect(upResult.publicEvents, hasLength(1));

      final InkEditorPublicEvent committedEvent = upResult.publicEvents.single;
      expect(committedEvent.eventName, equals('stroke.committed'));
      expect(committedEvent.eventScope, equals(InkEditorEventScope.document));
      expect(committedEvent.documentRevision, equals(1));
      expect(committedEvent.entityIds['strokeId'], equals('stroke-1'));
      expect(committedEvent.payload['stroke'], isA<Map<String, Object?>>());
      expect(publisher.recordedRawTraces, isEmpty);
    },
  );

  test('emits opt-in lifecycle events and bounded raw traces', () {
    final _FakeInkEditorEventRuntime publisher = _FakeInkEditorEventRuntime();
    final InkEditorController controller = InkEditorController(
      eventRuntime: publisher,
      idGenerator: _FakeInkIdGenerator(
        documentIds: <String>['document-2'],
        pageIds: <String>['page-2'],
        strokeIds: <String>['stroke-2'],
      ),
      rawTraceCaptureEnabled: true,
      maxRawTraceEntriesPerStroke: 2,
      sessionLifecycleEventsEnabled: true,
      now: () => DateTime.utc(2026, 3, 11, 9, 5),
    );

    controller.handlePointerDown(
      pointerId: 2,
      kind: PointerDeviceKind.stylus,
      localPosition: const Offset(10, 10),
      timeStamp: Duration.zero,
    );
    controller.handlePointerMove(
      pointerId: 2,
      kind: PointerDeviceKind.stylus,
      localPosition: const Offset(20, 20),
      timeStamp: const Duration(milliseconds: 4),
      pressure: 0.8,
      tilt: 0.1,
      orientation: 0.0,
    );
    controller.handlePointerMove(
      pointerId: 2,
      kind: PointerDeviceKind.stylus,
      localPosition: const Offset(30, 30),
      timeStamp: const Duration(milliseconds: 8),
      pressure: 0.85,
      tilt: 0.1,
      orientation: 0.0,
    );
    controller.handlePointerUp(
      pointerId: 2,
      kind: PointerDeviceKind.stylus,
      localPosition: const Offset(40, 40),
      timeStamp: const Duration(milliseconds: 12),
      pressure: 0.9,
      tilt: 0.1,
      orientation: 0.0,
    );

    expect(
      publisher.recordedPublicEvents.map(
        (InkEditorPublicEvent event) => event.eventName,
      ),
      equals(<String>['stroke.started', 'stroke.committed']),
    );
    expect(
      publisher.recordedRawTraces.map(
        (InkEditorRealtimeEvent trace) => trace.phase,
      ),
      equals(<InkEditorRealtimeEventPhase>[
        InkEditorRealtimeEventPhase.started,
        InkEditorRealtimeEventPhase.sampled,
        InkEditorRealtimeEventPhase.ended,
      ]),
    );
  });

  test('rejects invalid presets and unsupported stroke tools', () {
    final _FakeInkEditorEventRuntime publisher = _FakeInkEditorEventRuntime();
    final InkEditorController controller = InkEditorController(
      initialTool: InkTool.idle,
      eventRuntime: publisher,
      idGenerator: _FakeInkIdGenerator(
        documentIds: <String>['document-3'],
        pageIds: <String>['page-3'],
        strokeIds: <String>['stroke-3'],
      ),
    );

    final InkEditorCommandResult invalidPresetResult = controller
        .applyBrushPreset(presetId: '', brushStyle: const InkBrushStyle.pen());
    final InkEditorCommandResult selectEraserResult = controller.selectTool(
      InkTool.eraser,
    );
    final InkEditorCommandResult downResult = controller.handlePointerDown(
      pointerId: 3,
      kind: PointerDeviceKind.stylus,
      localPosition: const Offset(5, 5),
      timeStamp: Duration.zero,
    );

    expect(invalidPresetResult.isRejected, isTrue);
    expect(
      invalidPresetResult.rejectionReason,
      equals(InkEditorCommandRejectionReason.invalidPreset),
    );
    expect(selectEraserResult.isApplied, isTrue);
    expect(downResult.isRejected, isTrue);
    expect(
      downResult.rejectionReason,
      equals(InkEditorCommandRejectionReason.unsupportedTool),
    );
    expect(
      publisher.recordedPublicEvents.map(
        (InkEditorPublicEvent event) => event.eventName,
      ),
      equals(<String>['tool.selected']),
    );
  });

  test('retains per-tool brush settings and exposes eraser mode changes', () {
    final _FakeInkEditorEventRuntime publisher = _FakeInkEditorEventRuntime();
    final InkEditorController controller = InkEditorController(
      eventRuntime: publisher,
      idGenerator: _FakeInkIdGenerator(
        documentIds: <String>['document-3a'],
        pageIds: <String>['page-3a'],
        strokeIds: <String>['stroke-unused'],
      ),
    );

    final InkBrushStyle customPen = const InkBrushStyle.pen().copyWith(
      colorValue: 0xFF3057C7,
      size: 5.0,
    );
    final InkBrushStyle customHighlighter = const InkBrushStyle.highlighter()
        .copyWith(colorValue: 0xFF8FE3C7, size: 12.0, opacity: 0.38);

    final InkEditorCommandResult penBrushResult = controller.updateBrushStyle(
      brushStyle: customPen,
    );
    controller.selectTool(InkTool.highlighter);
    final InkEditorCommandResult highlighterBrushResult = controller
        .updateBrushStyle(brushStyle: customHighlighter);
    controller.selectTool(InkTool.pen);

    expect(penBrushResult.isApplied, isTrue);
    expect(highlighterBrushResult.isApplied, isTrue);
    expect(controller.selectedBrushStyle, equals(customPen));

    controller.selectTool(InkTool.eraser);
    final InkEditorCommandResult eraserModeResult = controller.setEraserMode(
      InkEraserMode.stroke,
    );

    expect(eraserModeResult.isApplied, isTrue);
    expect(controller.selectedEraserMode, equals(InkEraserMode.stroke));
    expect(
      eraserModeResult.publicEvents.single.eventName,
      equals('tool.state.changed'),
    );
  });

  test('undo and redo emit document-scoped history events', () {
    final _FakeInkEditorEventRuntime publisher = _FakeInkEditorEventRuntime();
    final InkEditorController controller = InkEditorController(
      eventRuntime: publisher,
      idGenerator: _FakeInkIdGenerator(
        documentIds: <String>['document-4'],
        pageIds: <String>['page-4'],
        strokeIds: <String>['stroke-4'],
      ),
      now: () => DateTime.utc(2026, 3, 11, 9, 10),
    );

    controller.handlePointerDown(
      pointerId: 4,
      kind: PointerDeviceKind.stylus,
      localPosition: const Offset(10, 10),
      timeStamp: Duration.zero,
    );
    controller.handlePointerUp(
      pointerId: 4,
      kind: PointerDeviceKind.stylus,
      localPosition: const Offset(20, 20),
      timeStamp: const Duration(milliseconds: 6),
      pressure: 1.0,
      tilt: 0.0,
      orientation: 0.0,
    );

    final InkEditorCommandResult undoResult = controller.undo();
    final InkEditorCommandResult redoResult = controller.redo();

    expect(undoResult.isApplied, isTrue);
    expect(redoResult.isApplied, isTrue);
    expect(undoResult.publicEvents.single.eventName, equals('history.undo'));
    expect(redoResult.publicEvents.single.eventName, equals('history.redo'));
    expect(
      redoResult.publicEvents.single.eventScope,
      equals(InkEditorEventScope.document),
    );
    expect(controller.documentRevision, equals(3));
    expect(controller.currentPage.strokes, hasLength(1));
  });

  test('supports selection transforms and erasing committed strokes', () {
    final _FakeInkEditorEventRuntime publisher = _FakeInkEditorEventRuntime();
    final InkEditorController controller = InkEditorController(
      eventRuntime: publisher,
      idGenerator: _FakeInkIdGenerator(
        documentIds: <String>['document-5'],
        pageIds: <String>['page-5'],
        strokeIds: <String>['stroke-5a', 'stroke-5b'],
      ),
      now: () => DateTime.utc(2026, 3, 11, 9, 15),
    );

    _commitStroke(
      controller: controller,
      pointerId: 5,
      start: const Offset(10, 10),
      end: const Offset(20, 20),
    );
    _commitStroke(
      controller: controller,
      pointerId: 6,
      start: const Offset(30, 30),
      end: const Offset(40, 40),
    );

    final InkEditorCommandResult transformResult = controller
        .transformSelection(
          strokeIds: const <String>['stroke-5a'],
          translation: const Offset(5, 7),
        );
    final InkEditorCommandResult eraseResult = controller.eraseStroke(
      strokeId: 'stroke-5b',
    );

    expect(transformResult.isApplied, isTrue);
    expect(controller.currentPage.strokes.first.points.first.x, equals(15));
    expect(controller.currentPage.strokes.first.points.first.y, equals(17));
    expect(eraseResult.isApplied, isTrue);
    expect(controller.currentPage.strokes, hasLength(1));
    expect(
      transformResult.publicEvents.single.eventName,
      equals('selection.transformed'),
    );
    expect(eraseResult.publicEvents.single.eventName, equals('stroke.erased'));
  });

  test('splits a stroke with segment erase and restores it through undo', () {
    final _FakeInkEditorEventRuntime publisher = _FakeInkEditorEventRuntime();
    final InkEditorController controller = InkEditorController(
      eventRuntime: publisher,
      idGenerator: _FakeInkIdGenerator(
        documentIds: <String>['document-5c'],
        pageIds: <String>['page-5c'],
        strokeIds: <String>['stroke-5c', 'stroke-5c-a', 'stroke-5c-b'],
      ),
      now: () => DateTime.utc(2026, 3, 11, 9, 17),
    );

    controller.handlePointerDown(
      pointerId: 55,
      kind: PointerDeviceKind.stylus,
      localPosition: const Offset(10, 10),
      timeStamp: Duration.zero,
    );
    controller.handlePointerMove(
      pointerId: 55,
      kind: PointerDeviceKind.stylus,
      localPosition: const Offset(50, 50),
      timeStamp: const Duration(milliseconds: 4),
      pressure: 1.0,
      tilt: 0.0,
      orientation: 0.0,
    );
    controller.handlePointerUp(
      pointerId: 55,
      kind: PointerDeviceKind.stylus,
      localPosition: const Offset(90, 90),
      timeStamp: const Duration(milliseconds: 8),
      pressure: 1.0,
      tilt: 0.0,
      orientation: 0.0,
    );

    controller.selectTool(InkTool.eraser);
    controller.setEraserMode(InkEraserMode.segment);
    final InkEditorCommandResult eraseResult = controller.eraseAtPoint(
      localPosition: const Offset(50, 50),
      hitProfile: const InkEraseHitProfile.standard(),
    );

    expect(eraseResult.isApplied, isTrue);
    expect(controller.currentPage.strokes, hasLength(2));
    expect(controller.selectedStrokeIds, isEmpty);
    expect(
      eraseResult.publicEvents.single.payload['eraseMode'],
      equals('segment'),
    );

    final InkEditorCommandResult undoResult = controller.undo();

    expect(undoResult.isApplied, isTrue);
    expect(controller.currentPage.strokes, hasLength(1));
    expect(controller.currentPage.strokes.single.id, equals('stroke-5c'));
  });

  test(
    'preserves selection continuity only when segment erase targets a selected stroke',
    () {
      final _FakeInkEditorEventRuntime publisher = _FakeInkEditorEventRuntime();
      final InkEditorController controller = InkEditorController(
        eventRuntime: publisher,
        idGenerator: _FakeInkIdGenerator(
          documentIds: <String>['document-5cc'],
          pageIds: <String>['page-5cc'],
          strokeIds: <String>['stroke-5cc', 'stroke-5cc-a', 'stroke-5cc-b'],
        ),
        now: () => DateTime.utc(2026, 3, 11, 9, 17, 30),
      );

      controller.handlePointerDown(
        pointerId: 58,
        kind: PointerDeviceKind.stylus,
        localPosition: const Offset(10, 10),
        timeStamp: Duration.zero,
      );
      controller.handlePointerMove(
        pointerId: 58,
        kind: PointerDeviceKind.stylus,
        localPosition: const Offset(50, 50),
        timeStamp: const Duration(milliseconds: 4),
        pressure: 1.0,
        tilt: 0.0,
        orientation: 0.0,
      );
      controller.handlePointerUp(
        pointerId: 58,
        kind: PointerDeviceKind.stylus,
        localPosition: const Offset(90, 90),
        timeStamp: const Duration(milliseconds: 8),
        pressure: 1.0,
        tilt: 0.0,
        orientation: 0.0,
      );

      controller.selectTool(InkTool.selection);
      final InkEditorCommandResult selectionResult = controller
          .selectStrokeAtPoint(localPosition: const Offset(12, 12));
      controller.selectTool(InkTool.eraser);
      controller.setEraserMode(InkEraserMode.segment);

      expect(selectionResult.isApplied, isTrue);
      expect(controller.selectedStrokeIds, equals(<String>['stroke-5cc']));

      final InkEditorCommandResult eraseResult = controller.eraseAtPoint(
        localPosition: const Offset(50, 50),
        hitProfile: const InkEraseHitProfile.standard(),
      );

      expect(eraseResult.isApplied, isTrue);
      expect(
        controller.selectedStrokeIds,
        equals(<String>['stroke-5cc-a', 'stroke-5cc-b']),
      );
    },
  );

  test(
    'keeps the existing selection unchanged when segment erase targets an unselected stroke',
    () {
      final _FakeInkEditorEventRuntime publisher = _FakeInkEditorEventRuntime();
      final InkEditorController controller = InkEditorController(
        eventRuntime: publisher,
        idGenerator: _FakeInkIdGenerator(
          documentIds: <String>['document-5cd'],
          pageIds: <String>['page-5cd'],
          strokeIds: <String>[
            'stroke-5cd-selected',
            'stroke-5cd-target',
            'stroke-5cd-target-a',
            'stroke-5cd-target-b',
          ],
        ),
        now: () => DateTime.utc(2026, 3, 11, 9, 17, 45),
      );

      controller.handlePointerDown(
        pointerId: 59,
        kind: PointerDeviceKind.stylus,
        localPosition: const Offset(10, 10),
        timeStamp: Duration.zero,
      );
      controller.handlePointerMove(
        pointerId: 59,
        kind: PointerDeviceKind.stylus,
        localPosition: const Offset(50, 50),
        timeStamp: const Duration(milliseconds: 4),
        pressure: 1.0,
        tilt: 0.0,
        orientation: 0.0,
      );
      controller.handlePointerUp(
        pointerId: 59,
        kind: PointerDeviceKind.stylus,
        localPosition: const Offset(90, 90),
        timeStamp: const Duration(milliseconds: 8),
        pressure: 1.0,
        tilt: 0.0,
        orientation: 0.0,
      );

      controller.handlePointerDown(
        pointerId: 60,
        kind: PointerDeviceKind.stylus,
        localPosition: const Offset(120, 10),
        timeStamp: const Duration(milliseconds: 12),
      );
      controller.handlePointerMove(
        pointerId: 60,
        kind: PointerDeviceKind.stylus,
        localPosition: const Offset(150, 50),
        timeStamp: const Duration(milliseconds: 16),
        pressure: 1.0,
        tilt: 0.0,
        orientation: 0.0,
      );
      controller.handlePointerUp(
        pointerId: 60,
        kind: PointerDeviceKind.stylus,
        localPosition: const Offset(180, 90),
        timeStamp: const Duration(milliseconds: 20),
        pressure: 1.0,
        tilt: 0.0,
        orientation: 0.0,
      );

      controller.selectTool(InkTool.selection);
      final InkEditorCommandResult selectionResult = controller
          .selectStrokeAtPoint(localPosition: const Offset(12, 12));
      controller.selectTool(InkTool.eraser);
      controller.setEraserMode(InkEraserMode.segment);

      expect(selectionResult.isApplied, isTrue);
      expect(
        controller.selectedStrokeIds,
        equals(<String>['stroke-5cd-selected']),
      );

      final InkEditorCommandResult eraseResult = controller.eraseAtPoint(
        localPosition: const Offset(150, 50),
        hitProfile: const InkEraseHitProfile.standard(),
      );

      expect(eraseResult.isApplied, isTrue);
      expect(controller.currentPage.strokes, hasLength(3));
      expect(
        controller.selectedStrokeIds,
        equals(<String>['stroke-5cd-selected']),
      );
    },
  );

  test('deletes the selected stroke set and restores it through undo', () {
    final _FakeInkEditorEventRuntime publisher = _FakeInkEditorEventRuntime();
    final InkEditorController controller = InkEditorController(
      eventRuntime: publisher,
      idGenerator: _FakeInkIdGenerator(
        documentIds: <String>['document-5d'],
        pageIds: <String>['page-5d'],
        strokeIds: <String>['stroke-5d-a', 'stroke-5d-b'],
      ),
      now: () => DateTime.utc(2026, 3, 11, 9, 18),
    );

    _commitStroke(
      controller: controller,
      pointerId: 56,
      start: const Offset(10, 10),
      end: const Offset(30, 30),
    );
    _commitStroke(
      controller: controller,
      pointerId: 57,
      start: const Offset(60, 60),
      end: const Offset(80, 80),
    );

    controller.selectTool(InkTool.selection);
    final InkEditorCommandResult selectionResult = controller
        .selectStrokeAtPoint(localPosition: const Offset(12, 12));
    final InkEditorCommandResult deleteResult = controller.deleteSelection();

    expect(selectionResult.isApplied, isTrue);
    expect(controller.currentPage.strokes, hasLength(1));
    expect(deleteResult.isApplied, isTrue);
    expect(
      deleteResult.publicEvents.single.payload['operation'],
      equals('delete'),
    );

    final InkEditorCommandResult undoResult = controller.undo();

    expect(undoResult.isApplied, isTrue);
    expect(controller.currentPage.strokes, hasLength(2));
  });

  test('manages page, metadata, and pdf lifecycle commands', () {
    final _FakeInkEditorEventRuntime publisher = _FakeInkEditorEventRuntime();
    final InkEditorController controller = InkEditorController(
      eventRuntime: publisher,
      idGenerator: _FakeInkIdGenerator(
        documentIds: <String>['document-6'],
        pageIds: <String>['page-6', 'page-6b', 'page-6c'],
        strokeIds: <String>['stroke-unused'],
      ),
      sessionNavigationEventsEnabled: true,
      now: () => DateTime.utc(2026, 3, 11, 9, 20),
    );

    final InkEditorCommandResult createPageResult = controller.createPage();
    final InkEditorCommandResult reorderResult = controller.reorderPage(
      pageId: 'page-6',
      targetIndex: 1,
    );
    final InkEditorCommandResult selectPageResult = controller.selectPage(
      pageId: 'page-6',
    );
    final InkEditorCommandResult metadataResult = controller
        .updateDocumentMetadata(
          metadataPatch: <String, String>{'title': 'Lecture 1'},
        );
    final InkEditorCommandResult attachPdfResult = controller.attachPdfToPage(
      pageId: 'page-6',
      attachment: const InkPdfAttachment(assetId: 'pdf-asset', pageNumber: 0),
    );
    final InkEditorCommandResult exportPdfResult = controller
        .exportDocumentAsPdf(exportId: 'export-1');

    expect(createPageResult.isApplied, isTrue);
    expect(reorderResult.isApplied, isTrue);
    expect(selectPageResult.isApplied, isTrue);
    expect(metadataResult.isApplied, isTrue);
    expect(attachPdfResult.isApplied, isTrue);
    expect(exportPdfResult.isApplied, isTrue);
    expect(controller.document.metadata['title'], equals('Lecture 1'));
    expect(controller.activePageId, equals('page-6'));
    expect(controller.currentPage.pdfAttachment, isNotNull);
    expect(
      createPageResult.publicEvents.last.payload['selectionContext'],
      equals(<String, Object?>{
        'selectedObjectIds': const <String>[],
        'mode': 'none',
      }),
    );
    expect(
      selectPageResult.publicEvents.single.payload['selectionContext'],
      equals(<String, Object?>{
        'selectedObjectIds': const <String>[],
        'mode': 'none',
      }),
    );
    expect(
      publisher.recordedPublicEvents.map(
        (InkEditorPublicEvent event) => event.eventName,
      ),
      containsAll(<String>[
        'page.created',
        'page.focused',
        'page.reordered',
        'document.metadata.updated',
        'pdf.attached',
        'pdf.exported',
      ]),
    );
  });

  test('applies authoritative stroke events once and rejects duplicates', () {
    final _FakeInkEditorEventRuntime sourcePublisher =
        _FakeInkEditorEventRuntime();
    final InkEditorController sourceController = InkEditorController(
      eventRuntime: sourcePublisher,
      idGenerator: _FakeInkIdGenerator(
        documentIds: <String>['document-7'],
        pageIds: <String>['page-7'],
        strokeIds: <String>['stroke-7'],
      ),
      now: () => DateTime.utc(2026, 3, 11, 9, 25),
    );
    _commitStroke(
      controller: sourceController,
      pointerId: 7,
      start: const Offset(10, 10),
      end: const Offset(20, 20),
    );

    final InkEditorPublicEvent remoteEvent =
        sourcePublisher.recordedPublicEvents.last;
    final _FakeInkEditorEventRuntime targetPublisher =
        _FakeInkEditorEventRuntime();
    final InkEditorController targetController = InkEditorController(
      eventRuntime: targetPublisher,
      initialDocument: InkNoteDocument(
        id: 'document-7',
        schemaVersion: 1,
        pages: <InkPage>[InkPage(id: 'page-7', strokes: const <InkStroke>[])],
      ),
      idGenerator: _FakeInkIdGenerator(
        documentIds: <String>['unused-document'],
        pageIds: <String>['unused-page'],
        strokeIds: <String>['unused-stroke'],
      ),
      now: () => DateTime.utc(2026, 3, 11, 9, 26),
    );

    final InkEditorCommandResult firstApplyResult = targetController
        .applyAuthoritativeEvent(event: remoteEvent);
    final InkEditorCommandResult duplicateApplyResult = targetController
        .applyAuthoritativeEvent(event: remoteEvent);

    expect(firstApplyResult.isApplied, isTrue);
    expect(targetController.currentPage.strokes, hasLength(1));
    expect(
      targetPublisher.recordedPublicEvents.single.eventId,
      equals(remoteEvent.eventId),
    );
    expect(duplicateApplyResult.isRejected, isTrue);
    expect(
      duplicateApplyResult.rejectionReason,
      equals(InkEditorCommandRejectionReason.duplicateAuthoritativeEvent),
    );
    expect(targetController.currentPage.strokes, hasLength(1));
  });

  test('applies authoritative erase and selection transform events', () {
    final _FakeInkEditorEventRuntime sourcePublisher =
        _FakeInkEditorEventRuntime();
    final InkEditorController sourceController = InkEditorController(
      eventRuntime: sourcePublisher,
      idGenerator: _FakeInkIdGenerator(
        documentIds: <String>['document-7a'],
        pageIds: <String>['page-7a'],
        strokeIds: <String>['stroke-7a', 'stroke-7b'],
      ),
      now: () => DateTime.utc(2026, 3, 11, 9, 27),
    );

    _commitStroke(
      controller: sourceController,
      pointerId: 70,
      start: const Offset(10, 10),
      end: const Offset(20, 20),
    );
    _commitStroke(
      controller: sourceController,
      pointerId: 71,
      start: const Offset(30, 30),
      end: const Offset(40, 40),
    );

    final InkNoteDocument replayBaseDocument = sourceController.document;
    final InkEditorCommandResult transformResult = sourceController
        .transformSelection(
          strokeIds: const <String>['stroke-7a'],
          translation: const Offset(3, 4),
        );
    final InkEditorCommandResult eraseResult = sourceController.eraseStroke(
      strokeId: 'stroke-7b',
    );

    final InkEditorPublicEvent transformEvent =
        transformResult.publicEvents.single;
    final InkEditorPublicEvent eraseEvent = eraseResult.publicEvents.single;
    final _FakeInkEditorEventRuntime targetPublisher =
        _FakeInkEditorEventRuntime();
    final InkEditorController targetController = InkEditorController(
      eventRuntime: targetPublisher,
      initialDocument: replayBaseDocument,
      idGenerator: _FakeInkIdGenerator(
        documentIds: <String>['unused-document'],
        pageIds: <String>['unused-page'],
        strokeIds: <String>['unused-stroke'],
      ),
      now: () => DateTime.utc(2026, 3, 11, 9, 28),
    );

    final InkEditorCommandResult applyTransformResult = targetController
        .applyAuthoritativeEvent(event: transformEvent);
    final InkEditorCommandResult applyEraseResult = targetController
        .applyAuthoritativeEvent(event: eraseEvent);

    expect(applyTransformResult.isApplied, isTrue);
    expect(applyEraseResult.isApplied, isTrue);
    expect(targetController.currentPage.strokes, hasLength(1));
    expect(targetController.currentPage.strokes.single.id, equals('stroke-7a'));
    expect(
      targetController.currentPage.strokes.single.points.first.x,
      equals(13),
    );
    expect(
      targetController.currentPage.strokes.single.points.first.y,
      equals(14),
    );
    expect(
      targetPublisher.recordedPublicEvents.map(
        (InkEditorPublicEvent event) => event.eventId,
      ),
      equals(<String>[transformEvent.eventId, eraseEvent.eventId]),
    );
  });

  test('rejects malformed authoritative replay inputs before mutation', () {
    final _FakeInkEditorEventRuntime publisher = _FakeInkEditorEventRuntime();
    final InkEditorController controller = InkEditorController(
      eventRuntime: publisher,
      initialDocument: InkNoteDocument(
        id: 'document-8a',
        schemaVersion: 1,
        pages: <InkPage>[
          InkPage(id: 'page-8a', strokes: const <InkStroke>[]),
          InkPage(id: 'page-8b', strokes: const <InkStroke>[]),
        ],
      ),
      idGenerator: _FakeInkIdGenerator(
        documentIds: <String>['unused-document'],
        pageIds: <String>['unused-page'],
        strokeIds: <String>['unused-stroke'],
      ),
      now: () => DateTime.utc(2026, 3, 11, 9, 29),
    );

    final InkEditorPublicEvent invalidReorderEvent = InkEditorPublicEvent(
      eventId: 'remote-page-reorder-1',
      eventName: 'page.reordered',
      eventVersion: 2,
      eventScope: InkEditorEventScope.document,
      entityIds: <String, String>{
        'documentId': 'document-8a',
        'pageId': 'page-8a',
      },
      occurredAt: DateTime.utc(2026, 3, 11, 9, 29),
      source: 'sync',
      documentRevision: 1,
      payload: <String, Object?>{
        'pageOrder': <String>['page-8a', 'page-8a'],
        'targetIndex': 1,
      },
    );
    final InkEditorPublicEvent missingUndoEvent = InkEditorPublicEvent(
      eventId: 'remote-history-undo-1',
      eventName: 'history.undo',
      eventVersion: 2,
      eventScope: InkEditorEventScope.document,
      entityIds: <String, String>{
        'documentId': 'document-8a',
        'pageId': 'page-8a',
        'strokeId': 'missing-stroke',
      },
      occurredAt: DateTime.utc(2026, 3, 11, 9, 29, 1),
      source: 'sync',
      documentRevision: 1,
      payload: <String, Object?>{'committedStrokeCount': 0},
    );
    final InkEditorPublicEvent invalidToolEvent = InkEditorPublicEvent(
      eventId: 'remote-tool-selected-1',
      eventName: 'tool.selected',
      eventVersion: 2,
      eventScope: InkEditorEventScope.session,
      entityIds: <String, String>{'documentId': 'document-8a'},
      occurredAt: DateTime.utc(2026, 3, 11, 9, 29, 2),
      source: 'sync',
      payload: <String, Object?>{'tool': 'marker'},
    );
    final InkEditorPublicEvent malformedPageCreateEvent = InkEditorPublicEvent(
      eventId: 'remote-page-created-1',
      eventName: 'page.created',
      eventVersion: 2,
      eventScope: InkEditorEventScope.document,
      entityIds: <String, String>{'documentId': 'document-8a'},
      occurredAt: DateTime.utc(2026, 3, 11, 9, 29, 3),
      source: 'sync',
      documentRevision: 1,
      payload: <String, Object?>{
        'page': <String, Object?>{
          'id': 'page-8c',
          'objectType': 'page',
          'strokes': <Object?>[
            <String, Object?>{
              'id': 'stroke-8c',
              'objectType': 'stroke',
              'createdAt': DateTime.utc(
                2026,
                3,
                11,
                9,
                29,
                3,
              ).toIso8601String(),
              'points': <Object?>[
                <String, Object?>{
                  'x': 'bad-x',
                  'y': 10,
                  'timeOffsetMicros': 0,
                  'pressure': 0.5,
                  'tilt': 0.0,
                  'orientation': 0.0,
                },
              ],
              'brushStyle': const InkBrushStyle.pen().toJson(),
            },
          ],
          'pdfAttachment': null,
        },
      },
    );

    final InkEditorCommandResult invalidReorderResult = controller
        .applyAuthoritativeEvent(event: invalidReorderEvent);
    final InkEditorCommandResult missingUndoResult = controller
        .applyAuthoritativeEvent(event: missingUndoEvent);
    final InkEditorCommandResult invalidToolResult = controller
        .applyAuthoritativeEvent(event: invalidToolEvent);
    final InkEditorCommandResult malformedPageCreateResult = controller
        .applyAuthoritativeEvent(event: malformedPageCreateEvent);

    expect(invalidReorderResult.isRejected, isTrue);
    expect(
      invalidReorderResult.rejectionReason,
      equals(InkEditorCommandRejectionReason.invalidPageOrder),
    );
    expect(missingUndoResult.isRejected, isTrue);
    expect(
      missingUndoResult.rejectionReason,
      equals(InkEditorCommandRejectionReason.objectNotFound),
    );
    expect(invalidToolResult.isRejected, isTrue);
    expect(
      invalidToolResult.rejectionReason,
      equals(InkEditorCommandRejectionReason.unsupportedAuthoritativeEvent),
    );
    expect(
      invalidToolResult.diagnostics.single.eventId,
      equals(invalidToolEvent.eventId),
    );
    expect(
      invalidToolResult.diagnostics.single.rejectionCode,
      equals('unsupportedAuthoritativeEvent'),
    );
    expect(malformedPageCreateResult.isRejected, isTrue);
    expect(
      malformedPageCreateResult.rejectionReason,
      equals(InkEditorCommandRejectionReason.unsupportedAuthoritativeEvent),
    );
    expect(
      malformedPageCreateResult.diagnostics.single.eventId,
      equals(malformedPageCreateEvent.eventId),
    );
    expect(
      malformedPageCreateResult.diagnostics.single.rejectionCode,
      equals('unsupportedAuthoritativeEvent'),
    );
    expect(
      controller.document.pages.map((InkPage page) => page.id).toList(),
      equals(<String>['page-8a', 'page-8b']),
    );
    expect(controller.selectedTool, equals(InkTool.pen));
    expect(publisher.recordedPublicEvents, isEmpty);
    expect(
      controller.recentDiagnostics.last.rejectionCode,
      equals('unsupportedAuthoritativeEvent'),
    );
  });

  test(
    'publishes integration namespace bookkeeping without state mutation',
    () {
      final _FakeInkEditorEventRuntime publisher = _FakeInkEditorEventRuntime();
      final InkEditorController controller = InkEditorController(
        eventRuntime: publisher,
        idGenerator: _FakeInkIdGenerator(
          documentIds: <String>['document-8'],
          pageIds: <String>['page-8'],
          strokeIds: <String>['stroke-8'],
        ),
        now: () => DateTime.utc(2026, 3, 11, 9, 30),
      );

      final InkEditorCommandResult syncResult = controller.recordSyncDelivery(
        action: 'acknowledged',
        correlationId: 'corr-1',
      );
      final InkEditorCommandResult extensionResult = controller
          .recordExtensionCommandExecution(
            commandName: 'toggle-grid',
            causationId: 'cause-1',
          );

      expect(syncResult.isApplied, isTrue);
      expect(extensionResult.isApplied, isTrue);
      expect(controller.currentPage.strokes, isEmpty);
      expect(syncResult.publicEvents.single.eventName, startsWith('sync.'));
      expect(
        extensionResult.publicEvents.single.eventName,
        startsWith('extension.'),
      );
    },
  );

  test(
    'delivers public events asynchronously after core state mutation',
    () async {
      final StreamInkEditorEventRuntime publisher =
          StreamInkEditorEventRuntime();
      final InkEditorController controller = InkEditorController(
        initialTool: InkTool.idle,
        eventRuntime: publisher,
        idGenerator: _FakeInkIdGenerator(
          documentIds: <String>['document-9'],
          pageIds: <String>['page-9'],
          strokeIds: <String>['stroke-9'],
        ),
        now: () => DateTime.utc(2026, 3, 11, 9, 35),
      );
      final List<String> order = <String>[];

      publisher.publicEvents.listen((InkEditorPublicEvent event) {
        order.add(event.eventName);
      });

      controller.selectTool(InkTool.pen);
      order.add('after-call');

      expect(controller.selectedTool, equals(InkTool.pen));
      expect(order, equals(<String>['after-call']));

      await Future<void>.delayed(Duration.zero);

      expect(order, equals(<String>['after-call', 'tool.selected']));

      publisher.dispose();
    },
  );

  test('listener exceptions do not prevent core state mutation', () async {
    final StreamInkEditorEventRuntime publisher = StreamInkEditorEventRuntime();
    final InkEditorController controller = InkEditorController(
      initialTool: InkTool.idle,
      eventRuntime: publisher,
      idGenerator: _FakeInkIdGenerator(
        documentIds: <String>['document-10'],
        pageIds: <String>['page-10'],
        strokeIds: <String>['stroke-10'],
      ),
      now: () => DateTime.utc(2026, 3, 11, 9, 40),
    );
    Object? capturedError;

    final Future<void>? zoneFuture = runZonedGuarded<Future<void>>(
      () async {
        publisher.publicEvents.listen((InkEditorPublicEvent event) {
          throw StateError('listener failed for ${event.eventName}');
        });

        controller.selectTool(InkTool.pen);

        expect(controller.selectedTool, equals(InkTool.pen));
        await Future<void>.delayed(Duration.zero);
      },
      (Object error, StackTrace stackTrace) {
        capturedError = error;
      },
    );

    await (zoneFuture ?? Future<void>.value());

    expect(controller.selectedTool, equals(InkTool.pen));
    expect(capturedError, isA<StateError>());

    publisher.dispose();
  });
}

void _commitStroke({
  required InkEditorController controller,
  required int pointerId,
  required Offset start,
  required Offset end,
}) {
  controller.handlePointerDown(
    pointerId: pointerId,
    kind: PointerDeviceKind.stylus,
    localPosition: start,
    timeStamp: Duration.zero,
  );
  controller.handlePointerUp(
    pointerId: pointerId,
    kind: PointerDeviceKind.stylus,
    localPosition: end,
    timeStamp: const Duration(milliseconds: 4),
    pressure: 1.0,
    tilt: 0.0,
    orientation: 0.0,
  );
}

class _FakeInkEditorEventRuntime implements InkEditorEventRuntime {
  final List<InkEditorRealtimeEvent> recordedRawTraces =
      <InkEditorRealtimeEvent>[];
  final List<InkEditorInternalSignal> recordedInternalSignals =
      <InkEditorInternalSignal>[];
  final List<InkEditorPublicEvent> recordedPublicEvents =
      <InkEditorPublicEvent>[];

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
    return _FakeInkEditorEventSubscription();
  }

  @override
  void dispatchFrame(InkEditorEventDispatchFrame frame) {
    recordedRawTraces.addAll(frame.rawTraces);
    recordedInternalSignals.addAll(frame.internalSignals);
    recordedPublicEvents.addAll(frame.publicEvents);
  }

  @override
  void dispose() {}
}

class _FakeInkEditorEventSubscription implements InkEditorEventSubscription {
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
