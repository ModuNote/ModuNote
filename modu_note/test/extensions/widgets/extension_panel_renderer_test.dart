import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/contributions/workbench_contribution.dart';
import 'package:modu_note/extensions/bridge/extension_bridge_models.dart';
import 'package:modu_note/extensions/host/extension_contribution_adapter.dart';
import 'package:modu_note/extensions/host/extension_diagnostic.dart';
import 'package:modu_note/extensions/host/extension_enablement_store.dart';
import 'package:modu_note/extensions/host/extension_host_controller.dart';
import 'package:modu_note/extensions/manifest/extension_manifest.dart';
import 'package:modu_note/extensions/widgets/extension_panel_renderer.dart';
import 'package:modu_note/extensions/widgets/extension_widget_host.dart';

/// Verifies host-owned rendering of selected extension panel descriptors.
void main() {
  testWidgets('renders an enabled extension panel through the widget layer', (
    WidgetTester tester,
  ) async {
    final _ExtensionFixture fixture = await _ExtensionFixture.create();
    addTearDown(fixture.dispose);
    final _CapturingExtensionWidgetHost widgetHost =
        _CapturingExtensionWidgetHost();
    final List<String> executedCommands = <String>[];
    final List<ExtensionDiagnostic> diagnostics = <ExtensionDiagnostic>[];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ExtensionPanelRenderer(
            descriptor: fixture.panelDescriptor,
            extensionHostController: fixture.controller,
            widgetHost: widgetHost,
            bridgeContext: ExtensionPanelBridgeContext(
              commandExecutor:
                  (String commandId, Map<String, Object?> arguments) async {
                    executedCommands.add(commandId);
                    return <String, Object?>{'accepted': true};
                  },
              snapshotReader: (Iterable<String> fields) {
                return <String, Object?>{
                  for (final String field in fields) field: 'value',
                };
              },
              diagnosticSink: diagnostics.add,
            ),
          ),
        ),
      ),
    );

    expect(find.text('Rendered Demo Panel'), findsOneWidget);
    expect(fixture.controller.state.sessionSummaries, hasLength(1));
    expect(
      fixture.controller.state.sessionSummaries.single.isCommandHandlerReady,
      isFalse,
    );
    final ExtensionWidgetBuildRequest request = widgetHost.requests.single;

    final ExtensionBridgeResponse snapshotResponse = await request.bridge
        .handle(
          const ExtensionBridgeRequest(
            requestId: 'request-1',
            extensionId: 'modunote.demo',
            type: 'state.getSnapshot',
            payload: <String, Object?>{
              'fields': <String>['documentId'],
            },
          ),
        );
    final ExtensionBridgeResponse commandResponse = await request.bridge.handle(
      const ExtensionBridgeRequest(
        requestId: 'request-2',
        extensionId: 'modunote.demo',
        type: 'command.execute',
        payload: <String, Object?>{'commandId': 'editor.history.undo'},
      ),
    );

    expect(snapshotResponse.payload['snapshot'], <String, Object?>{
      'documentId': 'value',
    });
    expect(commandResponse.isSuccess, isTrue);
    expect(executedCommands, <String>['editor.history.undo']);
    expect(diagnostics, isEmpty);
  });

  testWidgets('publishes widget host command readiness from bridge messages', (
    WidgetTester tester,
  ) async {
    final _ExtensionFixture fixture = await _ExtensionFixture.create();
    addTearDown(fixture.dispose);
    final _CapturingExtensionWidgetHost widgetHost =
        _CapturingExtensionWidgetHost();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ExtensionPanelRenderer(
            descriptor: fixture.panelDescriptor,
            extensionHostController: fixture.controller,
            widgetHost: widgetHost,
            bridgeContext: const ExtensionPanelBridgeContext(),
          ),
        ),
      ),
    );
    final ExtensionWidgetBuildRequest request = widgetHost.requests.single;

    await request.bridge.handle(
      const ExtensionBridgeRequest(
        requestId: 'request-ready',
        extensionId: 'modunote.demo',
        type: 'hostCommand.ready',
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(
      fixture.controller.state.sessionSummaries.single.isCommandHandlerReady,
      isTrue,
    );

    final ExtensionBridgeResponse unavailableResponse = await request.bridge
        .handle(
          const ExtensionBridgeRequest(
            requestId: 'request-unavailable',
            extensionId: 'modunote.demo',
            type: 'hostCommand.unavailable',
          ),
        );
    expect(unavailableResponse.isSuccess, isTrue);
    await tester.pump();
    await tester.pump();

    expect(
      fixture.controller.state.sessionSummaries.single.isCommandHandlerReady,
      isFalse,
    );
  });

  testWidgets(
    'does not create a widget session for disabled extension panels',
    (WidgetTester tester) async {
      final _ExtensionFixture fixture = await _ExtensionFixture.create();
      addTearDown(fixture.dispose);
      await fixture.controller.setExtensionEnabled(
        'modunote.demo',
        isEnabled: false,
      );
      final _CapturingExtensionWidgetHost widgetHost =
          _CapturingExtensionWidgetHost();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ExtensionPanelRenderer(
              descriptor: fixture.panelDescriptor,
              extensionHostController: fixture.controller,
              widgetHost: widgetHost,
              bridgeContext: const ExtensionPanelBridgeContext(),
            ),
          ),
        ),
      );

      expect(find.text('Demo Panel unavailable'), findsOneWidget);
      expect(widgetHost.requests, isEmpty);
      expect(fixture.controller.state.sessionSummaries, isEmpty);
      expect(
        fixture.controller.state.discoveryResult.diagnostics.last.reason,
        'extension-disabled',
      );
    },
  );

  testWidgets('disposes the widget session when unmounted', (
    WidgetTester tester,
  ) async {
    final _ExtensionFixture fixture = await _ExtensionFixture.create();
    addTearDown(fixture.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ExtensionPanelRenderer(
            descriptor: fixture.panelDescriptor,
            extensionHostController: fixture.controller,
            widgetHost: _CapturingExtensionWidgetHost(),
            bridgeContext: const ExtensionPanelBridgeContext(),
          ),
        ),
      ),
    );
    expect(fixture.controller.state.sessionSummaries, hasLength(1));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();

    expect(fixture.controller.sessionRegistry.sessionSummaries, isEmpty);
  });
}

