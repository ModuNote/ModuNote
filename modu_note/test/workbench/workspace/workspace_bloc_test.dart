import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/editor_core/domain/commands/ink_editor_command_result.dart';
import 'package:modu_note/editor_core/domain/entities/ink_eraser_mode.dart';
import 'package:modu_note/editor_core/domain/entities/ink_note_document.dart';
import 'package:modu_note/editor_core/domain/entities/ink_tool.dart';
import 'package:modu_note/editor_core/infrastructure/runtime/ink_editor_event_runtime.dart';
import 'package:modu_note/editor_core/session/ink_editor_controller.dart';
import 'package:modu_note/workbench/workspace/workspace_bloc.dart';
import 'package:modu_note/workbench/workspace/workspace_event.dart';
import 'package:modu_note/workbench/workspace/workspace_session_handle.dart';
import 'package:modu_note/workbench/workspace/workspace_session_seed.dart';
import 'package:modu_note/workbench/workspace/workspace_state.dart';

/// Tracked workspace session resources used by bloc tests.
class _TrackedWorkspaceSessionResources {
  /// Creates tracked workspace session resources for one test.
  _TrackedWorkspaceSessionResources({
    InkTool initialTool = InkTool.pen,
    bool rejectToolSelection = false,
  }) {
    eventRuntime = StreamInkEditorEventRuntime();
    controller = rejectToolSelection
        ? _RejectingToolController(
            initialTool: initialTool,
            eventRuntime: eventRuntime,
          )
        : InkEditorController(
            initialTool: initialTool,
            eventRuntime: eventRuntime,
          );
  }

  late final InkEditorEventRuntime eventRuntime;
  late final InkEditorController controller;
  bool controllerDisposed = false;
  bool runtimeDisposed = false;

  /// Creates one host-owned session handle backed by the tracked resources.
  WorkspaceSessionHandle createOwnedHandle({WorkspaceSessionSeed? seed}) {
    _applySeed(seed);
    return WorkspaceSessionHandle.owned(
      controller: controller,
      eventRuntime: eventRuntime,
      disposeCallback: disposeResources,
    );
  }

  /// Creates one caller-owned session handle backed by the tracked resources.
  WorkspaceSessionHandle createBorrowedHandle() {
    return WorkspaceSessionHandle.borrowed(
      controller: controller,
      eventRuntime: eventRuntime,
    );
  }

  /// Seeds one committed stylus stroke so undo becomes available.
  void seedCommittedStroke() {
    controller.handlePointerDown(
      pointerId: 1,
      kind: PointerDeviceKind.stylus,
      localPosition: const Offset(24, 24),
      timeStamp: Duration.zero,
    );
    controller.handlePointerUp(
      pointerId: 1,
      kind: PointerDeviceKind.stylus,
      localPosition: const Offset(96, 72),
      timeStamp: const Duration(milliseconds: 12),
      pressure: 0.8,
      tilt: 0.15,
      orientation: 0.1,
    );
  }

  /// Disposes the tracked resources exactly once.
  void disposeResources() {
    if (!controllerDisposed) {
      controller.dispose();
      controllerDisposed = true;
    }
    if (!runtimeDisposed) {
      eventRuntime.dispose();
      runtimeDisposed = true;
    }
  }

  void _applySeed(WorkspaceSessionSeed? seed) {
    if (seed == null) {
      return;
    }
    if (seed.initialDocument != null) {
      controller.loadDocument(document: seed.initialDocument!);
    }
    if (controller.selectedTool != seed.initialTool) {
      controller.selectTool(seed.initialTool);
    }
    if (seed.initialBrushStyle != null) {
      controller.updateBrushStyle(brushStyle: seed.initialBrushStyle!);
    }
    if (controller.selectedEraserMode != seed.initialEraserMode) {
      controller.setEraserMode(seed.initialEraserMode);
    }
  }
}

/// Controller double that rejects tool selection for drift-protection tests.
class _RejectingToolController extends InkEditorController {
  /// Creates a rejecting tool-selection controller.
  _RejectingToolController({required super.eventRuntime, super.initialTool});

  /// Rejects every tool-selection request with a stable test reason.
  @override
  InkEditorCommandResult selectTool(InkTool tool, {String source = 'toolbar'}) {
    return InkEditorCommandResult.rejected(
      rejectionReason: EditorCommandRejectionReason.unsupportedTool,
      message: 'tool selection blocked for test',
    );
  }
}

