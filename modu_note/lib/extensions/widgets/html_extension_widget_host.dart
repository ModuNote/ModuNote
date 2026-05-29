import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:modu_note/extensions/bridge/extension_bridge_models.dart';
import 'package:modu_note/extensions/host/extension_diagnostic.dart';
import 'package:modu_note/extensions/manifest/extension_manifest.dart';
import 'package:modu_note/extensions/widgets/extension_widget_host.dart';

/// Concrete first-stage HTML extension widget host.
class HtmlExtensionWidgetHost implements ExtensionWidgetHost {
  /// Creates an HTML extension widget host.
  const HtmlExtensionWidgetHost({
    ExtensionHtmlRenderer renderer = const InAppWebViewExtensionHtmlRenderer(),
  }) : _renderer = renderer;

  final ExtensionHtmlRenderer _renderer;

  @override
  Widget buildPanel(ExtensionWidgetBuildRequest request) {
    return HtmlExtensionWidgetPanel(request: request, renderer: _renderer);
  }
}

/// Request passed to the concrete HTML renderer adapter.
class ExtensionHtmlRenderRequest {
  /// Creates a render request for one extension HTML document.
  const ExtensionHtmlRenderRequest({
    required this.widgetRequest,
    required this.html,
    required this.assetLocator,
    required this.assetBundle,
    required this.baseUri,
    this.htmlFile,
  });

  /// Host-owned widget build request.
  final ExtensionWidgetBuildRequest widgetRequest;

  /// HTML document with the ModuNote bridge bootstrap injected.
  final String html;

  /// Package asset locator used to serve sibling widget assets.
  final ExtensionWidgetAssetLocator assetLocator;

  /// Flutter asset bundle used when the package is bundled with the app.
  final AssetBundle assetBundle;

  /// Base URI used to resolve sibling HTML assets.
  final Uri? baseUri;

  /// Validated HTML asset file used to prepare local sibling assets.
  final File? htmlFile;
}

/// Renders extension HTML inside a concrete platform adapter.
abstract interface class ExtensionHtmlRenderer {
  /// Builds the renderer widget for a prepared HTML document.
  Widget build(ExtensionHtmlRenderRequest request);
}

/// flutter_inappwebview-backed renderer for extension HTML panels.
class InAppWebViewExtensionHtmlRenderer implements ExtensionHtmlRenderer {
  /// Creates a flutter_inappwebview-backed extension HTML renderer.
  const InAppWebViewExtensionHtmlRenderer();

  @override
  Widget build(ExtensionHtmlRenderRequest request) {
    return _InAppWebViewExtensionHtmlView(request: request);
  }
}

/// Receives redacted local widget asset runtime diagnostics.
typedef ExtensionWidgetAssetRuntimeDiagnosticSink =
    void Function(ExtensionWidgetAssetRuntimeDiagnostic diagnostic);

/// Redacted diagnostic emitted by the local extension widget asset runtime.
class ExtensionWidgetAssetRuntimeDiagnostic {
  /// Creates a local widget asset runtime diagnostic.
  const ExtensionWidgetAssetRuntimeDiagnostic({
    required this.reason,
    required this.message,
    required this.statusCode,
  });

  /// Stable reason used by tests and troubleshooting.
  final String reason;

  /// Redacted human-readable diagnostic message.
  final String message;

  /// HTTP status returned for the rejected local asset request.
  final int statusCode;
}

/// Load lifecycle state for the first-stage HTML widget wrapper.
enum HtmlExtensionWidgetStatus {
  /// The host has not finished validating and initializing the panel.
  loading,

  /// The HTML asset is loadable and the bridge context is ready.
  ready,

  /// The HTML asset cannot be loaded from the validated package root.
  failed,
}

/// Display helpers for [HtmlExtensionWidgetStatus].
extension HtmlExtensionWidgetStatusLabel on HtmlExtensionWidgetStatus {
  /// User-visible status label.
  String get label {
    switch (this) {
      case HtmlExtensionWidgetStatus.loading:
        return 'Loading';
      case HtmlExtensionWidgetStatus.ready:
        return 'Ready';
      case HtmlExtensionWidgetStatus.failed:
        return 'Load failed';
    }
  }
}

/// Default-deny content policy injected before extension-owned scripts.
const String extensionWidgetContentSecurityPolicy =
    "default-src 'none'; "
    "script-src 'self' 'unsafe-inline'; "
    "style-src 'self' 'unsafe-inline'; "
    "img-src 'self' data:; "
    "connect-src 'none'; "
    "frame-src 'none'; "
    "object-src 'none'; "
    "base-uri 'none'; "
    "form-action 'none'";

/// Flutter wrapper for a validated extension HTML panel asset.
class HtmlExtensionWidgetPanel extends StatefulWidget {
  /// Creates an HTML extension widget panel.
  const HtmlExtensionWidgetPanel({
    super.key,
    required this.request,
    required this.renderer,
  });

  /// Extension widget build request.
  final ExtensionWidgetBuildRequest request;

  /// Concrete HTML renderer adapter.
  final ExtensionHtmlRenderer renderer;

  @override
  State<HtmlExtensionWidgetPanel> createState() {
    return _HtmlExtensionWidgetPanelState();
  }
}

