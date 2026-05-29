import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:integration_test/integration_test.dart';
import 'package:modu_note/extensions/bridge/extension_bridge.dart';
import 'package:modu_note/extensions/host/extension_diagnostic.dart';
import 'package:modu_note/extensions/manifest/extension_manifest.dart';
import 'package:modu_note/extensions/widgets/extension_widget_host.dart';
import 'package:modu_note/extensions/widgets/extension_widget_session.dart';
import 'package:modu_note/extensions/widgets/html_extension_widget_host.dart';

/// Exercises the real InAppWebView bridge against a prepared local widget URL.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('loads local widget HTML and completes JS bridge calls', (
    WidgetTester tester,
  ) async {
    if (Platform.isLinux) {
      return;
    }
    final _SmokeWidgetHarness harness = _SmokeWidgetHarness.create('''
<!doctype html>
<html>
  <head>
    <meta charset="utf-8">
    <script>
      (async function () {
        const snapshot = await moduNote.state.getSnapshot({ fields: ["documentId"] });
        await moduNote.diagnostics.log("snapshot:" + snapshot.documentId);
      }());
    </script>
  </head>
  <body>Smoke</body>
</html>
''');
    addTearDown(harness.dispose);

    await _pumpSmokeWidgetPanel(tester, harness);
    await _waitForDiagnostic(
      tester,
      harness.diagnostics,
      'widget-diagnostic:snapshot:smoke-note',
    );

    expect(
      harness.diagnostics.map(_diagnosticSummary),
      contains('widget-diagnostic:snapshot:smoke-note'),
    );
    final InAppWebView webView = tester.widget<InAppWebView>(
      find.byKey(const Key('extension-widget-inappwebview')),
    );
    final Set<Factory<OneSequenceGestureRecognizer>>? gestureRecognizers =
        webView.platform.params.gestureRecognizers;
    expect(gestureRecognizers, isNotNull);
    expect(gestureRecognizers, hasLength(1));
    final OneSequenceGestureRecognizer recognizer = gestureRecognizers!.single
        .constructor();
    addTearDown(recognizer.dispose);
    expect(recognizer, isA<EagerGestureRecognizer>());
    expect(webView.platform.params.preventGestureDelay, isTrue);
  });
}

/// Test harness for a temporary HTML extension widget package.
final class _SmokeWidgetHarness {
  _SmokeWidgetHarness._({
    required this.root,
    required this.package,
    required this.session,
    required this.bridge,
    required this.diagnostics,
  });

  /// Temporary package root served by the local widget asset runtime.
  final Directory root;

  /// Parsed extension package manifest.
  final ExtensionPackageManifest package;

  /// Active extension widget session.
  final ExtensionWidgetSession session;

  /// Bridge used by the WebView-hosted widget.
  final ExtensionBridge bridge;

  /// Diagnostics emitted by the extension bridge.
  final List<ExtensionDiagnostic> diagnostics;

  /// Creates a temporary package containing [html].
  static _SmokeWidgetHarness create(String html) {
    final Directory root = Directory.systemTemp.createTempSync(
      'modunote-inappwebview-smoke-',
    );
    final Directory dist = Directory('${root.path}/dist')..createSync();
    File('${dist.path}/index.html').writeAsStringSync(html);
    final ExtensionPackageManifest package =
        ExtensionPackageManifest.fromJsonString(
          jsonEncode(_packageJson()),
          packageRootPath: root.path,
        );
    final ExtensionWidgetSession session = ExtensionWidgetSession(
      sessionId: const ExtensionWidgetSessionId('smoke-session'),
      extensionId: 'modunote.smoke',
      panelId: 'modunote.smoke.panel',
    );
    final List<ExtensionDiagnostic> diagnostics = <ExtensionDiagnostic>[];
    final ExtensionBridge bridge = ExtensionBridge(
      extensionId: 'modunote.smoke',
      capabilities: package.moduNote.capabilities,
      snapshotReader: (Iterable<String> fields) {
        return <String, Object?>{'documentId': 'smoke-note'};
      },
      diagnosticSink: diagnostics.add,
    );
    return _SmokeWidgetHarness._(
      root: root,
      package: package,
      session: session,
      bridge: bridge,
      diagnostics: diagnostics,
    );
  }

  /// Disposes bridge resources and deletes the temporary package root.
  Future<void> dispose() async {
    await bridge.dispose();
    await session.dispose();
    if (root.existsSync()) {
      root.deleteSync(recursive: true);
    }
  }
}

/// Pumps the HTML extension widget host with a fixed smoke-test viewport.
Future<void> _pumpSmokeWidgetPanel(
  WidgetTester tester,
  _SmokeWidgetHarness harness,
) async {
  await tester.binding.setSurfaceSize(const Size(480, 360));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 480,
          height: 360,
          child: const HtmlExtensionWidgetHost().buildPanel(
            ExtensionWidgetBuildRequest(
              package: harness.package,
              panel: harness.package.moduNote.contributes.panels.single,
              session: harness.session,
              bridge: harness.bridge,
            ),
          ),
        ),
      ),
    ),
  );
}

/// Waits for a diagnostic summary to be emitted by the smoke widget.
Future<void> _waitForDiagnostic(
  WidgetTester tester,
  List<ExtensionDiagnostic> diagnostics,
  String expectedSummary,
) async {
  for (int attempt = 0; attempt < 80; attempt += 1) {
    await tester.pump(const Duration(milliseconds: 100));
    if (diagnostics.map(_diagnosticSummary).contains(expectedSummary)) {
      return;
    }
  }
}

/// Returns the stable reason and message pair used by smoke assertions.
String _diagnosticSummary(ExtensionDiagnostic diagnostic) {
  return '${diagnostic.reason}:${diagnostic.message}';
}

/// Returns a package manifest for the InAppWebView smoke extension.
Map<String, Object?> _packageJson() {
  return <String, Object?>{
    'name': 'modunote-smoke',
    'version': '0.1.0',
    'moduNote': <String, Object?>{
      'id': 'modunote.smoke',
      'displayName': 'Smoke',
      'engines': <String, Object?>{'moduNote': '^0.1.0'},
      'activationEvents': <String>['onWorkbenchReady'],
      'contributes': <String, Object?>{
        'panels': <Object?>[
          <String, Object?>{
            'id': 'modunote.smoke.panel',
            'title': 'Smoke Panel',
            'placement': 'rightPanel',
            'html': 'dist/index.html',
          },
        ],
      },
      'capabilities': <String>['state:read:workspace.snapshot'],
    },
  };
}
