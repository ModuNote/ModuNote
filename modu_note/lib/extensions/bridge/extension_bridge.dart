import 'dart:async';
import 'package:modu_note/editor_core/domain/events/ink_editor_public_event.dart';
import 'package:modu_note/extensions/bridge/extension_bridge_models.dart';
import 'package:modu_note/extensions/bridge/extension_workspace_snapshot.dart';
import 'package:modu_note/extensions/host/extension_diagnostic.dart';
import 'package:modu_note/extensions/manifest/extension_manifest.dart';
import 'package:modu_note/workbench/capture/editor_region_screenshot.dart';

/// Maximum host-issued captures retained for one active bridge session.
const int _maxIssuedCaptureCount = 4;

/// Executes a host-owned public command for an extension bridge request.
typedef ExtensionHostCommandExecutor =
    Future<Map<String, Object?>> Function(
      String commandId,
      Map<String, Object?> arguments,
    );

/// Emits host-to-widget messages.
typedef ExtensionHostMessageSink =
    void Function(ExtensionBridgeHostMessage message);

/// Reads a filtered state snapshot.
typedef ExtensionSnapshotReader =
    Map<String, Object?> Function(Iterable<String> fields);

/// Requests a user-selected editor region screenshot from the host workbench.
typedef ExtensionRegionScreenshotRequester =
    Future<EditorRegionScreenshot> Function(
      EditorRegionScreenshotRequest request,
    );

/// Prepares a captured screenshot for user-mediated image handoff.
typedef ExtensionImageClipboardWriter =
    Future<Map<String, Object?>> Function(EditorRegionScreenshot screenshot);

/// Opens an approved external URL outside the trusted extension bridge context.
typedef ExtensionExternalUrlOpener =
    Future<Map<String, Object?>> Function(Uri url);

/// Receives extension diagnostics.
typedef ExtensionDiagnosticSink = void Function(ExtensionDiagnostic diagnostic);

/// Checks whether the owning extension is currently enabled.
typedef ExtensionBridgeEnablementChecker = bool Function(String extensionId);

/// Receives widget command handler readiness lifecycle changes.
typedef ExtensionHostCommandReadinessSink = void Function();

/// Capability-gated bridge for one active extension widget context.
class ExtensionBridge {
  /// Creates an extension bridge.
  ExtensionBridge({
    required this.extensionId,
    required this.capabilities,
    ExtensionHostCommandExecutor? commandExecutor,
    Stream<InkEditorPublicEvent>? publicEvents,
    ExtensionHostMessageSink? hostMessageSink,
    ExtensionSnapshotReader? snapshotReader,
    ExtensionRegionScreenshotRequester? regionScreenshotRequester,
    ExtensionImageClipboardWriter? imageClipboardWriter,
    ExtensionExternalUrlOpener? externalUrlOpener,
    ExtensionDiagnosticSink? diagnosticSink,
    ExtensionHostCommandReadinessSink? hostCommandReadySink,
    ExtensionHostCommandReadinessSink? hostCommandUnavailableSink,
    ExtensionBridgeEnablementChecker? isExtensionEnabled,
  }) : _commandExecutor = commandExecutor,
       _publicEvents = publicEvents,
       _hostMessageSink = hostMessageSink,
       _snapshotReader = snapshotReader,
       _regionScreenshotRequester = regionScreenshotRequester,
       _imageClipboardWriter = imageClipboardWriter,
       _externalUrlOpener = externalUrlOpener,
       _diagnosticSink = diagnosticSink,
       _hostCommandReadySink = hostCommandReadySink,
       _hostCommandUnavailableSink = hostCommandUnavailableSink,
       _isExtensionEnabled = isExtensionEnabled;

  /// Active extension id.
  final String extensionId;

  /// Manifest-declared capabilities.
  final ExtensionCapabilitySet capabilities;

  final ExtensionHostCommandExecutor? _commandExecutor;
  final Stream<InkEditorPublicEvent>? _publicEvents;
  final ExtensionHostMessageSink? _hostMessageSink;
  final ExtensionSnapshotReader? _snapshotReader;
  final ExtensionRegionScreenshotRequester? _regionScreenshotRequester;
  final ExtensionImageClipboardWriter? _imageClipboardWriter;
  final ExtensionExternalUrlOpener? _externalUrlOpener;
  final ExtensionDiagnosticSink? _diagnosticSink;
  final ExtensionHostCommandReadinessSink? _hostCommandReadySink;
  final ExtensionHostCommandReadinessSink? _hostCommandUnavailableSink;
  final ExtensionBridgeEnablementChecker? _isExtensionEnabled;
  final Map<String, StreamSubscription<InkEditorPublicEvent>> _subscriptions =
      <String, StreamSubscription<InkEditorPublicEvent>>{};
  final Map<String, EditorRegionScreenshot> _issuedCaptures =
      <String, EditorRegionScreenshot>{};
  bool _isDisposed = false;

