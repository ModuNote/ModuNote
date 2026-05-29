import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/workbench/layout/panes_workbench_layout_host.dart';

/// Verifies the concrete fixed panes workbench layout adapter.
void main() {
  testWidgets('renders deterministic fixed workbench regions', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        auxiliaryPanel: const Text('auxiliary'),
        bottomPanel: const Text('bottom'),
      ),
    );

    expect(find.text('controls'), findsOneWidget);
    expect(find.text('editor'), findsOneWidget);
    expect(find.text('auxiliary'), findsOneWidget);
    expect(find.text('bottom'), findsOneWidget);
  });

  testWidgets('keeps controls content clickable beside fixed panes', (
    WidgetTester tester,
  ) async {
    int tapCount = 0;
    await tester.pumpWidget(
      _host(
        controlsPanel: TextButton(
          key: const Key('fixed-controls-test-button'),
          onPressed: () {
            tapCount += 1;
          },
          child: const Text('Controls action'),
        ),
        auxiliaryPanel: const Text('auxiliary'),
      ),
    );

    await tester.tap(find.byKey(const Key('fixed-controls-test-button')));
    await tester.pump();

    expect(tapCount, 1);
  });

  testWidgets('does not remount selected panel content on parent rebuilds', (
    WidgetTester tester,
  ) async {
    final List<String> mountedPanels = <String>[];
    int rebuildCount = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) {
              return Column(
                children: <Widget>[
                  TextButton(
                    key: const Key('parent-rebuild-button'),
                    onPressed: () {
                      setState(() {
                        rebuildCount += 1;
                      });
                    },
                    child: Text('Rebuild $rebuildCount'),
                  ),
                  Expanded(
                    child: _hostBody(
                      auxiliaryPanel: _MountCountingPanel(
                        key: const ValueKey<String>('selected-panel'),
                        panelId: 'selected-panel',
                        mountedPanels: mountedPanels,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );

    expect(mountedPanels, <String>['selected-panel']);

    await tester.tap(find.byKey(const Key('parent-rebuild-button')));
    await tester.pump();

    expect(rebuildCount, 1);
    expect(mountedPanels, <String>['selected-panel']);
  });

  testWidgets('renders the editor without optional panels', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(controlsPanel: null));

    expect(find.text('editor'), findsOneWidget);
    expect(find.text('controls'), findsNothing);
    expect(find.text('auxiliary'), findsNothing);
    expect(find.text('bottom'), findsNothing);
  });
}

Widget _host({
  Widget? controlsPanel = const Text('controls'),
  Widget? auxiliaryPanel,
  Widget? bottomPanel,
}) {
  return MaterialApp(
    home: Scaffold(
      body: SizedBox(
        width: 1200,
        height: 900,
        child: _hostBody(
          controlsPanel: controlsPanel,
          auxiliaryPanel: auxiliaryPanel,
          bottomPanel: bottomPanel,
        ),
      ),
    ),
  );
}

Widget _hostBody({
  Widget? controlsPanel = const Text('controls'),
  Widget? auxiliaryPanel,
  Widget? bottomPanel,
}) {
  return PanesWorkbenchLayoutHost(
    controlsPanel: controlsPanel,
    editorRegion: const Text('editor'),
    auxiliaryPanel: auxiliaryPanel,
    bottomPanel: bottomPanel,
  );
}

class _MountCountingPanel extends StatefulWidget {
  /// Creates a panel that records when it is mounted.
  const _MountCountingPanel({
    super.key,
    required this.panelId,
    required this.mountedPanels,
  });

  /// Contribution identifier for the represented panel.
  final String panelId;

  /// Shared mount log used by the test.
  final List<String> mountedPanels;

  @override
  State<_MountCountingPanel> createState() {
    return _MountCountingPanelState();
  }
}

class _MountCountingPanelState extends State<_MountCountingPanel> {
  @override
  void initState() {
    super.initState();
    widget.mountedPanels.add(widget.panelId);
  }

  @override
  Widget build(BuildContext context) {
    return Text('content:${widget.panelId}');
  }
}