class _HtmlExtensionWidgetPanelState extends State<HtmlExtensionWidgetPanel> {
  HtmlExtensionWidgetStatus _status = HtmlExtensionWidgetStatus.loading;
  String? _htmlDocument;
  Uri? _baseUri;
  File? _htmlFile;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initializeWidgetContext();
    });
  }

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface),
      child: _buildContent(),
    );
  }

  Widget _buildContent() {
    switch (_status) {
      case HtmlExtensionWidgetStatus.loading:
        return const _ExtensionWidgetLoadingState();
      case HtmlExtensionWidgetStatus.failed:
        return const _ExtensionWidgetFailedState();
      case HtmlExtensionWidgetStatus.ready:
        return _buildRenderer();
    }
  }

  Widget _buildRenderer() {
    final String? htmlDocument = _htmlDocument;
    if (_status != HtmlExtensionWidgetStatus.ready || htmlDocument == null) {
      return const SizedBox.shrink();
    }
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        Positioned.fill(
          child: KeyedSubtree(
            key: const Key('extension-widget-renderer-viewport'),
            child: widget.renderer.build(
              ExtensionHtmlRenderRequest(
                widgetRequest: widget.request,
                html: htmlDocument,
                assetLocator: _assetLocatorForRequest(widget.request),
                assetBundle: DefaultAssetBundle.of(context),
                baseUri: _baseUri,
                htmlFile: _htmlFile,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _initializeWidgetContext() async {
    if (!mounted) {
      return;
    }
    final ExtensionWidgetAssetLocator assetLocator = _assetLocatorForRequest(
      widget.request,
    );
    final File? htmlFile = _htmlAssetFile(assetLocator);
    if (htmlFile != null && !htmlFile.existsSync()) {
      _deliverPanelLoadFailure(reason: 'missing-html-asset');
      setState(() {
        _status = HtmlExtensionWidgetStatus.failed;
      });
      return;
    }
    if (widget.request.package.assetLocator != null &&
        !assetLocator.containsPackageAsset(widget.request.panel.html)) {
      _deliverPanelLoadFailure(reason: 'missing-html-asset');
      setState(() {
        _status = HtmlExtensionWidgetStatus.failed;
      });
      return;
    }
    final String html;
    try {
      html = widget.request.package.assetLocator == null
          ? '<!doctype html><html><body></body></html>'
          : await _readHtmlDocument(
              assetLocator: assetLocator,
              htmlFile: htmlFile,
            );
    } on Object {
      widget.request.session.deliver(
        ExtensionBridgeHostMessage(
          type: 'bridge.loadFailed',
          payload: <String, Object?>{
            'extensionId': widget.request.package.moduNote.id,
            'panelId': widget.request.panel.id,
            'html': widget.request.panel.html,
            'reason': 'missing-html-asset',
          },
        ),
      );
      setState(() {
        _status = HtmlExtensionWidgetStatus.failed;
      });
      return;
    }
    if (!mounted) {
      return;
    }
    widget.request.session.deliver(
      ExtensionBridgeHostMessage(
        type: 'bridge.ready',
        payload: <String, Object?>{
          'extensionId': widget.request.package.moduNote.id,
          'panelId': widget.request.panel.id,
          'sessionId': widget.request.session.sessionId.value,
        },
      ),
    );
    setState(() {
      _htmlDocument = injectModuNoteBridgeBootstrap(
        html: html,
        extensionId: widget.request.package.moduNote.id,
      );
      _baseUri = htmlFile?.parent.uri;
      _htmlFile = htmlFile;
      _status = HtmlExtensionWidgetStatus.ready;
    });
  }

  Future<String> _readHtmlDocument({
    required ExtensionWidgetAssetLocator assetLocator,
    required File? htmlFile,
  }) async {
    switch (assetLocator.kind) {
      case ExtensionWidgetAssetLocationKind.fileSystem:
        if (htmlFile == null) {
          return '<!doctype html><html><body></body></html>';
        }
        return htmlFile.readAsString();
      case ExtensionWidgetAssetLocationKind.bundledAsset:
        return DefaultAssetBundle.of(
          context,
        ).loadString(assetLocator.bundledAssetKey(widget.request.panel.html));
    }
  }

  File? _htmlAssetFile(ExtensionWidgetAssetLocator assetLocator) {
    final String? packageRootPath = assetLocator.packageRootPath;
    if (packageRootPath == null) {
      return null;
    }
    return File(_joinPackagePath(packageRootPath, widget.request.panel.html));
  }

  void _deliverPanelLoadFailure({required String reason}) {
    widget.request.session.deliver(
      ExtensionBridgeHostMessage(
        type: 'bridge.loadFailed',
        payload: <String, Object?>{
          'extensionId': widget.request.package.moduNote.id,
          'panelId': widget.request.panel.id,
          'html': widget.request.panel.html,
          'reason': reason,
        },
      ),
    );
  }
}

/// Loading state for an extension HTML widget panel.
class _ExtensionWidgetLoadingState extends StatelessWidget {
  const _ExtensionWidgetLoadingState();

  @override
  Widget build(BuildContext context) {
    return const Center(
      key: Key('extension-widget-loading-state'),
      child: SizedBox.square(
        dimension: 28,
        child: CircularProgressIndicator(strokeWidth: 2.5),
      ),
    );
  }
}

/// Failure state for an extension HTML widget panel.
class _ExtensionWidgetFailedState extends StatelessWidget {
  const _ExtensionWidgetFailedState();

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Center(
      key: const Key('extension-widget-failed-state'),
      child: Text(
        'Widget unavailable',
        textAlign: TextAlign.center,
        style: textTheme.bodyMedium,
      ),
    );
  }
}

class _InAppWebViewExtensionHtmlView extends StatefulWidget {
  const _InAppWebViewExtensionHtmlView({required this.request});

  final ExtensionHtmlRenderRequest request;

  @override
  State<_InAppWebViewExtensionHtmlView> createState() {
    return _InAppWebViewExtensionHtmlViewState();
  }
}

ExtensionWidgetAssetLocator _assetLocatorForRequest(
  ExtensionWidgetBuildRequest request,
) {
  return request.package.assetLocator ??
      ExtensionWidgetAssetLocator.bundled(
        assetRootPath: '',
        assetPaths: const <String>[],
      );
}

class _InAppWebViewExtensionHtmlViewState
    extends State<_InAppWebViewExtensionHtmlView> {
  InAppWebViewController? _controller;
  PreparedExtensionWidgetRuntime? _runtime;
  StreamSubscription<ExtensionBridgeHostMessage>? _hostMessageSubscription;
  String? _initializationFailureMessage;

  @override
  void initState() {
    super.initState();
    _hostMessageSubscription = widget.request.widgetRequest.session.messages
        .listen(_deliverHostMessage);
    if (Platform.isLinux) {
      _initializationFailureMessage =
          'Extension widgets require an embedded WebView on this platform.';
      _deliverRendererFailure(reason: 'unsupported-platform-linux');
      return;
    }
    unawaited(_prepareRuntime());
  }

  @override
  Widget build(BuildContext context) {
    final PreparedExtensionWidgetRuntime? runtime = _runtime;
    if (_initializationFailureMessage != null) {
      return Center(
        key: const Key('extension-widget-renderer-failed-state'),
        child: Text(
          _initializationFailureMessage!,
          textAlign: TextAlign.center,
        ),
      );
    }
    if (runtime == null) {
      return const Center(
        key: Key('extension-widget-renderer-loading-state'),
        child: SizedBox.square(
          dimension: 28,
          child: CircularProgressIndicator(strokeWidth: 2.5),
        ),
      );
    }
    return InAppWebView(
      key: const Key('extension-widget-inappwebview'),
      gestureRecognizers: _extensionWidgetGestureRecognizers,
      preventGestureDelay: true,
      initialUrlRequest: URLRequest(url: WebUri.uri(runtime.entryUrl)),
      initialSettings: InAppWebViewSettings(
        javaScriptEnabled: true,
        supportMultipleWindows: false,
        transparentBackground: true,
        useShouldOverrideUrlLoading: true,
      ),
      onWebViewCreated: _handleWebViewCreated,
      onLoadStop: _handleLoadStop,
      onReceivedError: _handleReceivedError,
      shouldOverrideUrlLoading: _handleNavigationRequest,
    );
  }

  @override
  void dispose() {
    unawaited(_hostMessageSubscription?.cancel());
    unawaited(_runtime?.dispose());
    super.dispose();
  }

  Future<void> _prepareRuntime() async {
    try {
      final PreparedExtensionWidgetRuntime runtime =
          await ExtensionWidgetAssetRuntime.prepare(
            extensionId: widget.request.widgetRequest.package.moduNote.id,
            sessionId: widget.request.widgetRequest.session.sessionId.value,
            html: widget.request.html,
            htmlFile: widget.request.htmlFile,
            assetLocator: widget.request.assetLocator,
            assetBundle: widget.request.assetBundle,
            panelHtmlPath: widget.request.widgetRequest.panel.html,
            diagnosticSink: _recordAssetRuntimeDiagnostic,
          );
      if (!mounted) {
        await runtime.dispose();
        return;
      }
      setState(() {
        _runtime = runtime;
      });
    } on Object catch (error) {
      if (mounted) {
        setState(() {
          _initializationFailureMessage = 'Renderer initialization failed.';
        });
      }
      _deliverRendererFailure(reason: error.runtimeType.toString());
    }
  }

  void _handleWebViewCreated(InAppWebViewController controller) {
    _controller = controller;
    controller.addJavaScriptHandler(
      handlerName: 'ModuNoteBridge',
      callback: _handleJavaScriptHandlerCall,
    );
  }

  Future<void> _handleLoadStop(
    InAppWebViewController controller,
    WebUri? url,
  ) async {
    widget.request.widgetRequest.session.deliver(
      ExtensionBridgeHostMessage(
        type: 'bridge.webviewLoaded',
        payload: <String, Object?>{
          'extensionId': widget.request.widgetRequest.package.moduNote.id,
          'panelId': widget.request.widgetRequest.panel.id,
          'url': url?.toString(),
        },
      ),
    );
  }

  void _handleReceivedError(
    InAppWebViewController controller,
    WebResourceRequest request,
    WebResourceError error,
  ) {
    _deliverRendererFailure(reason: error.type.toString());
  }

  Future<NavigationActionPolicy> _handleNavigationRequest(
    InAppWebViewController controller,
    NavigationAction navigationAction,
  ) async {
    final PreparedExtensionWidgetRuntime? runtime = _runtime;
    final Uri? uri = navigationAction.request.url;
    if (runtime != null && runtime.isAllowedNavigation(uri)) {
      return NavigationActionPolicy.ALLOW;
    }
    return NavigationActionPolicy.CANCEL;
  }

  Future<void> _handleJavaScriptHandlerCall(List<dynamic> arguments) async {
    final Object? message = arguments.isEmpty ? null : arguments.first;
    final String encodedMessage = message is String
        ? message
        : jsonEncode(message);
    await _handleJavaScriptMessage(encodedMessage);
  }

  Future<void> _handleJavaScriptMessage(String message) async {
    final ExtensionJavaScriptBridgeParseResult parsed =
        parseExtensionJavaScriptBridgeMessage(
          message: message,
          expectedExtensionId: widget.request.widgetRequest.package.moduNote.id,
        );
    if (!parsed.isSuccess) {
      widget.request.widgetRequest.bridge.recordDiagnostic(
        reason: parsed.errorCode ?? 'invalid-bridge-message',
        message: 'Extension bridge rejected malformed JavaScript message.',
      );
      final String? requestId = parsed.requestId;
      if (requestId != null) {
        await _resolveJavaScriptRequest(
          requestId,
          ExtensionBridgeResponse.failure(
            requestId: requestId,
            error: ExtensionBridgeError(
              code: parsed.errorCode ?? 'invalid-bridge-message',
              message:
                  parsed.errorMessage ?? 'Invalid extension bridge message.',
            ),
          ),
        );
      }
      return;
    }
    final ExtensionBridgeResponse response = await widget
        .request
        .widgetRequest
        .bridge
        .handle(parsed.request!);
    await _resolveJavaScriptRequest(parsed.request!.requestId, response);
  }

  Future<void> _resolveJavaScriptRequest(
    String requestId,
    ExtensionBridgeResponse response,
  ) async {
    if (!mounted) {
      return;
    }
    await _controller?.evaluateJavascript(
      source:
          'window.__moduNoteResolve(${jsonEncode(requestId)}, '
          '${jsonEncode(_responseToJson(response))});',
    );
  }

  Future<void> _deliverHostMessage(ExtensionBridgeHostMessage message) async {
    if (!mounted || message.type == 'bridge.ready') {
      return;
    }
    await _controller?.evaluateJavascript(
      source:
          'window.__moduNoteDeliver(${jsonEncode(_hostMessageToJson(message))});',
    );
  }

  void _deliverRendererFailure({required String reason}) {
    widget.request.widgetRequest.session.deliver(
      ExtensionBridgeHostMessage(
        type: 'bridge.webviewLoadFailed',
        payload: <String, Object?>{
          'extensionId': widget.request.widgetRequest.package.moduNote.id,
          'panelId': widget.request.widgetRequest.panel.id,
          'reason': reason,
        },
      ),
    );
  }

  void _recordAssetRuntimeDiagnostic(
    ExtensionWidgetAssetRuntimeDiagnostic diagnostic,
  ) {
    widget.request.widgetRequest.bridge.recordDiagnostic(
      reason: diagnostic.reason,
      message: diagnostic.message,
      level: ExtensionDiagnosticLevel.warning,
    );
  }
}

/// Gesture recognizers that let the embedded WebView own in-panel input.
final Set<Factory<OneSequenceGestureRecognizer>>
_extensionWidgetGestureRecognizers = <Factory<OneSequenceGestureRecognizer>>{
  Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new),
};

/// Local HTTP runtime that serves prepared widget assets to an embedded WebView.
class ExtensionWidgetAssetRuntime {
  ExtensionWidgetAssetRuntime._();

  /// Prepares copied widget assets and starts a scoped loopback server.
  static Future<PreparedExtensionWidgetRuntime> prepare({
    required String extensionId,
    required String sessionId,
    required String html,
    required File? htmlFile,
    required ExtensionWidgetAssetLocator assetLocator,
    required AssetBundle assetBundle,
    required String panelHtmlPath,
    ExtensionWidgetAssetRuntimeDiagnosticSink? diagnosticSink,
    Directory? temporaryRoot,
  }) async {
    final Directory sessionRoot = await (temporaryRoot ?? Directory.systemTemp)
        .createTemp('modunote-widget-${_safeFilePart(extensionId)}-');
    try {
      final String indexFileName = _indexFileName(
        htmlPath: htmlFile?.path,
        panelHtmlPath: panelHtmlPath,
      );
      switch (assetLocator.kind) {
        case ExtensionWidgetAssetLocationKind.fileSystem:
          if (htmlFile != null) {
            await _copyDirectory(htmlFile.parent, sessionRoot);
          }
          break;
        case ExtensionWidgetAssetLocationKind.bundledAsset:
          await _copyBundledWidgetAssets(
            assetLocator: assetLocator,
            assetBundle: assetBundle,
            destination: sessionRoot,
          );
          break;
      }
      await File(
        _joinPackagePath(sessionRoot.path, indexFileName),
      ).writeAsString(html);
      final String token = _newAssetToken();
      final HttpServer server = await HttpServer.bind(
        InternetAddress.loopbackIPv4,
        0,
      );
      final PreparedExtensionWidgetRuntime runtime =
          PreparedExtensionWidgetRuntime._(
            server: server,
            rootDirectory: sessionRoot,
            token: token,
            indexFileName: indexFileName,
            extensionId: extensionId,
            sessionId: sessionId,
            diagnosticSink: diagnosticSink,
          );
      server.listen(runtime._handleRequest);
      return runtime;
    } on Object {
      if (await sessionRoot.exists()) {
        await sessionRoot.delete(recursive: true);
      }
      rethrow;
    }
  }

  /// Copies a package-local widget asset directory into the session root.
  static Future<void> _copyDirectory(
    Directory source,
    Directory destination,
  ) async {
    await for (final FileSystemEntity entity in source.list(
      recursive: true,
      followLinks: false,
    )) {
      final String relativePath = entity.path.substring(source.path.length + 1);
      final String destinationPath = _joinPackagePath(
        destination.path,
        relativePath,
      );
      if (entity is Directory) {
        await Directory(destinationPath).create(recursive: true);
      } else if (entity is File) {
        await Directory(_parentPath(destinationPath)).create(recursive: true);
        await entity.copy(destinationPath);
      }
    }
  }

  /// Copies bundled widget assets into a temporary WebView asset root.
  static Future<void> _copyBundledWidgetAssets({
    required ExtensionWidgetAssetLocator assetLocator,
    required AssetBundle assetBundle,
    required Directory destination,
  }) async {
    final String htmlDirectory = _firstHtmlDirectory(assetLocator.assetPaths);
    for (final String assetPath in assetLocator.assetPaths) {
      final String relativePath = _relativePathWithinHtmlDirectory(
        assetPath,
        htmlDirectory,
      );
      final ByteData data = await assetBundle.load(
        assetLocator.bundledAssetKey(assetPath),
      );
      final String destinationPath = _joinPackagePath(
        destination.path,
        relativePath,
      );
      await Directory(_parentPath(destinationPath)).create(recursive: true);
      await File(destinationPath).writeAsBytes(data.buffer.asUint8List());
    }
  }
}

/// Prepared local runtime for one extension widget WebView session.
class PreparedExtensionWidgetRuntime {
  PreparedExtensionWidgetRuntime._({
    required HttpServer server,
    required this.rootDirectory,
    required this.token,
    required this.indexFileName,
    required this.extensionId,
    required this.sessionId,
    ExtensionWidgetAssetRuntimeDiagnosticSink? diagnosticSink,
  }) : _server = server,
       _diagnosticSink = diagnosticSink,
       entryUrl = Uri(
         scheme: 'http',
         host: '127.0.0.1',
         port: server.port,
         pathSegments: <String>[token, indexFileName],
       );

  final HttpServer _server;
  final ExtensionWidgetAssetRuntimeDiagnosticSink? _diagnosticSink;

  /// Copied asset directory for this WebView session.
  final Directory rootDirectory;

  /// Unguessable URL token required for every asset request.
  final String token;

  /// HTML entry file served for this session.
  final String indexFileName;

  /// Extension id that owns this runtime.
  final String extensionId;

  /// Widget session id that owns this runtime.
  final String sessionId;

  /// Entry URL loaded by the embedded WebView.
  final Uri entryUrl;

  /// Returns whether a navigation target remains inside this runtime origin.
  bool isAllowedNavigation(Uri? uri) {
    return isAllowedExtensionWidgetNavigation(uri, allowedOrigin: entryUrl);
  }

  /// Closes the loopback server and removes copied temporary assets.
  Future<void> dispose() async {
    await _server.close(force: true);
    if (await rootDirectory.exists()) {
      await rootDirectory.delete(recursive: true);
    }
  }

  /// Handles one local asset HTTP request.
  Future<void> _handleRequest(HttpRequest request) async {
    final HttpResponse response = request.response;
    if (!_isAllowedHost(request.headers.value(HttpHeaders.hostHeader))) {
      await _rejectRequest(
        response,
        statusCode: HttpStatus.forbidden,
        reason: 'widget-asset-host-mismatch',
        message:
            'Rejected extension widget asset request because the host header did not match the widget origin.',
      );
      return;
    }
    if (request.method != 'GET' && request.method != 'HEAD') {
      await _rejectRequest(
        response,
        statusCode: HttpStatus.methodNotAllowed,
        reason: 'widget-asset-method-not-allowed',
        message:
            'Rejected extension widget asset request because the HTTP method is not allowed.',
      );
      return;
    }
    final List<String> segments = request.uri.pathSegments;
    if (segments.isEmpty || segments.first != token) {
      await _rejectRequest(
        response,
        statusCode: HttpStatus.notFound,
        reason: 'widget-asset-route-not-found',
        message:
            'Rejected extension widget asset request because the session route was not found.',
      );
      return;
    }
    final List<String> assetSegments = segments.skip(1).toList();
    if (assetSegments.isEmpty) {
      await _rejectRequest(
        response,
        statusCode: HttpStatus.notFound,
        reason: 'widget-asset-directory-listing-denied',
        message:
            'Rejected extension widget asset request because directory listing is not allowed.',
      );
      return;
    }
    if (assetSegments.any(_isUnsafePathSegment)) {
      await _rejectRequest(
        response,
        statusCode: HttpStatus.forbidden,
        reason: 'widget-asset-path-traversal',
        message:
            'Rejected extension widget asset request because the path is outside the widget asset root.',
      );
      return;
    }
    final String relativePath = assetSegments.join(Platform.pathSeparator);
    final File target = File(
      _joinPackagePath(rootDirectory.path, relativePath),
    );
    if (!_isWithinRoot(target) || !await target.exists()) {
      await _rejectRequest(
        response,
        statusCode: HttpStatus.notFound,
        reason: 'widget-asset-not-found',
        message:
            'Rejected extension widget asset request because the asset was not found.',
      );
      return;
    }
    final FileStat stat = await target.stat();
    if (stat.type != FileSystemEntityType.file) {
      await _rejectRequest(
        response,
        statusCode: HttpStatus.forbidden,
        reason: 'widget-asset-directory-listing-denied',
        message:
            'Rejected extension widget asset request because directory listing is not allowed.',
      );
      return;
    }
    response.statusCode = HttpStatus.ok;
    response.headers.contentType = _contentTypeForPath(target.path);
    response.headers.set('Cache-Control', 'no-store');
    response.headers.set('X-Content-Type-Options', 'nosniff');
    response.contentLength = stat.size;
    if (request.method == 'GET') {
      await response.addStream(target.openRead());
    }
    await response.close();
  }

  /// Returns whether a request Host header matches the bound loopback origin.
  bool _isAllowedHost(String? hostHeader) {
    return hostHeader == '127.0.0.1:${_server.port}';
  }

  /// Returns whether a resolved file remains inside the prepared asset root.
  bool _isWithinRoot(File file) {
    final String rootPath = rootDirectory.absolute.path;
    final String filePath = file.absolute.path;
    return filePath == rootPath ||
        filePath.startsWith('$rootPath${Platform.pathSeparator}');
  }

  /// Emits a redacted runtime diagnostic and sends the HTTP rejection response.
  Future<void> _rejectRequest(
    HttpResponse response, {
    required int statusCode,
    required String reason,
    required String message,
  }) async {
    _diagnosticSink?.call(
      ExtensionWidgetAssetRuntimeDiagnostic(
        reason: reason,
        message: message,
        statusCode: statusCode,
      ),
    );
    await _sendPlainText(response, statusCode, message);
  }
}

/// Returns whether a WebView navigation target stays within local widget scope.
bool isAllowedExtensionWidgetNavigation(Uri? uri, {Uri? allowedOrigin}) {
  if (uri == null || uri.scheme == 'about') {
    return true;
  }
  if (allowedOrigin != null) {
    return uri.scheme == allowedOrigin.scheme &&
        uri.host == allowedOrigin.host &&
        uri.port == allowedOrigin.port &&
        uri.pathSegments.isNotEmpty &&
        uri.pathSegments.first == allowedOrigin.pathSegments.first;
  }
  return uri.scheme == 'file';
}

/// Injects the ModuNote JavaScript bridge bootstrap into an HTML document.
String injectModuNoteBridgeBootstrap({
  required String html,
  required String extensionId,
}) {
  final String bootstrap =
      '<meta http-equiv="Content-Security-Policy" '
      'content="$extensionWidgetContentSecurityPolicy">'
      '<script>${buildModuNoteBridgeBootstrap(extensionId: extensionId)}</script>';
  final RegExpMatch? headStart = RegExp(
    r'<head\b[^>]*>',
    caseSensitive: false,
  ).firstMatch(html);
  if (headStart != null) {
    return '${html.substring(0, headStart.end)}'
        '$bootstrap${html.substring(headStart.end)}';
  }
  return '$bootstrap$html';
}

/// Builds the JavaScript bootstrap that exposes `window.moduNote`.
String buildModuNoteBridgeBootstrap({required String extensionId}) {
  final String encodedExtensionId = jsonEncode(extensionId);
  return '''
(function () {
  const extensionId = $encodedExtensionId;
  let nextRequestId = 0;
  const pending = new Map();
  const subscriptions = new Map();
  const queuedMessages = [];
  let hostCommandHandler = null;

  function sendThroughInAppWebView(encoded) {
    window.flutter_inappwebview.callHandler("ModuNoteBridge", encoded)
      .catch(() => {
        try {
          const message = JSON.parse(encoded);
          window.__moduNoteResolve(message.requestId, {
            requestId: message.requestId,
            payload: {},
            error: {
              code: "bridge-call-failed",
              message: "Extension bridge call failed."
            }
          });
        } catch (_) {}
      });
  }

  function hasInAppWebViewBridge() {
    return !!(window.flutter_inappwebview
      && window.flutter_inappwebview.callHandler);
  }

  function flushQueuedMessages() {
    if (!hasInAppWebViewBridge()) {
      return;
    }
    while (queuedMessages.length > 0) {
      sendThroughInAppWebView(queuedMessages.shift());
    }
  }

  window.addEventListener("flutterInAppWebViewPlatformReady", flushQueuedMessages);

  function postToHost(message) {
    const encoded = JSON.stringify(message);
    if (hasInAppWebViewBridge()) {
      sendThroughInAppWebView(encoded);
      return;
    }
    if (typeof ModuNoteBridge !== "undefined" && ModuNoteBridge.postMessage) {
      ModuNoteBridge.postMessage(encoded);
      return;
    }
    const webkitHandler = window.webkit
      && window.webkit.messageHandlers
      && window.webkit.messageHandlers.ModuNoteBridge;
    if (webkitHandler && webkitHandler.postMessage) {
      webkitHandler.postMessage(encoded);
      return;
    }
    queuedMessages.push(encoded);
  }

  function post(type, payload) {
    const requestId = extensionId + "." + (++nextRequestId);
    const message = { requestId, extensionId, type, payload: payload || {} };
    return new Promise((resolve, reject) => {
      pending.set(requestId, { resolve, reject });
      postToHost(message);
    });
  }

  function reportHostCommandFailure(reason, commandId) {
    void post("diagnostic.log", {
      message: "Widget-owned command " + commandId + " failed: " + reason
    });
  }

  window.__moduNoteResolve = function (requestId, response) {
    const request = pending.get(requestId);
    if (!request) {
      return;
    }
    pending.delete(requestId);
    if (response && response.error) {
      request.reject(response.error);
      return;
    }
    request.resolve(response ? response.payload : {});
  };

  window.__moduNoteDeliver = function (message) {
    if (message && message.type === "command.invoke") {
      const payload = message.payload || {};
      const commandId = payload.commandId || "unknown.command";
      const invocation = {
        commandId: commandId,
        arguments: payload.arguments || {}
      };
      if (!hostCommandHandler) {
        reportHostCommandFailure("handler-unregistered", commandId);
        return;
      }
      try {
        Promise.resolve(hostCommandHandler(invocation)).catch(() => {
          reportHostCommandFailure("handler-rejected", commandId);
        });
      } catch (_) {
        reportHostCommandFailure("handler-threw", commandId);
      }
      return;
    }
    if (!message || message.type !== "event.deliver") {
      window.dispatchEvent(new CustomEvent("modunote:host-message", { detail: message }));
      return;
    }
    const subscriptionId = message.payload && message.payload.subscriptionId;
    const handler = subscriptions.get(subscriptionId);
    if (handler) {
      handler(message.payload.event);
    }
  };

  const api = {
    commands: {
      execute(commandId, args) {
        return post("command.execute", { commandId, arguments: args || {} });
      }
    },
    events: {
      subscribe(eventName, handler) {
        const subscriptionId = extensionId + ".subscription." + (++nextRequestId);
        subscriptions.set(subscriptionId, handler);
        post("event.subscribe", { eventName, subscriptionId }).catch(() => {
          subscriptions.delete(subscriptionId);
        });
        return {
          dispose() {
            subscriptions.delete(subscriptionId);
            void post("event.unsubscribe", { subscriptionId });
          }
        };
      }
    },
    hostCommands: {
      onInvoke(handler) {
        hostCommandHandler = handler;
        void post("hostCommand.ready", {});
        return {
          dispose() {
            if (hostCommandHandler === handler) {
              hostCommandHandler = null;
              void post("hostCommand.unavailable", {});
            }
          }
        };
      }
    },
    state: {
      getSnapshot(request) {
        return post("state.getSnapshot", { fields: request.fields }).then((payload) => payload.snapshot);
      }
    },
    capture: {
      requestRegionScreenshot(request) {
        return post("capture.requestRegionScreenshot", {
          source: request.source,
          format: request.format
        }).then((payload) => payload.capture);
      }
    },
    clipboard: {
      writeImage(image) {
        return post("clipboard.writeImage", { image });
      }
    },
    external: {
      openUrl(url) {
        return post("external.openUrl", { url });
      }
    },
    diagnostics: {
      log(message) {
        void post("diagnostic.log", { message });
      }
    }
  };
  window.moduNote = api;
  globalThis.moduNote = api;
  flushQueuedMessages();
}());
''';
}

/// Result from parsing a JavaScript-to-host bridge message.
class ExtensionJavaScriptBridgeParseResult {
  /// Creates a successful parse result.
  const ExtensionJavaScriptBridgeParseResult.success(this.request)
    : requestId = null,
      errorCode = null,
      errorMessage = null;

  /// Creates a failed parse result.
  const ExtensionJavaScriptBridgeParseResult.failure({
    required this.errorCode,
    required this.errorMessage,
    this.requestId,
  }) : request = null;

  /// Parsed bridge request when parsing succeeds.
  final ExtensionBridgeRequest? request;

  /// Request id when a malformed message still supplied one.
  final String? requestId;

  /// Stable error code when parsing fails.
  final String? errorCode;

  /// Redacted error message when parsing fails.
  final String? errorMessage;

  /// Whether parsing produced a valid bridge request.
  bool get isSuccess {
    return request != null;
  }
}

/// Parses a JavaScript bridge payload and fails closed for malformed input.
ExtensionJavaScriptBridgeParseResult parseExtensionJavaScriptBridgeMessage({
  required String message,
  required String expectedExtensionId,
}) {
  final Object? decoded;
  try {
    decoded = jsonDecode(message);
  } on FormatException {
    return const ExtensionJavaScriptBridgeParseResult.failure(
      errorCode: 'malformed-json',
      errorMessage: 'Bridge message is not valid JSON.',
    );
  }
  if (decoded is! Map) {
    return const ExtensionJavaScriptBridgeParseResult.failure(
      errorCode: 'invalid-message-object',
      errorMessage: 'Bridge message must be a JSON object.',
    );
  }
  final Map<String, Object?> envelope = _objectMap(decoded);
  final String? requestId = _requiredString(envelope['requestId']);
  if (requestId == null) {
    return const ExtensionJavaScriptBridgeParseResult.failure(
      errorCode: 'invalid-request-id',
      errorMessage: 'Bridge message request id is invalid.',
    );
  }
  final String? extensionId = _requiredString(envelope['extensionId']);
  if (extensionId == null) {
    return ExtensionJavaScriptBridgeParseResult.failure(
      requestId: requestId,
      errorCode: 'invalid-extension-id',
      errorMessage: 'Bridge message extension id is invalid.',
    );
  }
  if (extensionId != expectedExtensionId) {
    return ExtensionJavaScriptBridgeParseResult.failure(
      requestId: requestId,
      errorCode: 'wrong-extension',
      errorMessage: 'Bridge message targeted a different extension.',
    );
  }
  final String? type = _requiredString(envelope['type']);
  if (type == null) {
    return ExtensionJavaScriptBridgeParseResult.failure(
      requestId: requestId,
      errorCode: 'invalid-message-type',
      errorMessage: 'Bridge message type is invalid.',
    );
  }
  final Object? rawPayload = envelope['payload'];
  if (rawPayload is! Map) {
    return ExtensionJavaScriptBridgeParseResult.failure(
      requestId: requestId,
      errorCode: 'invalid-message-payload',
      errorMessage: 'Bridge message payload must be an object.',
    );
  }
  return ExtensionJavaScriptBridgeParseResult.success(
    ExtensionBridgeRequest(
      requestId: requestId,
      extensionId: extensionId,
      type: type,
      payload: _objectMap(rawPayload),
    ),
  );
}

Map<String, Object?> _objectMap(Object? value) {
  if (value is! Map) {
    return const <String, Object?>{};
  }
  return <String, Object?>{
    for (final MapEntry<dynamic, dynamic> entry in value.entries)
      if (entry.key is String) entry.key as String: entry.value,
  };
}

String? _requiredString(Object? value) {
  return value is String && value.isNotEmpty ? value : null;
}

Map<String, Object?> _responseToJson(ExtensionBridgeResponse response) {
  final ExtensionBridgeError? error = response.error;
  return <String, Object?>{
    'requestId': response.requestId,
    'payload': response.payload,
    'error': error == null
        ? null
        : <String, Object?>{'code': error.code, 'message': error.message},
  };
}

Map<String, Object?> _hostMessageToJson(ExtensionBridgeHostMessage message) {
  return <String, Object?>{'type': message.type, 'payload': message.payload};
}

/// Creates an unguessable URL token for one prepared widget runtime.
String _newAssetToken() {
  final Random random = Random.secure();
  final List<int> bytes = List<int>.generate(18, (_) => random.nextInt(256));
  return base64Url.encode(bytes).replaceAll('=', '');
}

/// Resolves the WebView entry filename inside the prepared asset root.
String _indexFileName({String? htmlPath, required String panelHtmlPath}) {
  if (htmlPath != null) {
    return _lastPathSegment(htmlPath);
  }
  return _lastUrlPathSegment(panelHtmlPath);
}

/// Returns the directory that owns the first bundled HTML entry.
String _firstHtmlDirectory(Set<String> assetPaths) {
  for (final String assetPath in assetPaths) {
    if (assetPath.endsWith('.html') || assetPath.endsWith('.htm')) {
      return _urlParentPath(assetPath);
    }
  }
  return '';
}

/// Converts a bundled package path into a path relative to the HTML directory.
String _relativePathWithinHtmlDirectory(
  String assetPath,
  String htmlDirectory,
) {
  if (htmlDirectory.isEmpty) {
    return assetPath;
  }
  final String prefix = '$htmlDirectory/';
  return assetPath.startsWith(prefix)
      ? assetPath.substring(prefix.length)
      : assetPath;
}

/// Returns the final path segment for a package-relative URL path.
String _lastUrlPathSegment(String path) {
  final List<String> segments = path.replaceAll('\\', '/').split('/');
  return segments.isEmpty ? 'index.html' : segments.last;
}

/// Returns the parent path for a package-relative URL path.
String _urlParentPath(String path) {
  final String normalized = path.replaceAll('\\', '/');
  final int index = normalized.lastIndexOf('/');
  return index <= 0 ? '' : normalized.substring(0, index);
}

/// Converts an extension id into a filesystem-safe temporary name segment.
String _safeFilePart(String value) {
  final String sanitized = value.replaceAll(RegExp(r'[^A-Za-z0-9_.-]'), '-');
  return sanitized.isEmpty ? 'extension' : sanitized;
}

/// Returns the final path segment for the current platform separator.
String _lastPathSegment(String path) {
  return path.split(Platform.pathSeparator).last;
}

/// Returns the parent directory path for a platform path string.
String _parentPath(String path) {
  final int index = path.lastIndexOf(Platform.pathSeparator);
  return index <= 0 ? Platform.pathSeparator : path.substring(0, index);
}

/// Returns whether a decoded URL segment can escape the asset root.
bool _isUnsafePathSegment(String segment) {
  return segment.isEmpty ||
      segment == '.' ||
      segment == '..' ||
      segment.contains('/') ||
      segment.contains(r'\');
}

/// Resolves a conservative content type for a prepared widget asset path.
ContentType _contentTypeForPath(String path) {
  final String lower = path.toLowerCase();
  if (lower.endsWith('.html') || lower.endsWith('.htm')) {
    return ContentType.html;
  }
  if (lower.endsWith('.js') || lower.endsWith('.mjs')) {
    return ContentType('text', 'javascript', charset: 'utf-8');
  }
  if (lower.endsWith('.css')) {
    return ContentType('text', 'css', charset: 'utf-8');
  }
  if (lower.endsWith('.json')) {
    return ContentType.json;
  }
  if (lower.endsWith('.png')) {
    return ContentType('image', 'png');
  }
  if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) {
    return ContentType('image', 'jpeg');
  }
  if (lower.endsWith('.svg')) {
    return ContentType('image', 'svg+xml', charset: 'utf-8');
  }
  return ContentType.binary;
}

/// Sends a small plain-text HTTP error response.
Future<void> _sendPlainText(
  HttpResponse response,
  int statusCode,
  String body,
) async {
  response.statusCode = statusCode;
  response.headers.contentType = ContentType.text;
  response.write(body);
  await response.close();
}

String _joinPackagePath(String packageRootPath, String relativePath) {
  final String normalizedRoot = packageRootPath.endsWith(Platform.pathSeparator)
      ? packageRootPath.substring(0, packageRootPath.length - 1)
      : packageRootPath;
  return '$normalizedRoot${Platform.pathSeparator}${relativePath.replaceAll('/', Platform.pathSeparator)}';
}