  /// Handles one widget-to-host bridge request.
  Future<ExtensionBridgeResponse> handle(ExtensionBridgeRequest request) async {
    if (_isDisposed) {
      return _failure(request, 'bridge-disposed', 'Extension bridge disposed.');
    }
    if (request.extensionId != extensionId) {
      return _failure(
        request,
        'wrong-extension',
        'Bridge request targeted a different extension.',
      );
    }
    final ExtensionBridgeEnablementChecker? isExtensionEnabled =
        _isExtensionEnabled;
    if (isExtensionEnabled != null && !isExtensionEnabled(extensionId)) {
      return _failure(request, 'extension-disabled', 'Extension is disabled.');
    }
    try {
      switch (request.type) {
        case 'command.execute':
          return await _executeCommand(request);
        case 'event.subscribe':
          return _subscribeToEvent(request);
        case 'event.unsubscribe':
          return _unsubscribeFromEvent(request);
        case 'state.getSnapshot':
          return _readSnapshot(request);
        case 'capture.requestRegionScreenshot':
          return await _requestRegionScreenshot(request);
        case 'clipboard.writeImage':
          return await _writeImageToClipboard(request);
        case 'external.openUrl':
          return await _openExternalUrl(request);
        case 'diagnostic.log':
          return _recordDiagnostic(request);
        case 'hostCommand.ready':
          return _markHostCommandReady(request);
        case 'hostCommand.unavailable':
          return _markHostCommandUnavailable(request);
        default:
          return _failure(
            request,
            'unsupported-message',
            'Unsupported extension bridge message.',
          );
      }
    } catch (error) {
      _emitDiagnostic('bridge-handler-failed', request.type);
      return _failure(
        request,
        'bridge-handler-failed',
        'Extension bridge request failed.',
      );
    }
  }

  /// Disposes bridge subscriptions.
  Future<void> dispose() async {
    if (_isDisposed) {
      return;
    }
    _isDisposed = true;
    final List<StreamSubscription<InkEditorPublicEvent>> subscriptions =
        _subscriptions.values.toList(growable: false);
    _subscriptions.clear();
    for (final StreamSubscription<InkEditorPublicEvent> subscription
        in subscriptions) {
      await subscription.cancel();
    }
  }

  /// Emits a redacted bridge diagnostic from the host boundary.
  void recordDiagnostic({
    required String reason,
    required String message,
    ExtensionDiagnosticLevel level = ExtensionDiagnosticLevel.warning,
  }) {
    _diagnosticSink?.call(
      ExtensionDiagnostic(
        extensionId: extensionId,
        level: level,
        reason: reason,
        message: message,
      ),
    );
  }

  Future<ExtensionBridgeResponse> _executeCommand(
    ExtensionBridgeRequest request,
  ) async {
    final String? commandId = _stringPayload(request, 'commandId');
    if (commandId == null || !isStableExtensionIdentifier(commandId)) {
      return _failure(request, 'invalid-command-id', 'Invalid command id.');
    }
    if (!capabilities.allowsCommandExecution(commandId)) {
      return _failure(
        request,
        'permission-denied',
        'Command execution is not allowed.',
      );
    }
    final ExtensionHostCommandExecutor? commandExecutor = _commandExecutor;
    if (commandExecutor == null) {
      return _failure(
        request,
        'unsupported-host-command',
        'No host command executor is available.',
      );
    }
    final Map<String, Object?> arguments = _mapPayload(
      request.payload['arguments'],
    );
    final Map<String, Object?> result = await commandExecutor(
      commandId,
      arguments,
    );
    return ExtensionBridgeResponse.success(
      requestId: request.requestId,
      payload: result,
    );
  }

  ExtensionBridgeResponse _subscribeToEvent(ExtensionBridgeRequest request) {
    final String? eventName = _stringPayload(request, 'eventName');
    if (eventName == null || !isStableExtensionIdentifier(eventName)) {
      return _failure(request, 'invalid-event-name', 'Invalid event name.');
    }
    if (!capabilities.allowsEventRead(eventName)) {
      return _failure(
        request,
        'permission-denied',
        'Public event read is not allowed.',
      );
    }
    final Stream<InkEditorPublicEvent>? publicEvents = _publicEvents;
    final ExtensionHostMessageSink? hostMessageSink = _hostMessageSink;
    if (publicEvents == null || hostMessageSink == null) {
      return _failure(
        request,
        'event-stream-unavailable',
        'No public event stream is available.',
      );
    }
    final String subscriptionId =
        _stringPayload(request, 'subscriptionId') ??
        'subscription-${_subscriptions.length + 1}';
    _subscriptions[subscriptionId]?.cancel();
    _subscriptions[subscriptionId] = publicEvents
        .where((InkEditorPublicEvent event) => event.eventName == eventName)
        .listen((InkEditorPublicEvent event) {
          hostMessageSink(
            ExtensionBridgeHostMessage(
              type: 'event.deliver',
              payload: <String, Object?>{
                'subscriptionId': subscriptionId,
                'event': event.toJson(),
              },
            ),
          );
        });
    return ExtensionBridgeResponse.success(
      requestId: request.requestId,
      payload: <String, Object?>{'subscriptionId': subscriptionId},
    );
  }

