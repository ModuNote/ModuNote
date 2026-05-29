import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/extensions/bridge/extension_bridge.dart';
import 'package:modu_note/extensions/bridge/extension_bridge_models.dart';
import 'package:modu_note/extensions/manifest/extension_manifest.dart';
import 'package:modu_note/extensions/widgets/extension_widget_host.dart';
import 'package:modu_note/extensions/widgets/extension_widget_session.dart';
import 'package:modu_note/extensions/widgets/html_extension_widget_host.dart';

/// Verifies the first-stage HTML extension widget wrapper.
void main() {
  testWidgets('renders extension panel content without host diagnostics', (
    WidgetTester tester,
  ) async {
    final ExtensionPackageManifest package =
        ExtensionPackageManifest.fromJsonString(jsonEncode(_packageJson()));
    final ExtensionWidgetSession session = ExtensionWidgetSession(
      sessionId: const ExtensionWidgetSessionId('session-1'),
      extensionId: 'modunote.demo',
      panelId: 'modunote.demo.panel',
    );
    addTearDown(session.dispose);
    final ExtensionBridge bridge = ExtensionBridge(
      extensionId: 'modunote.demo',
      capabilities: package.moduNote.capabilities,
    );
    addTearDown(bridge.dispose);
    final Future<ExtensionBridgeHostMessage> readyMessage = session.messages
        .firstWhere((ExtensionBridgeHostMessage message) {
          return message.type == 'bridge.ready';
        });
    final ExtensionWidgetBuildRequest request = ExtensionWidgetBuildRequest(
      package: package,
      panel: package.moduNote.contributes.panels.single,
      session: session,
      bridge: bridge,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: const ExtensionWidgetResolver(
            host: HtmlExtensionWidgetHost(renderer: _FakeHtmlRenderer()),
          ).resolve(request),
        ),
      ),
    );

    expect(
      find.byKey(const Key('extension-widget-loading-state')),
      findsOneWidget,
    );
    await tester.pump();

    expect(find.text('Demo Panel'), findsNothing);
    expect(find.text('Extension: Demo'), findsNothing);
    expect(find.textContaining('Session:'), findsNothing);
    expect(find.textContaining('Widget host status:'), findsNothing);
    expect(
      find.byKey(const Key('extension-widget-activate-button')),
      findsNothing,
    );
    expect(find.textContaining('Rendered HTML:'), findsOneWidget);
    expect(find.textContaining('Widget host status:'), findsNothing);
    final ExtensionBridgeHostMessage message = await readyMessage;
    expect(message.payload['extensionId'], 'modunote.demo');
    expect(message.payload['panelId'], 'modunote.demo.panel');
  });

  testWidgets('uses an embedded InAppWebView renderer by default', (
    WidgetTester tester,
  ) async {
    final ExtensionPackageManifest package =
        ExtensionPackageManifest.fromJsonString(jsonEncode(_packageJson()));
    final ExtensionWidgetSession session = ExtensionWidgetSession(
      sessionId: const ExtensionWidgetSessionId('session-1'),
      extensionId: 'modunote.demo',
      panelId: 'modunote.demo.panel',
    );
    addTearDown(session.dispose);
    final ExtensionBridge bridge = ExtensionBridge(
      extensionId: 'modunote.demo',
      capabilities: package.moduNote.capabilities,
    );
    addTearDown(bridge.dispose);
    final ExtensionWidgetBuildRequest request = ExtensionWidgetBuildRequest(
      package: package,
      panel: package.moduNote.contributes.panels.single,
      session: session,
      bridge: bridge,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: const ExtensionWidgetResolver(
            host: HtmlExtensionWidgetHost(),
          ).resolve(request),
        ),
      ),
    );
    await tester.pump();

    expect(
      find.byKey(const Key('extension-widget-activate-button')),
      findsNothing,
    );
    expect(
      find.byKey(const Key('extension-widget-open-window-button')),
      findsNothing,
    );
    expect(
      find.byKey(const Key('extension-widget-renderer-viewport')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('extension-widget-renderer-loading-state')),
      findsOneWidget,
    );
  });

  testWidgets('mounts the renderer immediately without activation', (
    WidgetTester tester,
  ) async {
    final ValueNotifier<int> mountCount = ValueNotifier<int>(0);
    final ValueNotifier<int> tapCount = ValueNotifier<int>(0);
    addTearDown(mountCount.dispose);
    addTearDown(tapCount.dispose);
    final ExtensionPackageManifest package =
        ExtensionPackageManifest.fromJsonString(jsonEncode(_packageJson()));
    final ExtensionWidgetSession session = ExtensionWidgetSession(
      sessionId: const ExtensionWidgetSessionId('session-1'),
      extensionId: 'modunote.demo',
      panelId: 'modunote.demo.panel',
    );
    addTearDown(session.dispose);
    final ExtensionBridge bridge = ExtensionBridge(
      extensionId: 'modunote.demo',
      capabilities: package.moduNote.capabilities,
    );
    addTearDown(bridge.dispose);
    final ExtensionWidgetBuildRequest request = ExtensionWidgetBuildRequest(
      package: package,
      panel: package.moduNote.contributes.panels.single,
      session: session,
      bridge: bridge,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 420,
            height: 360,
            child: ExtensionWidgetResolver(
              host: HtmlExtensionWidgetHost(
                renderer: _InteractiveFakeHtmlRenderer(
                  mountCount: mountCount,
                  tapCount: tapCount,
                ),
              ),
            ).resolve(request),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(mountCount.value, 1);
    expect(
      find.byKey(
        const Key('extension-widget-renderer-viewport'),
        skipOffstage: false,
      ),
      findsOneWidget,
    );
    await tester.pump(const Duration(milliseconds: 350));
    expect(tapCount.value, 0);

    expect(_rendererMounted(tester), isTrue);
    await tester.tap(find.byKey(const Key('interactive-renderer-button')));
    await tester.pump();

    expect(tapCount.value, 1);
    expect(mountCount.value, 1);
  });

  testWidgets('keeps outside controls clickable with an active widget', (
    WidgetTester tester,
  ) async {
    final ValueNotifier<int> mountCount = ValueNotifier<int>(0);
    final ValueNotifier<int> tapCount = ValueNotifier<int>(0);
    final ValueNotifier<int> outsideTapCount = ValueNotifier<int>(0);
    addTearDown(mountCount.dispose);
    addTearDown(tapCount.dispose);
    addTearDown(outsideTapCount.dispose);
    final ExtensionPackageManifest package =
        ExtensionPackageManifest.fromJsonString(jsonEncode(_packageJson()));
    final ExtensionWidgetSession session = ExtensionWidgetSession(
      sessionId: const ExtensionWidgetSessionId('session-1'),
      extensionId: 'modunote.demo',
      panelId: 'modunote.demo.panel',
    );
    addTearDown(session.dispose);
    final ExtensionBridge bridge = ExtensionBridge(
      extensionId: 'modunote.demo',
      capabilities: package.moduNote.capabilities,
    );
    addTearDown(bridge.dispose);
    final ExtensionWidgetBuildRequest request = ExtensionWidgetBuildRequest(
      package: package,
      panel: package.moduNote.contributes.panels.single,
      session: session,
      bridge: bridge,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Row(
            children: <Widget>[
              SizedBox(
                width: 420,
                height: 360,
                child: ExtensionWidgetResolver(
                  host: HtmlExtensionWidgetHost(
                    renderer: _InteractiveFakeHtmlRenderer(
                      mountCount: mountCount,
                      tapCount: tapCount,
                    ),
                  ),
                ).resolve(request),
              ),
              TextButton(
                key: const Key('outside-note-button'),
                onPressed: () {
                  outsideTapCount.value += 1;
                },
                child: const Text('Outside note button'),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    expect(_rendererMounted(tester), isTrue);

    await tester.tap(find.byKey(const Key('outside-note-button')));
    await tester.pump();

    expect(outsideTapCount.value, 1);
    expect(mountCount.value, 1);
    expect(_rendererMounted(tester), isTrue);
  });

  testWidgets('reports load failure when the validated HTML asset disappears', (
    WidgetTester tester,
  ) async {
    final Directory root = Directory.systemTemp.createTempSync(
      'modunote-extension-widget-',
    );
    addTearDown(() {
      root.deleteSync(recursive: true);
    });
    final Directory dist = Directory('${root.path}/dist')..createSync();
    final File html = File('${dist.path}/index.html')
      ..writeAsStringSync('<!doctype html><html></html>');
    final ExtensionPackageManifest package =
        ExtensionPackageManifest.fromJsonString(
          jsonEncode(_packageJson()),
          packageRootPath: root.path,
        );
    html.deleteSync();
    final ExtensionWidgetSession session = ExtensionWidgetSession(
      sessionId: const ExtensionWidgetSessionId('session-1'),
      extensionId: 'modunote.demo',
      panelId: 'modunote.demo.panel',
    );
    addTearDown(session.dispose);
    final ExtensionBridge bridge = ExtensionBridge(
      extensionId: 'modunote.demo',
      capabilities: package.moduNote.capabilities,
    );
    addTearDown(bridge.dispose);
    final Future<ExtensionBridgeHostMessage> failureMessage = session.messages
        .firstWhere((ExtensionBridgeHostMessage message) {
          return message.type == 'bridge.loadFailed';
        });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body:
              const ExtensionWidgetResolver(
                host: HtmlExtensionWidgetHost(renderer: _FakeHtmlRenderer()),
              ).resolve(
                ExtensionWidgetBuildRequest(
                  package: package,
                  panel: package.moduNote.contributes.panels.single,
                  session: session,
                  bridge: bridge,
                ),
              ),
        ),
      ),
    );
    await tester.pump();

    expect(
      find.byKey(const Key('extension-widget-failed-state')),
      findsOneWidget,
    );
    expect(find.text('Widget unavailable'), findsOneWidget);
    expect(find.textContaining('Widget host status:'), findsNothing);
    final ExtensionBridgeHostMessage message = await failureMessage;
    expect(message.payload['reason'], 'missing-html-asset');
    expect(message.payload['html'], 'dist/index.html');
  });

  testWidgets('renders bundled panel assets through the fake renderer', (
    WidgetTester tester,
  ) async {
    final ExtensionWidgetAssetLocator assetLocator =
        ExtensionWidgetAssetLocator.bundled(
          assetRootPath: 'assets/extensions/demo',
          assetPaths: const <String>['dist/index.html'],
        );
    final ExtensionPackageManifest package =
        ExtensionPackageManifest.fromJsonString(
          jsonEncode(_packageJson()),
          assetLocator: assetLocator,
        );
    final ExtensionWidgetSession session = ExtensionWidgetSession(
      sessionId: const ExtensionWidgetSessionId('session-1'),
      extensionId: 'modunote.demo',
      panelId: 'modunote.demo.panel',
    );
    addTearDown(session.dispose);
    final ExtensionBridge bridge = ExtensionBridge(
      extensionId: 'modunote.demo',
      capabilities: package.moduNote.capabilities,
    );
    addTearDown(bridge.dispose);
    final List<ExtensionHtmlRenderRequest> renderRequests =
        <ExtensionHtmlRenderRequest>[];

    await tester.pumpWidget(
      DefaultAssetBundle(
        bundle: _MemoryAssetBundle(const <String, String>{
          'assets/extensions/demo/dist/index.html':
              '<!doctype html><html><head></head><body>bundled</body></html>',
        }),
        child: MaterialApp(
          home: Scaffold(
            body:
                ExtensionWidgetResolver(
                  host: HtmlExtensionWidgetHost(
                    renderer: _RecordingHtmlRenderer(renderRequests),
                  ),
                ).resolve(
                  ExtensionWidgetBuildRequest(
                    package: package,
                    panel: package.moduNote.contributes.panels.single,
                    session: session,
                    bridge: bridge,
                  ),
                ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(renderRequests, hasLength(1));
    expect(
      renderRequests.single.assetLocator.kind,
      ExtensionWidgetAssetLocationKind.bundledAsset,
    );
    expect(renderRequests.single.html, contains('bundled'));
  });

  test('injects the ModuNote bridge bootstrap before extension scripts', () {
    final String html = injectModuNoteBridgeBootstrap(
      html:
          '<!doctype html><html><head><title>Demo</title>'
          '<script src="dist/main.js"></script></head><body></body></html>',
      extensionId: 'modunote.demo',
    );

    expect(
      html.indexOf('flutter_inappwebview.callHandler'),
      lessThan(html.indexOf('<script src="dist/main.js">')),
    );
    expect(
      html.indexOf('ModuNoteBridge.postMessage'),
      lessThan(html.indexOf('<script src="dist/main.js">')),
    );
    expect(
      html.indexOf('window.webkit.messageHandlers.ModuNoteBridge'),
      lessThan(html.indexOf('<script src="dist/main.js">')),
    );
    expect(
      html.indexOf('Content-Security-Policy'),
      lessThan(html.indexOf('ModuNoteBridge.postMessage')),
    );
    expect(html, contains('window.moduNote'));
    expect(html, contains('globalThis.moduNote'));
    expect(html, contains('"modunote.demo"'));
  });

  test('exposes queued InAppWebView bridge compatibility hooks', () {
    final String bootstrap = buildModuNoteBridgeBootstrap(
      extensionId: 'modunote.demo',
    );

    expect(bootstrap, contains('queuedMessages'));
    expect(bootstrap, contains('flutterInAppWebViewPlatformReady'));
    expect(bootstrap, contains('flushQueuedMessages'));
    expect(bootstrap, contains('globalThis.moduNote'));
    expect(bootstrap, contains('getSnapshot(request)'));
    expect(bootstrap, contains('hostCommands'));
    expect(bootstrap, contains('onInvoke(handler)'));
    expect(bootstrap, contains('hostCommand.ready'));
    expect(bootstrap, contains('hostCommand.unavailable'));
    expect(bootstrap, contains('__moduNoteResolve'));
    expect(bootstrap, contains('__moduNoteDeliver'));
  });

  test('exposes widget-owned command handler failure diagnostics', () {
    final String bootstrap = buildModuNoteBridgeBootstrap(
      extensionId: 'modunote.demo',
    );

    expect(bootstrap, contains('message.type === "command.invoke"'));
    expect(bootstrap, contains('handler-unregistered'));
    expect(bootstrap, contains('handler-threw'));
    expect(bootstrap, contains('handler-rejected'));
    expect(bootstrap, contains('diagnostic.log'));
  });

  test(
    'serves prepared widget assets through a scoped local runtime',
    () async {
      final Directory root = Directory.systemTemp.createTempSync(
        'modunote-extension-source-',
      );
      final Directory tempRoot = Directory.systemTemp.createTempSync(
        'modunote-extension-runtime-',
      );
      addTearDown(() {
        if (root.existsSync()) {
          root.deleteSync(recursive: true);
        }
        if (tempRoot.existsSync()) {
          tempRoot.deleteSync(recursive: true);
        }
      });
      final Directory dist = Directory('${root.path}/dist')..createSync();
      final File htmlFile = File('${dist.path}/index.html')
        ..writeAsStringSync('<!doctype html><html>original</html>');
      File('${dist.path}/main.js').writeAsStringSync('window.loaded = true;');
      final List<ExtensionWidgetAssetRuntimeDiagnostic> diagnostics =
          <ExtensionWidgetAssetRuntimeDiagnostic>[];
      final PreparedExtensionWidgetRuntime runtime =
          await ExtensionWidgetAssetRuntime.prepare(
            extensionId: 'modunote.demo',
            sessionId: 'session-1',
            html: '<!doctype html><html>prepared</html>',
            htmlFile: htmlFile,
            assetLocator: ExtensionWidgetAssetLocator.fileSystem(
              packageRootPath: root.path,
            ),
            assetBundle: rootBundle,
            panelHtmlPath: 'dist/index.html',
            diagnosticSink: diagnostics.add,
            temporaryRoot: tempRoot,
          );
      addTearDown(runtime.dispose);
      final _RuntimeHttpResponse htmlResponse = await _openRuntimeResponse(
        method: 'GET',
        uri: runtime.entryUrl,
      );
      final Uri scriptUri = runtime.entryUrl.replace(
        pathSegments: <String>[runtime.token, 'main.js'],
      );
      final _RuntimeHttpResponse scriptResponse = await _openRuntimeResponse(
        method: 'GET',
        uri: scriptUri,
      );
      final _RuntimeHttpResponse wrongTokenResponse =
          await _openRuntimeResponse(
            method: 'GET',
            uri: runtime.entryUrl.replace(
              pathSegments: <String>['wrong-token', runtime.indexFileName],
            ),
          );
      final _RuntimeHttpResponse directoryResponse = await _openRuntimeResponse(
        method: 'GET',
        uri: runtime.entryUrl.replace(pathSegments: <String>[runtime.token]),
      );
      final _RuntimeHttpResponse postResponse = await _openRuntimeResponse(
        method: 'POST',
        uri: runtime.entryUrl,
      );
      final _RuntimeHttpResponse traversalResponse = await _openRuntimeResponse(
        method: 'GET',
        uri: Uri.parse(
          'http://127.0.0.1:${runtime.entryUrl.port}/'
          '${runtime.token}/%2e%2e/secret.txt',
        ),
      );
      final _RuntimeHttpResponse hostMismatchResponse =
          await _openRuntimeResponse(
            method: 'GET',
            uri: runtime.entryUrl,
            hostHeader: '127.0.0.1',
          );

      expect(htmlResponse.statusCode, HttpStatus.ok);
      expect(htmlResponse.body, contains('prepared'));
      expect(scriptResponse.statusCode, HttpStatus.ok);
      expect(scriptResponse.body, contains('window.loaded'));
      expect(wrongTokenResponse.statusCode, HttpStatus.notFound);
      expect(directoryResponse.statusCode, HttpStatus.notFound);
      expect(postResponse.statusCode, HttpStatus.methodNotAllowed);
      expect(hostMismatchResponse.statusCode, HttpStatus.forbidden);
      expect(
        traversalResponse.statusCode,
        isIn(<int>[HttpStatus.forbidden, HttpStatus.notFound]),
      );
      expect(
        diagnostics.map((ExtensionWidgetAssetRuntimeDiagnostic diagnostic) {
          return diagnostic.reason;
        }),
        containsAll(<String>[
          'widget-asset-route-not-found',
          'widget-asset-directory-listing-denied',
          'widget-asset-method-not-allowed',
          'widget-asset-host-mismatch',
        ]),
      );
      expect(
        diagnostics.map((ExtensionWidgetAssetRuntimeDiagnostic diagnostic) {
          return diagnostic.message;
        }),
        everyElement(isNot(contains(root.path))),
      );
      expect(runtime.isAllowedNavigation(scriptUri), isTrue);
      expect(
        runtime.isAllowedNavigation(Uri.parse('https://example.com')),
        isFalse,
      );
    },
  );

  test('injects a default-deny widget content policy', () {
    final String html = injectModuNoteBridgeBootstrap(
      html: '<!doctype html><html><head></head><body></body></html>',
      extensionId: 'modunote.demo',
    );

    expect(html, contains("default-src 'none'"));
    expect(html, contains("connect-src 'none'"));
    expect(html, contains("frame-src 'none'"));
    expect(html, contains("img-src 'self' data:"));
  });

  test('parses JavaScript bridge messages fail-closed', () {
    final ExtensionJavaScriptBridgeParseResult malformed =
        parseExtensionJavaScriptBridgeMessage(
          message: '{bad json',
          expectedExtensionId: 'modunote.demo',
        );
    final ExtensionJavaScriptBridgeParseResult wrongExtension =
        parseExtensionJavaScriptBridgeMessage(
          message: jsonEncode(<String, Object?>{
            'requestId': 'request-1',
            'extensionId': 'modunote.other',
            'type': 'command.execute',
            'payload': <String, Object?>{},
          }),
          expectedExtensionId: 'modunote.demo',
        );
    final ExtensionJavaScriptBridgeParseResult invalidPayload =
        parseExtensionJavaScriptBridgeMessage(
          message: jsonEncode(<String, Object?>{
            'requestId': 'request-2',
            'extensionId': 'modunote.demo',
            'type': 'command.execute',
            'payload': 'not-an-object',
          }),
          expectedExtensionId: 'modunote.demo',
        );
    final ExtensionJavaScriptBridgeParseResult valid =
        parseExtensionJavaScriptBridgeMessage(
          message: jsonEncode(<String, Object?>{
            'requestId': 'request-3',
            'extensionId': 'modunote.demo',
            'type': 'command.execute',
            'payload': <String, Object?>{'commandId': 'demo.start'},
          }),
          expectedExtensionId: 'modunote.demo',
        );

    expect(malformed.errorCode, 'malformed-json');
    expect(wrongExtension.errorCode, 'wrong-extension');
    expect(invalidPayload.errorCode, 'invalid-message-payload');
    expect(valid.request?.type, 'command.execute');
  });
}

class _FakeHtmlRenderer implements ExtensionHtmlRenderer {
  const _FakeHtmlRenderer();

  @override
  Widget build(ExtensionHtmlRenderRequest request) {
    return Text('Rendered HTML: ${request.html.length}');
  }
}

class _RecordingHtmlRenderer implements ExtensionHtmlRenderer {
  const _RecordingHtmlRenderer(this.requests);

  final List<ExtensionHtmlRenderRequest> requests;

  @override
  Widget build(ExtensionHtmlRenderRequest request) {
    requests.add(request);
    return Text('Rendered HTML: ${request.html.length}');
  }
}

class _InteractiveFakeHtmlRenderer implements ExtensionHtmlRenderer {
  const _InteractiveFakeHtmlRenderer({
    required this.mountCount,
    required this.tapCount,
  });

  final ValueNotifier<int> mountCount;
  final ValueNotifier<int> tapCount;

  @override
  Widget build(ExtensionHtmlRenderRequest request) {
    return _InteractiveFakeHtmlView(mountCount: mountCount, tapCount: tapCount);
  }
}

class _MemoryAssetBundle extends CachingAssetBundle {
  _MemoryAssetBundle(this.assets);

  final Map<String, String> assets;

  @override
  Future<ByteData> load(String key) async {
    final String? contents = assets[key];
    if (contents == null) {
      throw FlutterError('Missing test asset $key');
    }
    final Uint8List bytes = Uint8List.fromList(utf8.encode(contents));
    return ByteData.sublistView(bytes);
  }
}

class _InteractiveFakeHtmlView extends StatefulWidget {
  const _InteractiveFakeHtmlView({
    required this.mountCount,
    required this.tapCount,
  });

  final ValueNotifier<int> mountCount;
  final ValueNotifier<int> tapCount;

  @override
  State<_InteractiveFakeHtmlView> createState() {
    return _InteractiveFakeHtmlViewState();
  }
}

class _InteractiveFakeHtmlViewState extends State<_InteractiveFakeHtmlView> {
  Timer? _timer;
  int _ticks = 0;

  @override
  void initState() {
    super.initState();
    widget.mountCount.value += 1;
    _timer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _ticks += 1;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topLeft,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Renderer ticks: $_ticks',
            key: const Key('interactive-renderer-ticks'),
          ),
          TextButton(
            key: const Key('interactive-renderer-button'),
            onPressed: () {
              widget.tapCount.value += 1;
            },
            child: const Text('Inner button'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

bool _rendererMounted(WidgetTester tester) {
  return tester.any(
    find.byKey(
      const Key('extension-widget-renderer-viewport'),
      skipOffstage: false,
    ),
  );
}

/// Minimal HTTP response returned by the raw local runtime test client.
class _RuntimeHttpResponse {
  /// Creates a parsed local runtime HTTP response.
  const _RuntimeHttpResponse({required this.statusCode, required this.body});

  /// Parsed HTTP status code.
  final int statusCode;

  /// Parsed response body.
  final String body;
}

/// Opens a local widget runtime request with an explicit Host header.
Future<_RuntimeHttpResponse> _openRuntimeResponse({
  required String method,
  required Uri uri,
  String? hostHeader,
}) async {
  final Socket socket = await Socket.connect(uri.host, uri.port);
  final String query = uri.hasQuery ? '?${uri.query}' : '';
  final String path = uri.path.isEmpty ? '/' : uri.path;
  socket.write(
    '$method $path$query HTTP/1.1\r\n'
    'Host: ${hostHeader ?? '${uri.host}:${uri.port}'}\r\n'
    'Connection: close\r\n'
    '\r\n',
  );
  await socket.flush();
  final List<int> bytes = await socket.fold<List<int>>(<int>[], (
    List<int> previous,
    List<int> chunk,
  ) {
    previous.addAll(chunk);
    return previous;
  });
  final String response = utf8.decode(bytes, allowMalformed: true);
  final int separator = response.indexOf('\r\n\r\n');
  final String header = separator == -1
      ? response
      : response.substring(0, separator);
  final String body = separator == -1 ? '' : response.substring(separator + 4);
  final List<String> statusParts = header.split(' ');
  return _RuntimeHttpResponse(
    statusCode: int.parse(statusParts[1]),
    body: body,
  );
}

Map<String, Object?> _packageJson() {
  return <String, Object?>{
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
      'capabilities': <String>['state:read:workspace.snapshot'],
    },
  };
}
