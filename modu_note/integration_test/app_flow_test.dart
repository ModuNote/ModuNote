import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:modu_note/app/app.dart';
import 'package:modu_note/workbench/library/library_bloc.dart';
import 'package:modu_note/workbench/library/library_models.dart';

/// Returns the stable runtime note identifier for the provided note title.
String _noteIdByTitle(WidgetTester tester, String title) {
  final Element sidebarElement = tester.element(
    find.byKey(const Key('library-sidebar')),
  );
  final LibraryBloc libraryBloc = sidebarElement.read<LibraryBloc>();
  return libraryBloc.state.notesById.values.firstWhere((LibraryNoteEntry note) {
    return note.title == title;
  }).id;
}

/// Exercises the library-first app flow through Flutter's integration binding.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('creates, edits, returns, and reopens a note', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const ModuNoteApp());
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('library-sidebar')), findsOneWidget);

    await tester.tap(find.byKey(const Key('library-create-fab')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('create-note-action')));
    await tester.pumpAndSettle();

    final Finder canvasFinder = find.byKey(const Key('ink-canvas'));
    final Offset start = tester.getCenter(canvasFinder) - const Offset(140, 80);

    final TestGesture touchGesture = await tester.createGesture(
      kind: PointerDeviceKind.touch,
    );
    await touchGesture.down(start);
    await tester.pump();
    await touchGesture.moveTo(start + const Offset(80, 40));
    await tester.pump();
    await touchGesture.up();
    await tester.pumpAndSettle();

    expect(find.text('Strokes 0'), findsOneWidget);

    final TestGesture stylusGesture = await tester.createGesture(
      kind: PointerDeviceKind.stylus,
    );
    await stylusGesture.down(start);
    await tester.pump();
    await stylusGesture.moveTo(start + const Offset(200, 100));
    await tester.pump();
    await stylusGesture.up();
    await tester.pumpAndSettle();

    expect(find.text('Status Ready'), findsOneWidget);
    expect(find.text('Strokes 1'), findsOneWidget);

    await tester.tap(find.byKey(const Key('undo-button')));
    await tester.pumpAndSettle();
    expect(find.text('Strokes 0'), findsOneWidget);

    await tester.tap(find.byKey(const Key('redo-button')));
    await tester.pumpAndSettle();
    expect(find.text('Strokes 1'), findsOneWidget);

    await tester.tap(find.byKey(const Key('workspace-back-button')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Untitled Note 4').first);
    await tester.pumpAndSettle();

    expect(find.text('Strokes 1'), findsOneWidget);
  });

  testWidgets('opens a note from quick open by stable note identity', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const ModuNoteApp());
    await tester.pumpAndSettle();

    final String noteId = _noteIdByTitle(tester, 'Week 6 Lecture');

    await tester.tap(find.byKey(const Key('library-sidebar-search-button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('quick-open-field')), noteId);
    await tester.pumpAndSettle();

    expect(find.byKey(Key('quick-open-note-$noteId')), findsOneWidget);

    await tester.tap(find.byKey(Key('quick-open-note-$noteId')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('workspace-back-button')), findsOneWidget);
    expect(find.text('Week 6 Lecture'), findsOneWidget);
  });
}