  ExtensionBridgeResponse _unsubscribeFromEvent(
    ExtensionBridgeRequest request,
  ) {
    final String? subscriptionId = _stringPayload(request, 'subscriptionId');
    if (subscriptionId == null) {
      return _failure(
        request,
        'invalid-subscription-id',
        'Invalid subscription id.',
      );
    }
    final StreamSubscription<InkEditorPublicEvent>? subscription =
        _subscriptions.remove(subscriptionId);
    subscription?.cancel();
    return ExtensionBridgeResponse.success(requestId: request.requestId);
  }

  ExtensionBridgeResponse _readSnapshot(ExtensionBridgeRequest request) {
    if (!capabilities.allowsWorkspaceSnapshotRead) {
      return _failure(
        request,
        'permission-denied',
        'Workspace snapshot read is not allowed.',
      );
    }
    final ExtensionSnapshotReader? snapshotReader = _snapshotReader;
    if (snapshotReader == null) {
      return _failure(
        request,
        'snapshot-unavailable',
        'No snapshot reader is available.',
      );
    }
    final List<String>? fields = _stringListPayload(request, 'fields');
    if (fields == null || fields.isEmpty) {
      return _failure(
        request,
        'invalid-snapshot-fields',
        'Snapshot fields are required.',
      );
    }
    final bool hasUnsupportedField = fields.any(
      (String field) => !ExtensionSnapshotFields.allowed.contains(field),
    );
    if (hasUnsupportedField) {
      return _failure(
        request,
        'unsupported-snapshot-field',
        'Snapshot field is not supported.',
      );
    }
    return ExtensionBridgeResponse.success(
      requestId: request.requestId,
      payload: <String, Object?>{'snapshot': snapshotReader(fields)},
    );
  }

  Future<ExtensionBridgeResponse> _requestRegionScreenshot(
    ExtensionBridgeRequest request,
  ) async {
    if (!capabilities.allowsEditorRegionScreenshotCapture) {
      return _failure(
        request,
        'permission-denied',
        'Editor region screenshot capture is not allowed.',
      );
    }
    final ExtensionRegionScreenshotRequester? requester =
        _regionScreenshotRequester;
    if (requester == null) {
      return _failure(
        request,
        'capture-unavailable',
        'No editor region screenshot provider is available.',
      );
    }
    try {
      final EditorRegionScreenshot screenshot = await requester(
        EditorRegionScreenshotRequest.fromJson(request.payload),
      );
      _rememberIssuedCapture(screenshot);
      return ExtensionBridgeResponse.success(
        requestId: request.requestId,
        payload: <String, Object?>{'capture': screenshot.toJson()},
      );
    } on EditorRegionScreenshotException catch (error) {
      return _failure(request, error.code.bridgeCode, error.message);
    }
  }

  Future<ExtensionBridgeResponse> _writeImageToClipboard(
    ExtensionBridgeRequest request,
  ) async {
    if (!capabilities.allowsImageClipboardWrite) {
      return _failure(
        request,
        'permission-denied',
        'Image clipboard handoff is not allowed.',
      );
    }
    final ExtensionImageClipboardWriter? imageClipboardWriter =
        _imageClipboardWriter;
    if (imageClipboardWriter == null) {
      return _failure(
        request,
        'clipboard-unavailable',
        'No image clipboard handoff provider is available.',
      );
    }
    final String? captureId = _captureIdPayload(request);
    if (captureId == null) {
      return _failure(
        request,
        'invalid-image-payload',
        'Image payload is invalid.',
      );
    }
    final EditorRegionScreenshot? screenshot = _issuedCaptures[captureId];
    if (screenshot == null) {
      return _failure(
        request,
        'unknown-capture',
        'Image payload was not issued by this bridge session.',
      );
    }
    final Map<String, Object?> result = await imageClipboardWriter(screenshot);
    return ExtensionBridgeResponse.success(
      requestId: request.requestId,
      payload: result,
    );
  }

