import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modu_note/extensions/bridge/extension_external_handoff.dart';
import 'package:modu_note/workbench/capture/editor_region_screenshot.dart';

/// Verifies native image handoff behavior for extension bridge helpers.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const MethodChannel channel = MethodChannel('modu_note/image_clipboard');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  testWidgets(
    'writes captured PNG bytes through the native image clipboard channel',
    (WidgetTester tester) async {
      MethodCall? observedCall;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
            observedCall = call;
            return <String, Object?>{
              'accepted': true,
              'transferKind': 'native-image-clipboard',
              'mimeType': 'image/png',
              'captureId': 'capture-1',
              'requiresManualUpload': false,
            };
          });

      final Map<String, Object?> result = await writeScreenshotImageToClipboard(
        _screenshot(),
      );
      final Map<Object?, Object?> arguments =
          observedCall!.arguments! as Map<Object?, Object?>;

      expect(observedCall?.method, 'writePngImage');
      expect(arguments['pngBytes'], _png);
      expect(result, <String, Object?>{
        'accepted': true,
        'transferKind': 'native-image-clipboard',
        'mimeType': 'image/png',
        'captureId': 'capture-1',
        'requiresManualUpload': false,
      });
    },
  );

  test('opens external URLs through an injected platform launcher', () async {
    Uri? launchedUrl;

    final Map<String, Object?> result = await openExternalUrl(
      Uri.parse('https://gemini.google.com'),
      launcher: (Uri url) async {
        launchedUrl = url;
        return true;
      },
    );

    expect(launchedUrl, Uri.parse('https://gemini.google.com'));
    expect(result['accepted'], isTrue);
    expect(result['transferKind'], 'external-application-url');
  });
}

final Uint8List _png = Uint8List.fromList(<int>[137, 80, 78, 71]);

EditorRegionScreenshot _screenshot() {
  return EditorRegionScreenshot(
    captureId: 'capture-1',
    mimeType: 'image/png',
    width: 1,
    height: 1,
    bytes: _png,
    source: EditorRegionScreenshotSource.editor,
    createdAt: DateTime.utc(2026, 5, 21),
  );
}