class _ExtensionFixture {
  _ExtensionFixture({
    required this.projectRoot,
    required this.controller,
    required this.panelDescriptor,
  });

  final Directory projectRoot;
  final ExtensionHostController controller;
  final WorkbenchPanelContributionDescriptor panelDescriptor;

  static Future<_ExtensionFixture> create() async {
    final Directory projectRoot = Directory.systemTemp.createTempSync(
      'modunote-extension-panel-renderer-',
    );
    _writePackage(projectRoot);
    final ExtensionHostController controller =
        ExtensionHostController.projectLocal(
          projectRootPath: projectRoot.path,
          enablementStore: MemoryExtensionEnablementStore(),
        );
    await controller.refresh();
    final ExtensionPackageManifest package = controller.state.extensions.single;
    final WorkbenchContribution contribution =
        const ExtensionContributionAdapter().contributionsFor(package).first;
    return _ExtensionFixture(
      projectRoot: projectRoot,
      controller: controller,
      panelDescriptor:
          contribution.descriptor as WorkbenchPanelContributionDescriptor,
    );
  }

  void dispose() {
    controller.dispose();
    projectRoot.deleteSync(recursive: true);
  }
}

class _CapturingExtensionWidgetHost implements ExtensionWidgetHost {
  final List<ExtensionWidgetBuildRequest> requests =
      <ExtensionWidgetBuildRequest>[];

  @override
  Widget buildPanel(ExtensionWidgetBuildRequest request) {
    requests.add(request);
    return Text('Rendered ${request.panel.title}');
  }
}

void _writePackage(Directory projectRoot) {
  final Directory extensionRoot = Directory(
    '${projectRoot.path}/extensions/demo',
  )..createSync(recursive: true);
  final Directory htmlRoot = Directory('${extensionRoot.path}/dist')
    ..createSync(recursive: true);
  File(
    '${htmlRoot.path}/index.html',
  ).writeAsStringSync('<!doctype html><html><body></body></html>');
  File('${extensionRoot.path}/package.json').writeAsStringSync(
    jsonEncode(<String, Object?>{
      'name': 'modunote-demo',
      'version': '0.1.0',
      'moduNote': <String, Object?>{
        'id': 'modunote.demo',
        'displayName': 'Demo',
        'engines': <String, Object?>{'moduNote': '^0.1.0'},
        'activationEvents': <String>['onWorkbenchReady'],
        'contributes': <String, Object?>{
          'panels': <Object?>[
            <String, Object?>{
              'id': 'modunote.demo.panel',
              'title': 'Demo Panel',
              'placement': 'rightPanel',
              'html': 'dist/index.html',
            },
          ],
        },
        'capabilities': <String>[
          'state:read:workspace.snapshot',
          'commands:execute:editor.history.undo',
        ],
      },
    }),
  );
}
