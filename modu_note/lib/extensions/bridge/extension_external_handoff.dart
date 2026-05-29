import 'package:flutter/services.dart';
import 'package:modu_note/workbench/capture/editor_region_screenshot.dart';
import 'package:url_launcher/url_launcher.dart';

const MethodChannel _imageClipboardChannel = MethodChannel(
  'modu_note/image_clipboard',
);

/// Launches an external URL through the current platform shell.
typedef PlatformExternalUrlLauncher = Future<bool> Function(Uri url);

/// Writes a captured PNG to the best available clipboard image handoff surface.
Future<Map<String, Object?>> writeScreenshotImageToClipboard(
  EditorRegionScreenshot screenshot,
) async {
  try {
    final Map<Object?, Object?>? result = await _imageClipboardChannel
        .invokeMapMethod<Object?, Object?>('writePngImage', <String, Object?>{
          'pngBytes': screenshot.bytes,
          'mimeType': screenshot.mimeType,
          'captureId': screenshot.captureId,
        });
    if (result != null) {
      return <String, Object?>{
        for (final MapEntry<Object?, Object?> entry in result.entries)
          if (entry.key is String) entry.key! as String: entry.value,
      };
    }
  } on MissingPluginException {
    return _writeScreenshotDataUrlToClipboard(screenshot);
  } on PlatformException {
    return _writeScreenshotDataUrlToClipboard(screenshot);
  }
  return _writeScreenshotDataUrlToClipboard(screenshot);
}

/// Writes a captured PNG data URL to the system clipboard as a fallback.
Future<Map<String, Object?>> _writeScreenshotDataUrlToClipboard(
  EditorRegionScreenshot screenshot,
) async {
  await Clipboard.setData(ClipboardData(text: screenshot.dataUrl));
  return <String, Object?>{
    'accepted': true,
    'transferKind': 'clipboard-data-url',
    'mimeType': screenshot.mimeType,
    'captureId': screenshot.captureId,
    'requiresManualUpload': true,
    'message':
        'PNG data URL copied because native image clipboard is unavailable.',
  };
}

/// Opens an approved external URL outside the trusted extension WebView.
Future<Map<String, Object?>> openExternalUrl(
  Uri url, {
  PlatformExternalUrlLauncher launcher = launchExternalApplicationUrl,
}) async {
  final bool accepted = await launcher(url);
  return <String, Object?>{
    'accepted': accepted,
    'url': url.toString(),
    'transferKind': 'external-application-url',
  };
}

/// Launches a URL outside the trusted extension panel.
Future<bool> launchExternalApplicationUrl(Uri url) {
  return launchUrl(url, mode: LaunchMode.externalApplication);
}
