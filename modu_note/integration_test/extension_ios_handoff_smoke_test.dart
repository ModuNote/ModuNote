import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:modu_note/extensions/bridge/extension_bridge.dart';
import 'package:modu_note/extensions/bridge/extension_bridge_models.dart';
import 'package:modu_note/extensions/bridge/extension_external_handoff.dart';
import 'package:modu_note/extensions/host/extension_diagnostic.dart';
import 'package:modu_note/extensions/host/extension_discovery.dart';
import 'package:modu_note/extensions/manifest/extension_manifest.dart';
import 'package:modu_note/extensions/widgets/extension_widget_host.dart';
import 'package:modu_note/extensions/widgets/extension_widget_session.dart';
import 'package:modu_note/extensions/widgets/html_extension_widget_host.dart';
import 'package:modu_note/workbench/capture/editor_region_screenshot.dart';

/// Runs the iOS bundled extension handoff smoke test against real app assets.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'discovers bundled Gemini panel and completes capture handoff smoke',
    (WidgetTester tester) async {
      if (!Platform.isIOS) {
        return;
      }

      final ExtensionPackageManifest package = await _discoverGeminiPackage();
      final ExtensionPanelContribution panel =
          package.moduNote.contributes.panels.single;
      final ExtensionWidgetSession session = ExtensionWidgetSession(
        sessionId: const ExtensionWidgetSessionId('ios-gemini-smoke-session'),
        extensionId: package.moduNote.id,
        panelId: panel.id,
      );
      final List<ExtensionBridgeHostMessage> sessionMessages =
          <ExtensionBridgeHostMessage>[];
      final StreamSubscription<ExtensionBridgeHostMessage> messageSubscription =
          session.messages.listen(sessionMessages.add);
      final List<ExtensionDiagnostic> diagnostics = <ExtensionDiagnostic>[];
      final List<Uri> launchedUrls = <Uri>[];
      final ExtensionBridge bridge = ExtensionBridge(
        extensionId: package.moduNote.id,
        capabilities: package.moduNote.capabilities,
        diagnosticSink: diagnostics.add,
        regionScreenshotRequester:
            (EditorRegionScreenshotRequest request) async {
              expect(request.source, EditorRegionScreenshotSource.editor);
              expect(request.format, EditorRegionScreenshotFormat.png);
              return _screenshot();
            },
        imageClipboardWriter: writeScreenshotImageToClipboard,
        externalUrlOpener: (Uri url) async {
          return openExternalUrl(
            url,
            launcher: (Uri launchedUrl) async {
              launchedUrls.add(launchedUrl);
              return true;
            },
          );
        },
      );
      addTearDown(() async {
        await bridge.dispose();
        await messageSubscription.cancel();
        await session.dispose();
      });

      await tester.binding.setSurfaceSize(const Size(540, 420));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 540,
              height: 420,
              child: const HtmlExtensionWidgetHost().buildPanel(
                ExtensionWidgetBuildRequest(
                  package: package,
                  panel: panel,
                  session: session,
                  bridge: bridge,
                ),
              ),
            ),
          ),
        ),
      );

      await _pumpUntil(
        tester,
        () => find
            .byKey(const Key('extension-widget-inappwebview'))
            .evaluate()
            .isNotEmpty,
      );
      await _pumpUntil(
        tester,
        () => sessionMessages.any(
          (ExtensionBridgeHostMessage message) =>
              message.type == 'bridge.webviewLoaded',
        ),
      );

      expect(
        find.byKey(const Key('extension-widget-failed-state')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('extension-widget-renderer-failed-state')),
        findsNothing,
      );

      final ExtensionBridgeResponse captureResponse = await bridge.handle(
        ExtensionBridgeRequest(
          requestId: 'capture-request',
          extensionId: package.moduNote.id,
          type: 'capture.requestRegionScreenshot',
          payload: const <String, Object?>{
            'source': 'editor',
            'format': 'image/png',
          },
        ),
      );
      final Map<String, Object?> capturePayload =
          captureResponse.payload['capture']! as Map<String, Object?>;
      final ExtensionBridgeResponse clipboardResponse = await bridge.handle(
        ExtensionBridgeRequest(
          requestId: 'clipboard-request',
          extensionId: package.moduNote.id,
          type: 'clipboard.writeImage',
          payload: <String, Object?>{'image': capturePayload},
        ),
      );
      final ExtensionBridgeResponse externalResponse = await bridge.handle(
        ExtensionBridgeRequest(
          requestId: 'external-request',
          extensionId: package.moduNote.id,
          type: 'external.openUrl',
          payload: const <String, Object?>{
            'url': 'https://gemini.google.com/app',
          },
        ),
      );

      expect(captureResponse.isSuccess, isTrue);
      expect(capturePayload['captureId'], 'ios-smoke-capture');
      expect(clipboardResponse.isSuccess, isTrue);
      expect(clipboardResponse.payload['accepted'], isTrue);
      expect(
        clipboardResponse.payload['transferKind'],
        'native-image-clipboard',
      );
      expect(externalResponse.isSuccess, isTrue);
      expect(externalResponse.payload['accepted'], isTrue);
      expect(launchedUrls, <Uri>[Uri.parse('https://gemini.google.com/app')]);
      expect(
        diagnostics.where(
          (ExtensionDiagnostic diagnostic) =>
              diagnostic.level == ExtensionDiagnosticLevel.error,
        ),
        isEmpty,
      );
    },
  );
}

/// Discovers the first-party Gemini assistant package from bundled assets.
Future<ExtensionPackageManifest> _discoverGeminiPackage() async {
  final ExtensionDiscoveryResult result =
      await const BundledExtensionPackageSource().discover();
  expect(result.diagnostics, isEmpty);
  final ExtensionPackageManifest package = result.extensions.singleWhere(
    (ExtensionPackageManifest extension) =>
        extension.moduNote.id == 'modunote.gemini-screenshot-assistant',
  );
  expect(package.sourceKind, ExtensionPackageSourceKind.bundled);
  expect(package.assetLocator, isNotNull);
  return package;
}

/// Pumps frames until a simulator-only asynchronous condition is satisfied.
Future<void> _pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  int attempts = 120,
}) async {
  for (int attempt = 0; attempt < attempts; attempt += 1) {
    await tester.pump(const Duration(milliseconds: 100));
    if (condition()) {
      return;
    }
  }
  fail('Timed out waiting for iOS extension smoke condition.');
}

/// Returns a valid one-pixel PNG capture for native clipboard handoff.
EditorRegionScreenshot _screenshot() {
  return EditorRegionScreenshot(
    captureId: 'ios-smoke-capture',
    mimeType: 'image/png',
    width: 1,
    height: 1,
    bytes: _pngBytes(),
    source: EditorRegionScreenshotSource.editor,
    documentId: 'ios-smoke-document',
    pageId: 'ios-smoke-page',
    createdAt: DateTime.utc(2026, 5, 28),
  );
}

/// Decodes a valid transparent one-pixel PNG.
Uint8List _pngBytes() {
  return base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/p9sAAAAASUVORK5CYII=',
  );
}
