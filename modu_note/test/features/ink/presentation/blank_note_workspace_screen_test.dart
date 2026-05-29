import 'dart:convert';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/contributions/workbench_contribution.dart';
import 'package:modu_note/editor_core/domain/entities/ink_tool.dart';
import 'package:modu_note/editor_core/domain/entities/ink_note_document.dart';
import 'package:modu_note/editor_core/infrastructure/runtime/ink_editor_event_runtime.dart';
import 'package:modu_note/editor_core/session/ink_editor_controller.dart';
import 'package:modu_note/extensions/bridge/extension_bridge_models.dart';
import 'package:modu_note/extensions/host/extension_enablement_store.dart';
import 'package:modu_note/extensions/host/extension_host_controller.dart';
import 'package:modu_note/extensions/widgets/extension_widget_host.dart';
import 'package:modu_note/extensions/widgets/html_extension_widget_host.dart';
import 'package:modu_note/workbench/workspace/widgets/blank_note_workspace_screen.dart';
import 'package:modu_note/workbench/workspace/workspace_bloc.dart';
import 'package:modu_note/workbench/workspace/workspace_contributions.dart';
import 'package:modu_note/workbench/workspace/workspace_event.dart';
import 'package:modu_note/workbench/workspace/workspace_session_factory.dart';
import 'package:modu_note/workbench/workspace/workspace_session_handle.dart';
import 'package:modu_note/workbench/workspace/workspace_session_seed.dart';

/// Borrowed workspace session resources used by widget tests.
class _BorrowedWorkspaceSession {
  /// Creates borrowed workspace session resources for one test.
  _BorrowedWorkspaceSession({InkTool initialTool = InkTool.pen}) {
    eventRuntime = StreamInkEditorEventRuntime();
    controller = InkEditorController(
      initialTool: initialTool,
      eventRuntime: eventRuntime,
    );
  }

  late final InkEditorEventRuntime eventRuntime;
  late final InkEditorController controller;

  /// Creates a caller-owned session handle for the current resources.
  WorkspaceSessionHandle get handle {
    return WorkspaceSessionHandle.borrowed(
      controller: controller,
      eventRuntime: eventRuntime,
    );
  }

  /// Disposes the borrowed resources at the end of the test.
  void dispose() {
    controller.dispose();
    eventRuntime.dispose();
  }
}

/// Draws a single committed stylus stroke between two global points.
Future<void> _drawCommittedStroke({
  required WidgetTester tester,
  required Offset start,
  required Offset end,
}) async {
  final TestGesture stylus = await tester.createGesture(
    kind: PointerDeviceKind.stylus,
  );
  await stylus.down(start);
  await tester.pump();
  await stylus.moveTo(end);
  await tester.pump();
  await stylus.up();
  await tester.pumpAndSettle();
}

/// Sends a stylus tap to the provided global point.
Future<void> _stylusTapAt({
  required WidgetTester tester,
  required Offset location,
}) async {
  final TestGesture stylus = await tester.createGesture(
    kind: PointerDeviceKind.stylus,
  );
  await stylus.down(location);
  await tester.pump();
  await stylus.up();
  await tester.pumpAndSettle();
}

/// Sends one mouse-wheel event over the editor viewport.
Future<void> _sendMouseWheel({
  required WidgetTester tester,
  required Offset position,
  required Offset scrollDelta,
}) async {
  GestureBinding.instance.handlePointerEvent(
    PointerScrollEvent(
      kind: PointerDeviceKind.mouse,
      position: position,
      scrollDelta: scrollDelta,
    ),
  );
  await tester.pump();
}

/// Sends one trackpad pan zoom gesture sequence over the editor viewport.
Future<void> _sendTrackpadPanZoom({
  required WidgetTester tester,
  required Offset position,
  required double scale,
  Offset pan = Offset.zero,
}) async {
  GestureBinding.instance.handlePointerEvent(
    PointerPanZoomStartEvent(position: position),
  );
  GestureBinding.instance.handlePointerEvent(
    PointerPanZoomUpdateEvent(position: position, scale: scale, pan: pan),
  );
  GestureBinding.instance.handlePointerEvent(
    PointerPanZoomEndEvent(position: position),
  );
  await tester.pumpAndSettle();
}

/// Zooms the editor viewport with the desktop Ctrl/Cmd wheel fallback.
Future<void> _zoomViewportWithWheel({
  required WidgetTester tester,
  required Offset position,
}) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await _sendMouseWheel(
    tester: tester,
    position: position,
    scrollDelta: const Offset(0, -240),
  );
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pumpAndSettle();
}

/// Resolves a canvas-local point into the current global screen position.
Offset _canvasLocalToGlobal({
  required WidgetTester tester,
  required Finder canvasFinder,
  required Offset localOffset,
}) {
  return tester.getTopLeft(canvasFinder) + localOffset;
}

/// Pumps the workspace screen with one bloc-backed workspace host.
Future<WorkspaceBloc> _pumpWorkspaceScreen(
  WidgetTester tester, {
  WorkspaceSessionHandle? initialSessionHandle,
  WorkspaceSessionFactory? sessionFactory,
  WorkbenchContributionCatalog? contributionCatalog,
  ExtensionHostController? extensionHostController,
  ExtensionWidgetHost? extensionWidgetHost,
  Size surfaceSize = const Size(1200, 1400),
  bool useDocumentFirstShell = false,
}) async {
  final ExtensionHostController effectiveExtensionHostController =
      extensionHostController ?? _emptyExtensionHostController();
  final WorkspaceBloc workspaceBloc = WorkspaceBloc(
    sessionFactory: sessionFactory ?? createDefaultWorkspaceSession,
    initialSessionHandle: initialSessionHandle,
  )..add(const WorkspaceStarted());
  addTearDown(workspaceBloc.close);
  await tester.binding.setSurfaceSize(surfaceSize);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      home: BlocProvider<WorkspaceBloc>.value(
        value: workspaceBloc,
        child: BlankNoteWorkspaceScreen(
          title: 'Test Note',
          contextLabel: 'Library Note',
          contributionCatalog: contributionCatalog,
          extensionHostController: effectiveExtensionHostController,
          extensionWidgetHost:
              extensionWidgetHost ?? _FakeExtensionWidgetHost(),
          useDocumentFirstShell: useDocumentFirstShell,
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 100));
  return workspaceBloc;
}