  Future<ExtensionBridgeResponse> _openExternalUrl(
    ExtensionBridgeRequest request,
  ) async {
    final String? rawUrl = _stringPayload(request, 'url');
    final Uri? url = rawUrl == null ? null : Uri.tryParse(rawUrl);
    final String? externalTarget = _externalTargetForUrl(url);
    if (url == null || externalTarget == null) {
      return _failure(
        request,
        'unsupported-external-url',
        'External URL is not approved.',
      );
    }
    if (!capabilities.allowsExternalOpen(externalTarget)) {
      return _failure(
        request,
        'permission-denied',
        'External URL opening is not allowed.',
      );
    }
    final ExtensionExternalUrlOpener? externalUrlOpener = _externalUrlOpener;
    if (externalUrlOpener == null) {
      return _failure(
        request,
        'external-open-unavailable',
        'No external URL opener is available.',
      );
    }
    final Map<String, Object?> result = await externalUrlOpener(url);
    return ExtensionBridgeResponse.success(
      requestId: request.requestId,
      payload: result,
    );
  }

  ExtensionBridgeResponse _recordDiagnostic(ExtensionBridgeRequest request) {
    final String message =
        _stringPayload(request, 'message') ?? 'Extension diagnostic.';
    _diagnosticSink?.call(
      ExtensionDiagnostic(
        extensionId: extensionId,
        level: ExtensionDiagnosticLevel.info,
        reason: 'widget-diagnostic',
        message: _redactedDiagnosticMessage(message),
      ),
    );
    return ExtensionBridgeResponse.success(requestId: request.requestId);
  }

  ExtensionBridgeResponse _markHostCommandReady(
    ExtensionBridgeRequest request,
  ) {
    _hostCommandReadySink?.call();
    return ExtensionBridgeResponse.success(requestId: request.requestId);
  }

  ExtensionBridgeResponse _markHostCommandUnavailable(
    ExtensionBridgeRequest request,
  ) {
    _hostCommandUnavailableSink?.call();
    return ExtensionBridgeResponse.success(requestId: request.requestId);
  }

  ExtensionBridgeResponse _failure(
    ExtensionBridgeRequest request,
    String code,
    String message,
  ) {
    _emitDiagnostic(code, request.type);
    return ExtensionBridgeResponse.failure(
      requestId: request.requestId,
      error: ExtensionBridgeError(code: code, message: message),
    );
  }

  void _emitDiagnostic(String reason, String messageType) {
    recordDiagnostic(
      reason: reason,
      message: 'Extension bridge rejected $messageType.',
    );
  }

  /// Stores a bounded capture reference for later privileged handoff.
  void _rememberIssuedCapture(EditorRegionScreenshot screenshot) {
    _issuedCaptures[screenshot.captureId] = screenshot;
    while (_issuedCaptures.length > _maxIssuedCaptureCount) {
      _issuedCaptures.remove(_issuedCaptures.keys.first);
    }
  }

  String? _stringPayload(ExtensionBridgeRequest request, String key) {
    final Object? value = request.payload[key];
    return value is String && value.isNotEmpty ? value : null;
  }

  List<String>? _stringListPayload(ExtensionBridgeRequest request, String key) {
    final Object? value = request.payload[key];
    if (value is! List) {
      return null;
    }
    final List<String> strings = <String>[];
    for (final Object? item in value) {
      if (item is! String || item.isEmpty) {
        return null;
      }
      strings.add(item);
    }
    return strings;
  }

  Map<String, Object?> _mapPayload(Object? value) {
    if (value is! Map) {
      return const <String, Object?>{};
    }
    return <String, Object?>{
      for (final MapEntry<dynamic, dynamic> entry in value.entries)
        if (entry.key is String) entry.key as String: entry.value,
    };
  }

  String? _captureIdPayload(ExtensionBridgeRequest request) {
    final Map<String, Object?> image = _mapPayload(request.payload['image']);
    final String? captureId = image['captureId'] is String
        ? image['captureId']! as String
        : null;
    return captureId == null || captureId.isEmpty ? null : captureId;
  }

  String? _externalTargetForUrl(Uri? url) {
    if (url == null || url.scheme != 'https') {
      return null;
    }
    if (url.host == 'gemini.google.com') {
      return 'gemini.web';
    }
    return null;
  }

  String _redactedDiagnosticMessage(String message) {
    final String singleLine = message.replaceAll(RegExp(r'\s+'), ' ').trim();
    final String withoutUnixPaths = singleLine.replaceAll(
      RegExp(r'/(?:[^/\s]+/)*[^/\s]+'),
      '[path]',
    );
    final String withoutWindowsPaths = withoutUnixPaths.replaceAll(
      RegExp(r'[A-Za-z]:\\(?:[^\\\s]+\\)*[^\\\s]+'),
      '[path]',
    );
    if (withoutWindowsPaths.length <= 240) {
      return withoutWindowsPaths;
    }
    return '${withoutWindowsPaths.substring(0, 240)}...';
  }
}