/// Drains the asynchronous bloc and controller-listener queue.
Future<void> _drainBlocQueue() async {
  for (int index = 0; index < 6; index += 1) {
    await Future<void>.delayed(Duration.zero);
  }
}

/// Verifies workspace lifecycle and shell-state orchestration through bloc.
void main() {
  test('creates one ready workspace session from the startup event', () async {
    final _TrackedWorkspaceSessionResources resources =
        _TrackedWorkspaceSessionResources();
    addTearDown(resources.disposeResources);
    final WorkspaceBloc workspaceBloc = WorkspaceBloc(
      sessionFactory: resources.createOwnedHandle,
    );
    addTearDown(workspaceBloc.close);

    workspaceBloc.add(const WorkspaceStarted());
    await _drainBlocQueue();

    expect(workspaceBloc.state.isReady, isTrue);
    expect(
      identical(
        workspaceBloc.state.activeSessionHandle?.controller,
        resources.controller,
      ),
      isTrue,
    );
    expect(workspaceBloc.state.shellSnapshot?.selectedTool, InkTool.pen);
  });

  test(
    'hydrates startup shell snapshot from the active controller truth',
    () async {
      final _TrackedWorkspaceSessionResources resources =
          _TrackedWorkspaceSessionResources(initialTool: InkTool.highlighter);
      addTearDown(resources.disposeResources);
      resources.seedCommittedStroke();
      resources.controller.selectTool(InkTool.eraser);
      resources.controller.setEraserMode(InkEraserMode.stroke);
      final WorkspaceBloc workspaceBloc = WorkspaceBloc(
        sessionFactory: resources.createOwnedHandle,
        initialSessionHandle: resources.createBorrowedHandle(),
      );
      addTearDown(workspaceBloc.close);

      workspaceBloc.add(const WorkspaceStarted());
      await _drainBlocQueue();

      expect(workspaceBloc.state.isReady, isTrue);
      expect(workspaceBloc.state.shellSnapshot?.selectedTool, InkTool.eraser);
      expect(
        workspaceBloc.state.shellSnapshot?.selectedEraserMode,
        InkEraserMode.stroke,
      );
      expect(workspaceBloc.state.shellSnapshot?.canUndo, isTrue);
      expect(workspaceBloc.state.shellSnapshot?.committedStrokeCount, 1);
    },
  );

  test('normalizes restored eraser sessions to whole-stroke mode', () async {
    final _TrackedWorkspaceSessionResources resources =
        _TrackedWorkspaceSessionResources(initialTool: InkTool.eraser);
    addTearDown(resources.disposeResources);
    expect(resources.controller.selectedEraserMode, InkEraserMode.segment);
    final WorkspaceBloc workspaceBloc = WorkspaceBloc(
      sessionFactory: resources.createOwnedHandle,
      initialSessionHandle: resources.createBorrowedHandle(),
    );
    addTearDown(workspaceBloc.close);

    workspaceBloc.add(const WorkspaceStarted());
    await _drainBlocQueue();

    expect(workspaceBloc.state.isReady, isTrue);
    expect(resources.controller.selectedTool, InkTool.eraser);
    expect(resources.controller.selectedEraserMode, InkEraserMode.stroke);
    expect(workspaceBloc.state.shellSnapshot?.selectedTool, InkTool.eraser);
    expect(
      workspaceBloc.state.shellSnapshot?.selectedEraserMode,
      InkEraserMode.stroke,
    );
  });

  test(
    'replaces the active session and hydrates replacement shell truth',
    () async {
      final _TrackedWorkspaceSessionResources firstResources =
          _TrackedWorkspaceSessionResources();
      final _TrackedWorkspaceSessionResources secondResources =
          _TrackedWorkspaceSessionResources(initialTool: InkTool.highlighter);
      addTearDown(firstResources.disposeResources);
      addTearDown(secondResources.disposeResources);
      secondResources.seedCommittedStroke();
      secondResources.controller.selectTool(InkTool.selection);
      final WorkspaceBloc workspaceBloc = WorkspaceBloc(
        sessionFactory: firstResources.createOwnedHandle,
        initialSessionHandle: firstResources.createBorrowedHandle(),
      );
      addTearDown(workspaceBloc.close);

      workspaceBloc.add(const WorkspaceStarted());
      await _drainBlocQueue();
      workspaceBloc.add(
        WorkspaceSessionReplaced(
          sessionHandle: secondResources.createBorrowedHandle(),
        ),
      );
      await _drainBlocQueue();

      expect(workspaceBloc.state.isReady, isTrue);
      expect(
        identical(
          workspaceBloc.state.activeSessionHandle?.controller,
          secondResources.controller,
        ),
        isTrue,
      );
      expect(
        workspaceBloc.state.shellSnapshot?.selectedTool,
        InkTool.selection,
      );
      expect(workspaceBloc.state.shellSnapshot?.canUndo, isTrue);
    },
  );

  test('creates a seeded workspace session from the startup event', () async {
    final _TrackedWorkspaceSessionResources resources =
        _TrackedWorkspaceSessionResources();
    addTearDown(resources.disposeResources);
    final InkNoteDocument seededDocument = InkNoteDocument.empty(
      documentId: 'document-seeded',
      firstPageId: 'page-seeded',
    ).replaceMetadata(<String, String>{'title': 'Recovered note'});
    final WorkspaceBloc workspaceBloc = WorkspaceBloc(
      sessionFactory: resources.createOwnedHandle,
    );
    addTearDown(workspaceBloc.close);

    workspaceBloc.add(
      WorkspaceStarted(
        sessionSeed: WorkspaceSessionSeed(
          initialDocument: seededDocument,
          initialTool: InkTool.highlighter,
          initialEraserMode: InkEraserMode.stroke,
        ),
      ),
    );
    await _drainBlocQueue();

    expect(workspaceBloc.state.isReady, isTrue);
    expect(resources.controller.document, seededDocument);
    expect(
      workspaceBloc.state.shellSnapshot?.selectedTool,
      InkTool.highlighter,
    );
    expect(
      workspaceBloc.state.shellSnapshot?.selectedEraserMode,
      InkEraserMode.stroke,
    );
  });

  test(
    'retries a failed seeded startup with the original restore seed',
    () async {
      final _TrackedWorkspaceSessionResources resources =
          _TrackedWorkspaceSessionResources();
      addTearDown(resources.disposeResources);
      final InkNoteDocument seededDocument = InkNoteDocument.empty(
        documentId: 'document-retry-seeded',
        firstPageId: 'page-retry-seeded',
      ).replaceMetadata(<String, String>{'title': 'Retry note'});
      final WorkspaceSessionSeed sessionSeed = WorkspaceSessionSeed(
        initialDocument: seededDocument,
        initialTool: InkTool.highlighter,
        initialEraserMode: InkEraserMode.stroke,
      );
      final List<WorkspaceSessionSeed?> requestedSeeds =
          <WorkspaceSessionSeed?>[];
      int startupAttemptCount = 0;
      final WorkspaceBloc workspaceBloc = WorkspaceBloc(
        sessionFactory: ({WorkspaceSessionSeed? seed}) {
          requestedSeeds.add(seed);
          startupAttemptCount += 1;
          if (startupAttemptCount == 1) {
            throw StateError('seeded startup failed');
          }
          return resources.createOwnedHandle(seed: seed);
        },
      );
      addTearDown(workspaceBloc.close);

      workspaceBloc.add(WorkspaceStarted(sessionSeed: sessionSeed));
      await _drainBlocQueue();

      expect(
        workspaceBloc.state.lifecycleStatus,
        WorkspaceLifecycleStatus.failure,
      );

      workspaceBloc.add(const WorkspaceStarted());
      await _drainBlocQueue();

      expect(workspaceBloc.state.isReady, isTrue);
      expect(requestedSeeds, hasLength(2));
      expect(identical(requestedSeeds[0], sessionSeed), isTrue);
      expect(identical(requestedSeeds[1], sessionSeed), isTrue);
      expect(resources.controller.document, seededDocument);
      expect(
        workspaceBloc.state.shellSnapshot?.selectedTool,
        InkTool.highlighter,
      );
      expect(
        workspaceBloc.state.shellSnapshot?.selectedEraserMode,
        InkEraserMode.stroke,
      );
    },
  );

  test('routes coarse-grained shell commands through bloc events', () async {
    final _TrackedWorkspaceSessionResources resources =
        _TrackedWorkspaceSessionResources();
    addTearDown(resources.disposeResources);
    resources.seedCommittedStroke();
    final WorkspaceBloc workspaceBloc = WorkspaceBloc(
      sessionFactory: resources.createOwnedHandle,
      initialSessionHandle: resources.createBorrowedHandle(),
    );
    addTearDown(workspaceBloc.close);

    workspaceBloc.add(const WorkspaceStarted());
    await _drainBlocQueue();
    workspaceBloc.add(const WorkspaceToolSelected(tool: InkTool.eraser));
    await _drainBlocQueue();
    workspaceBloc.add(const WorkspaceUndoRequested());
    await _drainBlocQueue();
    workspaceBloc.add(const WorkspaceRedoRequested());
    await _drainBlocQueue();

    expect(resources.controller.selectedTool, InkTool.eraser);
    expect(resources.controller.selectedEraserMode, InkEraserMode.stroke);
    expect(workspaceBloc.state.shellSnapshot?.selectedTool, InkTool.eraser);
    expect(
      workspaceBloc.state.shellSnapshot?.selectedEraserMode,
      InkEraserMode.stroke,
    );
    expect(workspaceBloc.state.shellSnapshot?.canUndo, isTrue);
  });

  test(
    'keeps shell state aligned when a controller mutation is rejected',
    () async {
      final _TrackedWorkspaceSessionResources resources =
          _TrackedWorkspaceSessionResources(rejectToolSelection: true);
      addTearDown(resources.disposeResources);
      final WorkspaceBloc workspaceBloc = WorkspaceBloc(
        sessionFactory: resources.createOwnedHandle,
        initialSessionHandle: resources.createBorrowedHandle(),
      );
      addTearDown(workspaceBloc.close);

      workspaceBloc.add(const WorkspaceStarted());
      await _drainBlocQueue();
      final InkTool initialTool =
          workspaceBloc.state.shellSnapshot!.selectedTool;

      workspaceBloc.add(const WorkspaceToolSelected(tool: InkTool.highlighter));
      await _drainBlocQueue();

      expect(workspaceBloc.state.shellSnapshot?.selectedTool, initialTool);
      expect(
        workspaceBloc.state.failureSnapshot?.rejectionReason,
        EditorCommandRejectionReason.unsupportedTool,
      );
    },
  );

  test(
    'does not dispose borrowed handles on replacement or bloc close',
    () async {
      final _TrackedWorkspaceSessionResources firstResources =
          _TrackedWorkspaceSessionResources();
      final _TrackedWorkspaceSessionResources secondResources =
          _TrackedWorkspaceSessionResources();
      addTearDown(firstResources.disposeResources);
      addTearDown(secondResources.disposeResources);
      final WorkspaceBloc workspaceBloc = WorkspaceBloc(
        sessionFactory: firstResources.createOwnedHandle,
        initialSessionHandle: firstResources.createBorrowedHandle(),
      );

      workspaceBloc.add(const WorkspaceStarted());
      await _drainBlocQueue();
      workspaceBloc.add(
        WorkspaceSessionReplaced(
          sessionHandle: secondResources.createBorrowedHandle(),
        ),
      );
      await _drainBlocQueue();
      await workspaceBloc.close();

      expect(firstResources.controllerDisposed, isFalse);
      expect(firstResources.runtimeDisposed, isFalse);
      expect(secondResources.controllerDisposed, isFalse);
      expect(secondResources.runtimeDisposed, isFalse);
    },
  );

  test('disposes owned handles on shutdown and bloc disposal', () async {
    final _TrackedWorkspaceSessionResources shutdownResources =
        _TrackedWorkspaceSessionResources();
    final WorkspaceBloc shutdownBloc = WorkspaceBloc(
      sessionFactory: shutdownResources.createOwnedHandle,
    );

    shutdownBloc.add(const WorkspaceStarted());
    await _drainBlocQueue();
    shutdownBloc.add(const WorkspaceShutdownRequested());
    await _drainBlocQueue();

    expect(shutdownResources.controllerDisposed, isTrue);
    expect(shutdownResources.runtimeDisposed, isTrue);
    await shutdownBloc.close();

    final _TrackedWorkspaceSessionResources closeResources =
        _TrackedWorkspaceSessionResources();
    final WorkspaceBloc closeBloc = WorkspaceBloc(
      sessionFactory: closeResources.createOwnedHandle,
    );

    closeBloc.add(const WorkspaceStarted());
    await _drainBlocQueue();
    await closeBloc.close();

    expect(closeResources.controllerDisposed, isTrue);
    expect(closeResources.runtimeDisposed, isTrue);
  });
}
