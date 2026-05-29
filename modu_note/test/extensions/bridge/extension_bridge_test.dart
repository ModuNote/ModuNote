import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_event_scope.dart';
import 'package:modu_note/editor_core/domain/events/ink_editor_public_event.dart';
import 'package:modu_note/extensions/bridge/extension_bridge.dart';
import 'package:modu_note/extensions/bridge/extension_bridge_models.dart';
import 'package:modu_note/extensions/host/extension_diagnostic.dart';
import 'package:modu_note/extensions/manifest/extension_manifest.dart';
import 'package:modu_note/workbench/capture/editor_region_screenshot.dart';

/// Verifies extension bridge permission checks and routing.
void main() {
  test(
    'routes allowed host commands and rejects unauthorized commands',
    () async {
      int executionCount = 0;
      final ExtensionBridge bridge = ExtensionBridge(
        extensionId: 'modunote.demo',
        capabilities: ExtensionCapabilitySet(<String>[
          'commands:execute:editor.history.undo',
        ]),
        commandExecutor:
            (String commandId, Map<String, Object?> arguments) async {
              executionCount += 1;
              return <String, Object?>{'commandId': commandId};
            },
      );
      addTearDown(bridge.dispose);

      final ExtensionBridgeResponse accepted = await bridge.handle(
        const ExtensionBridgeRequest(
          requestId: 'request-1',
          extensionId: 'modunote.demo',
          type: 'command.execute',
          payload: <String, Object?>{'commandId': 'editor.history.undo'},
        ),
      );
      final ExtensionBridgeResponse rejected = await bridge.handle(
        const ExtensionBridgeRequest(
          requestId: 'request-2',
          extensionId: 'modunote.demo',
          type: 'command.execute',
          payload: <String, Object?>{'commandId': 'editor.history.redo'},
        ),
      );

      expect(accepted.isSuccess, isTrue);
      expect(rejected.error?.code, 'permission-denied');
      expect(executionCount, 1);
    },
  );

  test('subscribes to allowed public events and can unsubscribe', () async {
    final StreamController<InkEditorPublicEvent> events =
        StreamController<InkEditorPublicEvent>.broadcast();
    final List<ExtensionBridgeHostMessage> messages =
        <ExtensionBridgeHostMessage>[];
    final ExtensionBridge bridge = ExtensionBridge(
      extensionId: 'modunote.demo',
      capabilities: ExtensionCapabilitySet(<String>[
        'events:read:stroke.committed',
      ]),
      publicEvents: events.stream,
      hostMessageSink: messages.add,
    );
    addTearDown(() async {
      await bridge.dispose();
      await events.close();
    });

    final ExtensionBridgeResponse response = await bridge.handle(
      const ExtensionBridgeRequest(
        requestId: 'request-1',
        extensionId: 'modunote.demo',
        type: 'event.subscribe',
        payload: <String, Object?>{
          'eventName': 'stroke.committed',
          'subscriptionId': 'sub-1',
        },
      ),
    );
    events.add(_publicEvent('stroke.committed'));
    await Future<void>.delayed(Duration.zero);
    await bridge.handle(
      const ExtensionBridgeRequest(
        requestId: 'request-2',
        extensionId: 'modunote.demo',
        type: 'event.unsubscribe',
        payload: <String, Object?>{'subscriptionId': 'sub-1'},
      ),
    );
    events.add(_publicEvent('stroke.committed'));
    await Future<void>.delayed(Duration.zero);

    expect(response.isSuccess, isTrue);
    expect(messages, hasLength(1));
    expect(messages.single.type, 'event.deliver');
  });

  test('gates state snapshots by capability and field allowlist', () async {
    final ExtensionBridge bridge = ExtensionBridge(
      extensionId: 'modunote.demo',
      capabilities: ExtensionCapabilitySet(<String>[
        'state:read:workspace.snapshot',
      ]),
      snapshotReader: (Iterable<String> fields) {
        return <String, Object?>{
          for (final String field in fields) field: 'value',
        };
      },
    );
    addTearDown(bridge.dispose);

    final ExtensionBridgeResponse accepted = await bridge.handle(
      const ExtensionBridgeRequest(
        requestId: 'request-1',
        extensionId: 'modunote.demo',
        type: 'state.getSnapshot',
        payload: <String, Object?>{
          'fields': <String>['documentId', 'pageId'],
        },
      ),
    );
    final ExtensionBridgeResponse rejected = await bridge.handle(
      const ExtensionBridgeRequest(
        requestId: 'request-2',
        extensionId: 'modunote.demo',
        type: 'state.getSnapshot',
        payload: <String, Object?>{
          'fields': <String>['documentId', 'rawStrokes'],
        },
      ),
    );

    expect(accepted.payload['snapshot'], <String, Object?>{
      'documentId': 'value',
      'pageId': 'value',
    });
    expect(rejected.error?.code, 'unsupported-snapshot-field');
  });

  test(
    'records redacted diagnostics from widgets and bridge failures',
    () async {
      final List<ExtensionDiagnostic> diagnostics = <ExtensionDiagnostic>[];
      final ExtensionBridge bridge = ExtensionBridge(
        extensionId: 'modunote.demo',
        capabilities: ExtensionCapabilitySet(<String>[]),
        diagnosticSink: diagnostics.add,
      );
      addTearDown(bridge.dispose);

      await bridge.handle(
        const ExtensionBridgeRequest(
          requestId: 'request-1',
          extensionId: 'modunote.demo',
          type: 'diagnostic.log',
          payload: <String, Object?>{'message': 'hello'},
        ),
      );
      await bridge.handle(
        const ExtensionBridgeRequest(
          requestId: 'request-2',
          extensionId: 'modunote.demo',
          type: 'unknown.message',
        ),
      );

      expect(diagnostics.first.reason, 'widget-diagnostic');
      expect(diagnostics.first.message, 'hello');
      expect(diagnostics.last.reason, 'unsupported-message');
    },
  );

  test('redacts path-like diagnostic payloads from widgets', () async {
    final List<ExtensionDiagnostic> diagnostics = <ExtensionDiagnostic>[];
    final ExtensionBridge bridge = ExtensionBridge(
      extensionId: 'modunote.demo',
      capabilities: ExtensionCapabilitySet(<String>[]),
      diagnosticSink: diagnostics.add,
    );
    addTearDown(bridge.dispose);

    await bridge.handle(
      const ExtensionBridgeRequest(
        requestId: 'request-1',
        extensionId: 'modunote.demo',
        type: 'diagnostic.log',
        payload: <String, Object?>{
          'message': 'failed at /Users/demo/project/secret.txt',
        },
      ),
    );

    expect(diagnostics.single.message, isNot(contains('/Users/demo')));
    expect(diagnostics.single.message, contains('[path]'));
  });

  test('records host command handler readiness lifecycle messages', () async {
    bool isReady = false;
    final ExtensionBridge bridge = ExtensionBridge(
      extensionId: 'modunote.demo',
      capabilities: ExtensionCapabilitySet(<String>[]),
      hostCommandReadySink: () {
        isReady = true;
      },
      hostCommandUnavailableSink: () {
        isReady = false;
      },
    );
    addTearDown(bridge.dispose);

    final ExtensionBridgeResponse readyResponse = await bridge.handle(
      const ExtensionBridgeRequest(
        requestId: 'request-ready',
        extensionId: 'modunote.demo',
        type: 'hostCommand.ready',
      ),
    );
    expect(readyResponse.isSuccess, isTrue);
    expect(isReady, isTrue);

    final ExtensionBridgeResponse unavailableResponse = await bridge.handle(
      const ExtensionBridgeRequest(
        requestId: 'request-unavailable',
        extensionId: 'modunote.demo',
        type: 'hostCommand.unavailable',
      ),
    );

    expect(unavailableResponse.isSuccess, isTrue);
    expect(isReady, isFalse);
  });

  test('rejects all bridge requests while the extension is disabled', () async {
    final ExtensionBridge bridge = ExtensionBridge(
      extensionId: 'modunote.demo',
      capabilities: ExtensionCapabilitySet(<String>[
        'commands:execute:editor.history.undo',
      ]),
      isExtensionEnabled: (String extensionId) {
        return false;
      },
      commandExecutor:
          (String commandId, Map<String, Object?> arguments) async {
            return <String, Object?>{'commandId': commandId};
          },
    );
    addTearDown(bridge.dispose);

    final ExtensionBridgeResponse response = await bridge.handle(
      const ExtensionBridgeRequest(
        requestId: 'request-1',
        extensionId: 'modunote.demo',
        type: 'command.execute',
        payload: <String, Object?>{'commandId': 'editor.history.undo'},
      ),
    );

    expect(response.error?.code, 'extension-disabled');
  });

  test('routes authorized region screenshot requests', () async {
    final ExtensionBridge bridge = ExtensionBridge(
      extensionId: 'modunote.demo',
      capabilities: ExtensionCapabilitySet(<String>[
        'capture:request:editor.region',
      ]),
      regionScreenshotRequester: (EditorRegionScreenshotRequest request) async {
        expect(request.source, EditorRegionScreenshotSource.editor);
        return _screenshot();
      },
    );
    addTearDown(bridge.dispose);

    final ExtensionBridgeResponse response = await bridge.handle(
      const ExtensionBridgeRequest(
        requestId: 'request-1',
        extensionId: 'modunote.demo',
        type: 'capture.requestRegionScreenshot',
        payload: <String, Object?>{'source': 'editor', 'format': 'image/png'},
      ),
    );

    expect(response.isSuccess, isTrue);
    expect(response.payload['capture'], isA<Map<String, Object?>>());
    expect(
      (response.payload['capture']! as Map<String, Object?>)['dataUrl'],
      startsWith('data:image/png;base64,'),
    );
  });

  test('rejects unauthorized region screenshot requests', () async {
    final ExtensionBridge bridge = ExtensionBridge(
      extensionId: 'modunote.demo',
      capabilities: ExtensionCapabilitySet(<String>[]),
      regionScreenshotRequester: (EditorRegionScreenshotRequest request) async {
        return _screenshot();
      },
    );
    addTearDown(bridge.dispose);

    final ExtensionBridgeResponse response = await bridge.handle(
      const ExtensionBridgeRequest(
        requestId: 'request-1',
        extensionId: 'modunote.demo',
        type: 'capture.requestRegionScreenshot',
      ),
    );

    expect(response.error?.code, 'permission-denied');
  });

  test('surfaces region screenshot cancellation failures', () async {
    final ExtensionBridge bridge = ExtensionBridge(
      extensionId: 'modunote.demo',
      capabilities: ExtensionCapabilitySet(<String>[
        'capture:request:editor.region',
      ]),
      regionScreenshotRequester: (EditorRegionScreenshotRequest request) async {
        throw const EditorRegionScreenshotException(
          code: EditorRegionScreenshotFailureCode.cancelled,
          message: 'cancelled',
        );
      },
    );
    addTearDown(bridge.dispose);

    final ExtensionBridgeResponse response = await bridge.handle(
      const ExtensionBridgeRequest(
        requestId: 'request-1',
        extensionId: 'modunote.demo',
        type: 'capture.requestRegionScreenshot',
      ),
    );

    expect(response.error?.code, 'capture-cancelled');
  });

  test('gates image clipboard and external Gemini handoff helpers', () async {
    final List<Uri> openedUrls = <Uri>[];
    final List<EditorRegionScreenshot> clipboardCaptures =
        <EditorRegionScreenshot>[];
    final ExtensionBridge bridge = ExtensionBridge(
      extensionId: 'modunote.demo',
      capabilities: ExtensionCapabilitySet(<String>[
        'capture:request:editor.region',
        'clipboard:write:image',
        'external:open:gemini.web',
      ]),
      regionScreenshotRequester: (EditorRegionScreenshotRequest request) async {
        return _screenshot();
      },
      imageClipboardWriter: (EditorRegionScreenshot screenshot) async {
        clipboardCaptures.add(screenshot);
        return <String, Object?>{
          'accepted': true,
          'transferKind': 'native-image-clipboard',
          'requiresManualUpload': false,
        };
      },
      externalUrlOpener: (Uri url) async {
        openedUrls.add(url);
        return <String, Object?>{'accepted': true};
      },
    );
    addTearDown(bridge.dispose);

    final ExtensionBridgeResponse captureResponse = await bridge.handle(
      const ExtensionBridgeRequest(
        requestId: 'request-0',
        extensionId: 'modunote.demo',
        type: 'capture.requestRegionScreenshot',
      ),
    );
    final Map<String, Object?> capturePayload =
        captureResponse.payload['capture']! as Map<String, Object?>;
    final ExtensionBridgeResponse clipboardResponse = await bridge.handle(
      ExtensionBridgeRequest(
        requestId: 'request-1',
        extensionId: 'modunote.demo',
        type: 'clipboard.writeImage',
        payload: <String, Object?>{
          'image': <String, Object?>{
            ...capturePayload,
            'dataUrl': 'data:image/png;base64,not-the-host-payload',
          },
        },
      ),
    );
    final ExtensionBridgeResponse externalResponse = await bridge.handle(
      const ExtensionBridgeRequest(
        requestId: 'request-2',
        extensionId: 'modunote.demo',
        type: 'external.openUrl',
        payload: <String, Object?>{'url': 'https://gemini.google.com/app'},
      ),
    );
    final ExtensionBridgeResponse blockedResponse = await bridge.handle(
      const ExtensionBridgeRequest(
        requestId: 'request-3',
        extensionId: 'modunote.demo',
        type: 'external.openUrl',
        payload: <String, Object?>{'url': 'https://example.com/'},
      ),
    );

    expect(captureResponse.isSuccess, isTrue);
    expect(clipboardResponse.isSuccess, isTrue);
    expect(externalResponse.isSuccess, isTrue);
    expect(blockedResponse.error?.code, 'unsupported-external-url');
    expect(clipboardCaptures.single.captureId, 'capture-1');
    expect(clipboardCaptures.single.bytes, _screenshot().bytes);
    expect(openedUrls.single.host, 'gemini.google.com');
  });

  test(
    'rejects clipboard handoff for captures not issued by the bridge',
    () async {
      final ExtensionBridge bridge = ExtensionBridge(
        extensionId: 'modunote.demo',
        capabilities: ExtensionCapabilitySet(<String>['clipboard:write:image']),
        imageClipboardWriter: (EditorRegionScreenshot screenshot) async {
          return <String, Object?>{'accepted': true};
        },
      );
      addTearDown(bridge.dispose);

      final ExtensionBridgeResponse response = await bridge.handle(
        ExtensionBridgeRequest(
          requestId: 'request-1',
          extensionId: 'modunote.demo',
          type: 'clipboard.writeImage',
          payload: <String, Object?>{'image': _screenshot().toJson()},
        ),
      );

      expect(response.error?.code, 'unknown-capture');
    },
  );
}

InkEditorPublicEvent _publicEvent(String eventName) {
  return InkEditorPublicEvent(
    eventId: 'event-1',
    eventName: eventName,
    eventVersion: 1,
    eventScope: InkEditorEventScope.document,
    entityIds: <String, String>{'documentId': 'document-1'},
    occurredAt: DateTime.utc(2026),
    source: 'test',
    payload: const <String, Object?>{},
  );
}

EditorRegionScreenshot _screenshot() {
  return EditorRegionScreenshot(
    captureId: 'capture-1',
    mimeType: 'image/png',
    width: 1,
    height: 1,
    bytes: Uint8List.fromList(<int>[0, 1, 2, 3]),
    source: EditorRegionScreenshotSource.editor,
    documentId: 'document-1',
    pageId: 'page-1',
    createdAt: DateTime.utc(2026, 5, 21),
  );
}