ExtensionHostController _emptyExtensionHostController() {
  final Directory projectRoot = Directory.systemTemp.createTempSync(
    'modunote-empty-workspace-extensions-',
  );
  final ExtensionHostController controller =
      ExtensionHostController.projectLocal(
        projectRootPath: projectRoot.path,
        enablementStore: MemoryExtensionEnablementStore(),
      )..refresh();
  addTearDown(() {
    controller.dispose();
    projectRoot.deleteSync(recursive: true);
  });
  return controller;
}

/// Verifies widget-level editor shell behavior for the blank-note workspace.
void main() {
  testWidgets('reflects externally driven history changes in controls', (
    WidgetTester tester,
  ) async {
    final _BorrowedWorkspaceSession session = _BorrowedWorkspaceSession();
    addTearDown(session.dispose);

    await _pumpWorkspaceScreen(tester, initialSessionHandle: session.handle);

    OutlinedButton undoButton = tester.widget<OutlinedButton>(
      find.byKey(const Key('undo-button')),
    );
    OutlinedButton redoButton = tester.widget<OutlinedButton>(
      find.byKey(const Key('redo-button')),
    );
    expect(undoButton.onPressed, isNull);
    expect(redoButton.onPressed, isNull);

    session.controller.handlePointerDown(
      pointerId: 1,
      kind: PointerDeviceKind.stylus,
      localPosition: const Offset(120, 120),
      timeStamp: Duration.zero,
    );
    session.controller.handlePointerUp(
      pointerId: 1,
      kind: PointerDeviceKind.stylus,
      localPosition: const Offset(200, 180),
      timeStamp: const Duration(milliseconds: 12),
      pressure: 0.8,
      tilt: 0.2,
      orientation: 0.1,
    );
    await tester.pumpAndSettle();

    undoButton = tester.widget<OutlinedButton>(
      find.byKey(const Key('undo-button')),
    );
    redoButton = tester.widget<OutlinedButton>(
      find.byKey(const Key('redo-button')),
    );
    expect(find.text('Strokes 1'), findsOneWidget);
    expect(undoButton.onPressed, isNotNull);
    expect(redoButton.onPressed, isNull);

    session.controller.undo();
    await tester.pumpAndSettle();

    undoButton = tester.widget<OutlinedButton>(
      find.byKey(const Key('undo-button')),
    );
    redoButton = tester.widget<OutlinedButton>(
      find.byKey(const Key('redo-button')),
    );
    expect(find.text('Strokes 0'), findsOneWidget);
    expect(undoButton.onPressed, isNull);
    expect(redoButton.onPressed, isNotNull);
  });

  testWidgets('ignores touch gestures at the widget boundary', (
    WidgetTester tester,
  ) async {
    await _pumpWorkspaceScreen(tester);

    final Finder canvasFinder = find.byKey(const Key('ink-canvas'));
    final Offset start = tester.getCenter(canvasFinder) - const Offset(100, 50);
    final TestGesture gesture = await tester.createGesture(
      kind: PointerDeviceKind.touch,
    );

    await gesture.down(start);
    await tester.pump();
    await gesture.moveTo(start + const Offset(140, 60));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(find.text('Status Ready'), findsOneWidget);
    expect(find.text('Strokes 0'), findsOneWidget);
  });

  testWidgets('zooms and resets the editor viewport with desktop controls', (
    WidgetTester tester,
  ) async {
    await _pumpWorkspaceScreen(
      tester,
      surfaceSize: const Size(1200, 900),
      useDocumentFirstShell: true,
    );

    final Finder canvasFinder = find.byKey(const Key('ink-canvas'));
    final Rect initialCanvasRect = tester.getRect(canvasFinder);

    await _zoomViewportWithWheel(
      tester: tester,
      position: initialCanvasRect.center,
    );

    final Rect zoomedCanvasRect = tester.getRect(canvasFinder);
    expect(zoomedCanvasRect.width, greaterThan(initialCanvasRect.width));
    expect(zoomedCanvasRect.height, greaterThan(initialCanvasRect.height));

    await tester.tap(find.byKey(const Key('editor-viewport-reset-button')));
    await tester.pumpAndSettle();

    final Rect resetCanvasRect = tester.getRect(canvasFinder);
    expect(resetCanvasRect.width, closeTo(initialCanvasRect.width, 0.1));
    expect(resetCanvasRect.height, closeTo(initialCanvasRect.height, 0.1));
  });

  testWidgets(
    'treats trackpad pan and zoom as viewport input without strokes',
    (WidgetTester tester) async {
      await _pumpWorkspaceScreen(
        tester,
        surfaceSize: const Size(1200, 900),
        useDocumentFirstShell: true,
      );

      final Finder canvasFinder = find.byKey(const Key('ink-canvas'));
      final Rect initialCanvasRect = tester.getRect(canvasFinder);

      await _sendTrackpadPanZoom(
        tester: tester,
        position: initialCanvasRect.center,
        scale: 1.4,
        pan: const Offset(-48, -24),
      );

      final Rect transformedCanvasRect = tester.getRect(canvasFinder);
      expect(transformedCanvasRect.width, greaterThan(initialCanvasRect.width));
      expect(
        transformedCanvasRect.height,
        greaterThan(initialCanvasRect.height),
      );
      expect(find.text('Strokes 0'), findsOneWidget);
      expect(find.text('Status Ready'), findsOneWidget);
    },
  );

  testWidgets('keeps stylus drawing active while viewport input is ignored', (
    WidgetTester tester,
  ) async {
    await _pumpWorkspaceScreen(
      tester,
      surfaceSize: const Size(1200, 900),
      useDocumentFirstShell: true,
    );

    final Finder canvasFinder = find.byKey(const Key('ink-canvas'));
    final Offset start = tester.getCenter(canvasFinder);
    final TestGesture stylus = await tester.createGesture(
      kind: PointerDeviceKind.stylus,
    );

    await stylus.down(start);
    await tester.pump();
    final Rect activeCanvasRect = tester.getRect(canvasFinder);

    await _zoomViewportWithWheel(tester: tester, position: start);

    final Rect lockedCanvasRect = tester.getRect(canvasFinder);
    expect(lockedCanvasRect.width, closeTo(activeCanvasRect.width, 0.1));
    expect(lockedCanvasRect.height, closeTo(activeCanvasRect.height, 0.1));

    await stylus.moveTo(start + const Offset(80, 32));
    await tester.pump();
    await stylus.up();
    await tester.pumpAndSettle();

    expect(find.text('Strokes 1'), findsOneWidget);
  });

  testWidgets('commits stylus strokes after the viewport has been zoomed', (
    WidgetTester tester,
  ) async {
    await _pumpWorkspaceScreen(
      tester,
      surfaceSize: const Size(1200, 900),
      useDocumentFirstShell: true,
    );

    final Finder canvasFinder = find.byKey(const Key('ink-canvas'));
    final Offset center = tester.getCenter(canvasFinder);
    await _zoomViewportWithWheel(tester: tester, position: center);

    await _drawCommittedStroke(
      tester: tester,
      start: center - const Offset(42, 20),
      end: center + const Offset(42, 20),
    );

    expect(find.text('Strokes 1'), findsOneWidget);
  });

  testWidgets('renders the essential pen workbench tools', (
    WidgetTester tester,
  ) async {
    await _pumpWorkspaceScreen(tester);

    expect(find.byKey(const Key('pen-tool-button')), findsOneWidget);
    expect(find.byKey(const Key('highlighter-tool-button')), findsOneWidget);
    expect(find.byKey(const Key('eraser-tool-button')), findsOneWidget);
    expect(find.byKey(const Key('selection-tool-button')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('eraser-tool-button')),
        matching: find.byIcon(Icons.rectangle_outlined),
      ),
      findsOneWidget,
    );
  });

  testWidgets('places interactive controls in the wide left pane', (
    WidgetTester tester,
  ) async {
    await _pumpWorkspaceScreen(tester);

    final Offset penButtonTopLeft = tester.getTopLeft(
      find.byKey(const Key('pen-tool-button')),
    );
    final Offset canvasTopLeft = tester.getTopLeft(
      find.byKey(const Key('ink-canvas')),
    );

    expect(penButtonTopLeft.dx, lessThan(canvasTopLeft.dx));
    expect(find.text('Tools'), findsOneWidget);
    expect(find.text('History'), findsOneWidget);
  });

  testWidgets('renders the document-first note shell with floating controls', (
    WidgetTester tester,
  ) async {
    await _pumpWorkspaceScreen(
      tester,
      surfaceSize: const Size(1200, 900),
      useDocumentFirstShell: true,
    );

    expect(
      find.byKey(const Key('document-first-workspace-shell')),
      findsOneWidget,
    );
    final DecoratedBox shell = tester.widget<DecoratedBox>(
      find.byKey(const Key('document-first-workspace-shell')),
    );
    final BoxDecoration shellDecoration = shell.decoration as BoxDecoration;
    final IconButton activePenButton = tester.widget<IconButton>(
      find.descendant(
        of: find.byKey(const Key('pen-tool-button')),
        matching: find.byType(IconButton),
      ),
    );

    expect(shellDecoration.color, const Color(0xFFFAF9F5));
    expect(
      activePenButton.style?.backgroundColor?.resolve(<WidgetState>{}),
      const Color(0xFFCC785C),
    );
    expect(
      activePenButton.style?.foregroundColor?.resolve(<WidgetState>{}),
      const Color(0xFFFFFFFF),
    );
    expect(find.text('Test Note'), findsOneWidget);
    expect(find.byKey(const Key('workspace-back-button')), findsOneWidget);
    expect(find.byTooltip('Pen'), findsOneWidget);
    expect(find.byTooltip('Highlighter'), findsOneWidget);
    expect(find.byTooltip('Eraser'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('eraser-tool-button')),
        matching: find.byIcon(Icons.rectangle_outlined),
      ),
      findsOneWidget,
    );
    expect(find.byTooltip('Selection'), findsOneWidget);
    expect(find.byTooltip('Collaboration'), findsOneWidget);
    expect(find.text('Tools'), findsNothing);
    expect(find.byKey(const Key('runtime-run-button')), findsNothing);
    expect(find.text('Extensions'), findsNothing);

    final Offset toolbarTopLeft = tester.getTopLeft(
      find.byKey(const Key('pen-tool-button')),
    );
    final Offset canvasTopLeft = tester.getTopLeft(
      find.byKey(const Key('ink-canvas')),
    );
    expect(toolbarTopLeft.dy, lessThan(canvasTopLeft.dy));

    final Rect shellRect = tester.getRect(
      find.byKey(const Key('document-first-workspace-shell')),
    );
    final Rect canvasRect = tester.getRect(find.byKey(const Key('ink-canvas')));
    expect(canvasRect.left, closeTo(shellRect.left + 12, 0.1));
    expect(canvasRect.right, closeTo(shellRect.right - 12, 0.1));
    expect(canvasRect.bottom, closeTo(shellRect.bottom - 14, 0.1));

    final ClipRRect canvasClip = tester.widget<ClipRRect>(
      find.descendant(
        of: find.byKey(const Key('ink-canvas')),
        matching: find.byType(ClipRRect),
      ),
    );
    expect(canvasClip.borderRadius, BorderRadius.zero);
  });

  testWidgets('opens secondary panels on demand in the document-first shell', (
    WidgetTester tester,
  ) async {
    await _pumpWorkspaceScreen(
      tester,
      surfaceSize: const Size(1200, 900),
      useDocumentFirstShell: true,
    );

    expect(find.text('Extensions'), findsNothing);
    expect(find.byKey(const Key('runtime-run-button')), findsNothing);

    await tester.tap(find.byKey(const Key('document-inspector-panel-button')));
    await tester.pumpAndSettle();

    expect(find.text('Extensions'), findsOneWidget);

    await tester.tap(find.byKey(const Key('document-panel-close-button')));
    await tester.pumpAndSettle();

    expect(find.text('Extensions'), findsNothing);

    await tester.tap(find.byKey(const Key('document-runtime-panel-button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('runtime-run-button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('document-panel-close-button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('runtime-run-button')), findsNothing);
    expect(find.byKey(const Key('ink-canvas')), findsOneWidget);
  });

  testWidgets('widens document-first secondary panels by dragging the handle', (
    WidgetTester tester,
  ) async {
    await _pumpWorkspaceScreen(
      tester,
      surfaceSize: const Size(1200, 900),
      useDocumentFirstShell: true,
    );

    await tester.tap(find.byKey(const Key('document-inspector-panel-button')));
    await tester.pumpAndSettle();

    final Finder panelFinder = find.byKey(const Key('document-panel-sheet'));
    final Finder handleFinder = find.byKey(
      const Key('document-panel-resize-handle'),
    );
    final Rect initialPanelRect = tester.getRect(panelFinder);

    await tester.drag(handleFinder, const Offset(-160, 0));
    await tester.pumpAndSettle();

    final Rect widenedPanelRect = tester.getRect(panelFinder);
    expect(widenedPanelRect.width, greaterThan(initialPanelRect.width + 100));
    expect(widenedPanelRect.right, closeTo(initialPanelRect.right, 0.1));
  });

  testWidgets('clamps document-first secondary panels to the minimum width', (
    WidgetTester tester,
  ) async {
    await _pumpWorkspaceScreen(
      tester,
      surfaceSize: const Size(1200, 900),
      useDocumentFirstShell: true,
    );

    await tester.tap(find.byKey(const Key('document-inspector-panel-button')));
    await tester.pumpAndSettle();

    await tester.drag(
      find.byKey(const Key('document-panel-resize-handle')),
      const Offset(800, 0),
    );
    await tester.pumpAndSettle();

    final Rect narrowedPanelRect = tester.getRect(
      find.byKey(const Key('document-panel-sheet')),
    );
    expect(narrowedPanelRect.width, closeTo(320, 0.1));
  });

  testWidgets('keeps compact document-first panels non-resizable', (
    WidgetTester tester,
  ) async {
    await _pumpWorkspaceScreen(
      tester,
      surfaceSize: const Size(760, 900),
      useDocumentFirstShell: true,
    );

    await tester.tap(find.byKey(const Key('document-inspector-panel-button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('document-panel-sheet')), findsOneWidget);
    expect(find.byKey(const Key('document-panel-resize-handle')), findsNothing);
  });

  testWidgets('opens collaboration from secondary document panel actions', (
    WidgetTester tester,
  ) async {
    await _pumpWorkspaceScreen(
      tester,
      surfaceSize: const Size(1200, 900),
      useDocumentFirstShell: true,
    );

    expect(
      find.byKey(const Key('document-collaboration-panel-button')),
      findsOneWidget,
    );
    expect(find.text('Collaboration'), findsNothing);
    expect(find.text('Host'), findsNothing);

    await tester.tap(
      find.byKey(const Key('document-collaboration-panel-button')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Collaboration'), findsOneWidget);
    expect(find.text('Session'), findsNWidgets(2));
    expect(find.byKey(const Key('collaboration-session-tab')), findsOneWidget);
    expect(find.byKey(const Key('collaboration-chat-tab')), findsOneWidget);
    expect(
      find.text(
        'Host this local note and share the room code with one client.',
      ),
      findsOneWidget,
    );
    expect(find.text('Join'), findsNothing);
    expect(
      find.byKey(const Key('collaboration-create-room-button')),
      findsOneWidget,
    );
    final FilledButton createRoomButton = tester.widget<FilledButton>(
      find.byKey(const Key('collaboration-create-room-button')),
    );
    expect(createRoomButton.onPressed, isNotNull);
    expect(find.text('Not connected'), findsOneWidget);
    expect(
      find.byKey(const Key('collaboration-room-code-field')),
      findsNothing,
    );
    expect(
      find.byKey(const Key('collaboration-join-room-button')),
      findsNothing,
    );

    await tester.tap(find.byKey(const Key('document-panel-close-button')));
    await tester.pumpAndSettle();

    expect(find.text('Collaboration'), findsNothing);
    expect(find.byKey(const Key('pen-tool-button')), findsOneWidget);
  });

  testWidgets('keeps compact document-first controls reachable', (
    WidgetTester tester,
  ) async {
    await _pumpWorkspaceScreen(
      tester,
      surfaceSize: const Size(520, 900),
      useDocumentFirstShell: true,
    );

    expect(find.byKey(const Key('workspace-back-button')), findsOneWidget);
    expect(find.byKey(const Key('pen-tool-button')), findsOneWidget);
    expect(
      find.byKey(const Key('document-tool-options-button')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('ink-canvas')), findsOneWidget);

    await tester.tap(find.byKey(const Key('document-tool-options-button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('brush-size-increase-button')), findsOneWidget);
  });

  testWidgets('keeps document-first toolbar on the top row at mid widths', (
    WidgetTester tester,
  ) async {
    await _pumpWorkspaceScreen(
      tester,
      surfaceSize: const Size(900, 900),
      useDocumentFirstShell: true,
    );

    final Rect backButtonRect = tester.getRect(
      find.byKey(const Key('workspace-back-button')),
    );
    final Rect penButtonRect = tester.getRect(
      find.byKey(const Key('pen-tool-button')),
    );
    final Rect inspectorButtonRect = tester.getRect(
      find.byKey(const Key('document-inspector-panel-button')),
    );
    final Rect collaborationButtonRect = tester.getRect(
      find.byKey(const Key('document-collaboration-panel-button')),
    );

    expect(
      (penButtonRect.center.dy - inspectorButtonRect.center.dy).abs(),
      lessThanOrEqualTo(4),
    );
    expect(backButtonRect.overlaps(inspectorButtonRect), isFalse);
    expect(penButtonRect.overlaps(inspectorButtonRect), isFalse);
    expect(penButtonRect.overlaps(collaborationButtonRect), isFalse);
  });

  testWidgets(
    'uses compact chrome below the widened collaboration breakpoint',
    (WidgetTester tester) async {
      await _pumpWorkspaceScreen(
        tester,
        surfaceSize: const Size(880, 900),
        useDocumentFirstShell: true,
      );

      final Rect backButtonRect = tester.getRect(
        find.byKey(const Key('workspace-back-button')),
      );
      final Rect penButtonRect = tester.getRect(
        find.byKey(const Key('pen-tool-button')),
      );
      final Rect collaborationButtonRect = tester.getRect(
        find.byKey(const Key('document-collaboration-panel-button')),
      );

      expect(penButtonRect.top, greaterThan(backButtonRect.bottom));
      expect(backButtonRect.overlaps(collaborationButtonRect), isFalse);
      expect(penButtonRect.overlaps(collaborationButtonRect), isFalse);
    },
  );

  testWidgets('prevents compact document-first top chrome overlap', (
    WidgetTester tester,
  ) async {
    await _pumpWorkspaceScreen(
      tester,
      surfaceSize: const Size(820, 900),
      useDocumentFirstShell: true,
    );

    final Rect backButtonRect = tester.getRect(
      find.byKey(const Key('workspace-back-button')),
    );
    final Rect penButtonRect = tester.getRect(
      find.byKey(const Key('pen-tool-button')),
    );
    final Rect inspectorButtonRect = tester.getRect(
      find.byKey(const Key('document-inspector-panel-button')),
    );
    final Rect collaborationButtonRect = tester.getRect(
      find.byKey(const Key('document-collaboration-panel-button')),
    );

    expect(penButtonRect.top, greaterThan(backButtonRect.bottom));
    expect(backButtonRect.overlaps(inspectorButtonRect), isFalse);
    expect(penButtonRect.overlaps(inspectorButtonRect), isFalse);
    expect(penButtonRect.overlaps(collaborationButtonRect), isFalse);
  });

  testWidgets('renders history actions from command contributions', (
    WidgetTester tester,
  ) async {
    final WorkbenchContributionCatalog contributionCatalog =
        WorkbenchContributionCatalog(
          descriptors: const <WorkbenchContributionDescriptor>[
            WorkbenchCommandContributionDescriptor(
              id: 'test.history.undo',
              commandId: WorkspaceContributionCommandIds.undo,
              title: 'Undo via contribution',
            ),
            WorkbenchCommandContributionDescriptor(
              id: 'test.history.redo',
              commandId: WorkspaceContributionCommandIds.redo,
              title: 'Redo via contribution',
            ),
          ],
        );

    await _pumpWorkspaceScreen(
      tester,
      contributionCatalog: contributionCatalog,
    );

    expect(find.text('Undo via contribution'), findsOneWidget);
    expect(find.text('Redo via contribution'), findsOneWidget);
  });

  testWidgets('renders the inspector panel on wide workbench viewports', (
    WidgetTester tester,
  ) async {
    await _pumpWorkspaceScreen(tester);

    expect(find.text('Inspector'), findsWidgets);
    expect(find.text('Extensions'), findsOneWidget);
  });

  testWidgets(
    'renders host-discovered extensions in the inspector by default',
    (WidgetTester tester) async {
      final Directory projectRoot = Directory.systemTemp.createTempSync(
        'modunote-workspace-extensions-',
      );
      addTearDown(() {
        projectRoot.deleteSync(recursive: true);
      });
      _writeWorkspaceExtension(projectRoot);
      final ExtensionHostController extensionHostController =
          ExtensionHostController.projectLocal(
            projectRootPath: projectRoot.path,
            enablementStore: MemoryExtensionEnablementStore(),
          )..refresh();
      addTearDown(extensionHostController.dispose);

      await _pumpWorkspaceScreen(
        tester,
        extensionHostController: extensionHostController,
      );

      expect(find.text('Extensions'), findsOneWidget);
      expect(find.text('Lecture Timer'), findsWidgets);
      expect(extensionHostController.sessionRegistry.sessionSummaries, isEmpty);
    },
  );

  testWidgets('selects an extension panel from the inspector list', (
    WidgetTester tester,
  ) async {
    final Directory projectRoot = Directory.systemTemp.createTempSync(
      'modunote-workspace-select-extension-',
    );
    addTearDown(() {
      projectRoot.deleteSync(recursive: true);
    });
    _writeWorkspaceExtension(projectRoot);
    final ExtensionHostController extensionHostController =
        ExtensionHostController.projectLocal(
          projectRootPath: projectRoot.path,
          enablementStore: MemoryExtensionEnablementStore(),
        )..refresh();
    addTearDown(extensionHostController.dispose);

    await _pumpWorkspaceScreen(
      tester,
      extensionHostController: extensionHostController,
      extensionWidgetHost: const _FakeExtensionWidgetHost(),
    );

    expect(find.text('Extensions'), findsOneWidget);
    expect(extensionHostController.sessionRegistry.sessionSummaries, isEmpty);

    await tester.tap(
      find.byKey(const Key('extension-panel-row-modunote.lecture-timer.panel')),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Rendered extension panel: Lecture Timer'),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('extension-panel-back-button')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('extension-panel-back-button')));
    await tester.pumpAndSettle();

    expect(find.text('Extensions'), findsOneWidget);
    expect(
      find.byKey(const Key('extension-panel-row-modunote.lecture-timer.panel')),
      findsOneWidget,
    );
  });

  testWidgets('routes selected extension panel command buttons to the widget', (
    WidgetTester tester,
  ) async {
    final Directory projectRoot = Directory.systemTemp.createTempSync(
      'modunote-workspace-extension-command-',
    );
    addTearDown(() {
      projectRoot.deleteSync(recursive: true);
    });
    _writeWorkspaceExtension(projectRoot);
    final ExtensionHostController extensionHostController =
        ExtensionHostController.projectLocal(
          projectRootPath: projectRoot.path,
          enablementStore: MemoryExtensionEnablementStore(),
        )..refresh();
    final _CapturingExtensionWidgetHost widgetHost =
        _CapturingExtensionWidgetHost();
    addTearDown(extensionHostController.dispose);

    await _pumpWorkspaceScreen(
      tester,
      extensionHostController: extensionHostController,
      extensionWidgetHost: widgetHost,
    );

    await tester.tap(
      find.byKey(const Key('extension-panel-row-modunote.lecture-timer.panel')),
    );
    await tester.pumpAndSettle();
    final ExtensionWidgetBuildRequest request = widgetHost.requests.last;
    final Finder commandButtonFinder = find.byKey(
      const Key('extension-command-button-lecture-timer.start'),
    );
    FilledButton commandButton = tester.widget<FilledButton>(
      commandButtonFinder,
    );
    expect(commandButton.onPressed, isNull);

    await request.bridge.handle(
      const ExtensionBridgeRequest(
        requestId: 'host-command-ready',
        extensionId: 'modunote.lecture-timer',
        type: 'hostCommand.ready',
      ),
    );
    await tester.pump();
    await tester.pump();
    commandButton = tester.widget<FilledButton>(commandButtonFinder);
    expect(commandButton.onPressed, isNotNull);

    final Future<ExtensionBridgeHostMessage> nextMessage =
        request.session.messages.first;

    await tester.tap(commandButtonFinder);
    await tester.pumpAndSettle();
    final ExtensionBridgeHostMessage message = await nextMessage;

    expect(message.type, 'command.invoke');
    expect(message.payload, <String, Object?>{
      'commandId': 'lecture-timer.start',
      'arguments': <String, Object?>{},
    });
  });

  testWidgets(
    'routes document-first extension panel commands through the workspace bloc',
    (WidgetTester tester) async {
      final Directory projectRoot = Directory.systemTemp.createTempSync(
        'modunote-document-shell-extension-',
      );
      addTearDown(() {
        projectRoot.deleteSync(recursive: true);
      });
      _writeWorkspaceExtension(projectRoot);
      final ExtensionHostController extensionHostController =
          ExtensionHostController.projectLocal(
            projectRootPath: projectRoot.path,
            enablementStore: MemoryExtensionEnablementStore(),
          )..refresh();
      final _CapturingExtensionWidgetHost widgetHost =
          _CapturingExtensionWidgetHost();
      final _BorrowedWorkspaceSession session = _BorrowedWorkspaceSession();
      addTearDown(extensionHostController.dispose);
      addTearDown(session.dispose);

      await _pumpWorkspaceScreen(
        tester,
        initialSessionHandle: session.handle,
        extensionHostController: extensionHostController,
        extensionWidgetHost: widgetHost,
        surfaceSize: const Size(1200, 900),
        useDocumentFirstShell: true,
      );
      final Finder canvasFinder = find.byKey(const Key('ink-canvas'));
      await _drawCommittedStroke(
        tester: tester,
        start: tester.getCenter(canvasFinder) - const Offset(100, 50),
        end: tester.getCenter(canvasFinder) + const Offset(100, 50),
      );
      expect(find.text('Strokes 1'), findsOneWidget);

      await tester.tap(
        find.byKey(const Key('document-inspector-panel-button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(
          const Key('extension-panel-row-modunote.lecture-timer.panel'),
        ),
      );
      await tester.pumpAndSettle();

      final ExtensionWidgetBuildRequest request = widgetHost.requests.last;
      final ExtensionBridgeResponse response = await request.bridge.handle(
        const ExtensionBridgeRequest(
          requestId: 'document-shell-command',
          extensionId: 'modunote.lecture-timer',
          type: 'command.execute',
          payload: <String, Object?>{'commandId': 'editor.history.undo'},
        ),
      );
      await tester.pumpAndSettle();

      expect(response.isSuccess, isTrue);
      expect(find.text('Strokes 0'), findsOneWidget);
      expect(
        find.byKey(const Key('document-first-workspace-shell')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'keeps workspace controls clickable when extensions are installed',
    (WidgetTester tester) async {
      final Directory projectRoot = Directory.systemTemp.createTempSync(
        'modunote-workspace-clickable-extension-',
      );
      addTearDown(() {
        projectRoot.deleteSync(recursive: true);
      });
      _writeWorkspaceExtension(projectRoot);
      final ExtensionHostController extensionHostController =
          ExtensionHostController.projectLocal(
            projectRootPath: projectRoot.path,
            enablementStore: MemoryExtensionEnablementStore(),
          )..refresh();
      addTearDown(extensionHostController.dispose);

      await _pumpWorkspaceScreen(
        tester,
        extensionHostController: extensionHostController,
        extensionWidgetHost: const HtmlExtensionWidgetHost(),
      );

      await tester.tap(find.byKey(const Key('highlighter-tool-button')));
      await tester.pumpAndSettle();

      expect(find.text('Tool Highlighter'), findsOneWidget);
      expect(find.text('Extensions'), findsOneWidget);
      expect(extensionHostController.sessionRegistry.sessionSummaries, isEmpty);
    },
  );

  testWidgets('keeps the inspector selected when an extension is disabled', (
    WidgetTester tester,
  ) async {
    final Directory projectRoot = Directory.systemTemp.createTempSync(
      'modunote-workspace-disable-extension-',
    );
    addTearDown(() {
      projectRoot.deleteSync(recursive: true);
    });
    _writeWorkspaceExtension(projectRoot);
    final ExtensionHostController extensionHostController =
        ExtensionHostController.projectLocal(
          projectRootPath: projectRoot.path,
          enablementStore: MemoryExtensionEnablementStore(),
        )..refresh();
    addTearDown(extensionHostController.dispose);

    await _pumpWorkspaceScreen(
      tester,
      extensionHostController: extensionHostController,
    );

    expect(find.text('Extensions'), findsOneWidget);
    expect(find.text('Lecture Timer'), findsWidgets);
    expect(extensionHostController.sessionRegistry.sessionSummaries, isEmpty);

    await extensionHostController.setExtensionEnabled(
      'modunote.lecture-timer',
      isEnabled: false,
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Extensions'), findsOneWidget);
    expect(extensionHostController.sessionRegistry.sessionSummaries, isEmpty);
  });

  testWidgets('renders the runtime bottom panel contribution', (
    WidgetTester tester,
  ) async {
    await _pumpWorkspaceScreen(tester);

    expect(find.byKey(const Key('runtime-language-selector')), findsOneWidget);
    expect(find.byKey(const Key('runtime-run-button')), findsOneWidget);
    expect(find.text('No runtime output'), findsOneWidget);
  });

  testWidgets('hides the inspector panel on compact workbench viewports', (
    WidgetTester tester,
  ) async {
    await _pumpWorkspaceScreen(tester, surfaceSize: const Size(820, 1200));

    expect(find.text('Inspector'), findsNothing);
    expect(find.text('Extensions'), findsNothing);
    expect(find.byKey(const Key('ink-canvas')), findsOneWidget);
  });

  testWidgets('supports replacing an injected editor session safely', (
    WidgetTester tester,
  ) async {
    final _BorrowedWorkspaceSession firstSession = _BorrowedWorkspaceSession();
    final _BorrowedWorkspaceSession secondSession = _BorrowedWorkspaceSession(
      initialTool: InkTool.highlighter,
    );
    addTearDown(firstSession.dispose);
    addTearDown(secondSession.dispose);

    final WorkspaceBloc workspaceBloc = await _pumpWorkspaceScreen(
      tester,
      initialSessionHandle: firstSession.handle,
    );

    workspaceBloc.add(
      WorkspaceSessionReplaced(sessionHandle: secondSession.handle),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Strokes 0'), findsOneWidget);
    expect(find.text('Tool Highlighter'), findsOneWidget);
  });

  testWidgets(
    'retries seeded startup from the failure view with the same note context',
    (WidgetTester tester) async {
      final _BorrowedWorkspaceSession session = _BorrowedWorkspaceSession();
      addTearDown(session.dispose);
      final InkNoteDocument seededDocument = InkNoteDocument.empty(
        documentId: 'document-widget-retry',
        firstPageId: 'page-widget-retry',
      ).replaceMetadata(<String, String>{'title': 'Widget retry note'});
      final WorkspaceSessionSeed sessionSeed = WorkspaceSessionSeed(
        initialDocument: seededDocument,
        initialTool: InkTool.highlighter,
      );
      final List<WorkspaceSessionSeed?> requestedSeeds =
          <WorkspaceSessionSeed?>[];
      int startupAttemptCount = 0;
      final WorkspaceBloc workspaceBloc = WorkspaceBloc(
        sessionFactory: ({WorkspaceSessionSeed? seed}) {
          requestedSeeds.add(seed);
          startupAttemptCount += 1;
          if (startupAttemptCount == 1) {
            throw StateError('widget seeded startup failed');
          }
          if (seed?.initialDocument != null) {
            session.controller.loadDocument(document: seed!.initialDocument!);
          }
          if (seed != null &&
              session.controller.selectedTool != seed.initialTool) {
            session.controller.selectTool(seed.initialTool);
          }
          return WorkspaceSessionHandle.borrowed(
            controller: session.controller,
            eventRuntime: session.eventRuntime,
          );
        },
      )..add(WorkspaceStarted(sessionSeed: sessionSeed));
      final ExtensionHostController extensionHostController =
          _emptyExtensionHostController();
      addTearDown(workspaceBloc.close);
      await tester.binding.setSurfaceSize(const Size(1200, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider<WorkspaceBloc>.value(
            value: workspaceBloc,
            child: BlankNoteWorkspaceScreen(
              extensionHostController: extensionHostController,
              extensionWidgetHost: const _FakeExtensionWidgetHost(),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('workspace-retry-button')), findsOneWidget);

      await tester.tap(find.byKey(const Key('workspace-retry-button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('workspace-retry-button')), findsNothing);
      expect(workspaceBloc.state.isReady, isTrue);
      expect(
        workspaceBloc.state.shellSnapshot?.selectedTool,
        InkTool.highlighter,
      );
      expect(session.controller.document, seededDocument);
      expect(requestedSeeds, hasLength(2));
      expect(identical(requestedSeeds[0], sessionSeed), isTrue);
      expect(identical(requestedSeeds[1], sessionSeed), isTrue);
    },
  );

  testWidgets('supports whole-stroke erasing from the workbench', (
    WidgetTester tester,
  ) async {
    final _BorrowedWorkspaceSession session = _BorrowedWorkspaceSession();
    addTearDown(session.dispose);

    await _pumpWorkspaceScreen(tester, initialSessionHandle: session.handle);

    final Finder canvasFinder = find.byKey(const Key('ink-canvas'));
    final Offset localStart =
        tester.getCenter(canvasFinder) -
        tester.getTopLeft(canvasFinder) -
        const Offset(100, 60);
    final Offset localEnd = localStart + const Offset(120, 80);
    await _drawCommittedStroke(
      tester: tester,
      start: _canvasLocalToGlobal(
        tester: tester,
        canvasFinder: canvasFinder,
        localOffset: localStart,
      ),
      end: _canvasLocalToGlobal(
        tester: tester,
        canvasFinder: canvasFinder,
        localOffset: localEnd,
      ),
    );

    expect(session.controller.currentPage.strokes.length, 1);
    expect(find.text('Strokes 1'), findsOneWidget);

    await tester.tap(find.byKey(const Key('eraser-tool-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('segment-eraser-mode-button')), findsNothing);
    expect(find.byKey(const Key('stroke-eraser-mode-button')), findsNothing);
    await _stylusTapAt(
      tester: tester,
      location: _canvasLocalToGlobal(
        tester: tester,
        canvasFinder: canvasFinder,
        localOffset: localStart + const Offset(60, 40),
      ),
    );

    expect(session.controller.currentPage.strokes.length, 0);
    expect(find.text('Strokes 0'), findsOneWidget);
  });

  testWidgets('supports selecting and deleting a committed stroke', (
    WidgetTester tester,
  ) async {
    final _BorrowedWorkspaceSession session = _BorrowedWorkspaceSession();
    addTearDown(session.dispose);

    await _pumpWorkspaceScreen(tester, initialSessionHandle: session.handle);

    final Finder canvasFinder = find.byKey(const Key('ink-canvas'));
    final Offset localStart =
        tester.getCenter(canvasFinder) -
        tester.getTopLeft(canvasFinder) -
        const Offset(100, 60);
    final Offset localEnd = localStart + const Offset(120, 80);
    await _drawCommittedStroke(
      tester: tester,
      start: _canvasLocalToGlobal(
        tester: tester,
        canvasFinder: canvasFinder,
        localOffset: localStart,
      ),
      end: _canvasLocalToGlobal(
        tester: tester,
        canvasFinder: canvasFinder,
        localOffset: localEnd,
      ),
    );

    await tester.tap(find.byKey(const Key('selection-tool-button')));
    await tester.pumpAndSettle();
    await _stylusTapAt(
      tester: tester,
      location: _canvasLocalToGlobal(
        tester: tester,
        canvasFinder: canvasFinder,
        localOffset: localStart + const Offset(30, 20),
      ),
    );

    expect(session.controller.selectedStrokeIds.length, 1);
    expect(find.text('Status Selected 1'), findsOneWidget);

    await tester.tap(find.byKey(const Key('selection-delete-button')));
    await tester.pumpAndSettle();

    expect(session.controller.currentPage.strokes.length, 0);
    expect(find.text('Strokes 0'), findsOneWidget);
  });
}

class _FakeExtensionWidgetHost implements ExtensionWidgetHost {
  const _FakeExtensionWidgetHost();

  @override
  Widget buildPanel(ExtensionWidgetBuildRequest request) {
    return Text('Rendered extension panel: ${request.panel.title}');
  }
}

/// Captures extension panel build requests for bridge-level assertions.
class _CapturingExtensionWidgetHost implements ExtensionWidgetHost {
  /// Captured panel build requests.
  final List<ExtensionWidgetBuildRequest> requests =
      <ExtensionWidgetBuildRequest>[];

  @override
  Widget buildPanel(ExtensionWidgetBuildRequest request) {
    requests.add(request);
    return Text('Rendered extension panel: ${request.panel.title}');
  }
}

/// Writes a minimal valid extension fixture under a project root.
void _writeWorkspaceExtension(Directory projectRoot) {
  final Directory extensionRoot = Directory(
    '${projectRoot.path}/extensions/lecture-timer',
  )..createSync(recursive: true);
  final Directory htmlRoot = Directory('${extensionRoot.path}/dist/widget')
    ..createSync(recursive: true);
  File(
    '${htmlRoot.path}/index.html',
  ).writeAsStringSync('<!doctype html><html><body></body></html>');
  File('${extensionRoot.path}/package.json').writeAsStringSync(
    jsonEncode(<String, Object?>{
      'name': 'modunote-lecture-timer',
      'version': '0.1.0',
      'moduNote': <String, Object?>{
        'id': 'modunote.lecture-timer',
        'displayName': 'Lecture Timer',
        'engines': <String, Object?>{'moduNote': '^0.1.0'},
        'activationEvents': <String>['onWorkbenchReady'],
        'contributes': <String, Object?>{
          'panels': <Object?>[
            <String, Object?>{
              'id': 'modunote.lecture-timer.panel',
              'title': 'Lecture Timer',
              'placement': 'rightPanel',
              'html': 'dist/widget/index.html',
            },
          ],
          'commands': <Object?>[
            <String, Object?>{
              'command': 'lecture-timer.start',
              'title': 'Start Timer',
              'handler': 'widget',
            },
          ],
        },
        'capabilities': <String>[
          'state:read:workspace.snapshot',
          'commands:execute:editor.history.undo',
          'commands:execute:editor.history.redo',
        ],
      },
    }),
  );
}
