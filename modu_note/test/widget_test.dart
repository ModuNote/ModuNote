import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:modu_note/app/app.dart';

Future<void> _pumpWorkspaceFrames(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 100));
}

/// Verifies that the ModuNote app boots into the library shell and opens notes.
void main() {
  testWidgets('boots into the library-first home shell', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const ModuNoteApp());
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('library-sidebar')), findsOneWidget);
    expect(find.byKey(const Key('library-create-fab')), findsOneWidget);
    expect(find.byKey(const Key('ink-canvas')), findsNothing);
  });

  testWidgets('creates a blank note and supports draw, undo, and redo', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const ModuNoteApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('library-create-fab')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('create-note-action')));
    await _pumpWorkspaceFrames(tester);

    final Finder canvasFinder = find.byKey(const Key('ink-canvas'));
    final Offset start = tester.getCenter(canvasFinder) - const Offset(120, 80);
    final TestGesture gesture = await tester.createGesture(
      kind: PointerDeviceKind.stylus,
    );

    await gesture.down(start);
    await tester.pump();

    expect(find.text('Status Inking'), findsOneWidget);

    await gesture.moveTo(start + const Offset(180, 90));
    await tester.pump();
    await gesture.up();
    await _pumpWorkspaceFrames(tester);

    expect(find.text('Status Ready'), findsOneWidget);
    expect(find.text('Strokes 1'), findsOneWidget);

    await tester.tap(find.byKey(const Key('undo-button')));
    await _pumpWorkspaceFrames(tester);
    expect(find.text('Strokes 0'), findsOneWidget);

    await tester.tap(find.byKey(const Key('redo-button')));
    await _pumpWorkspaceFrames(tester);
    expect(find.text('Strokes 1'), findsOneWidget);
  });
}
