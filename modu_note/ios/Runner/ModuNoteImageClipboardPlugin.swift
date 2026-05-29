import Flutter
import UIKit

/// Flutter plugin that writes captured PNG bytes to the native iOS pasteboard.
final class ModuNoteImageClipboardPlugin: NSObject, FlutterPlugin {
  /// Registers the image clipboard method channel with the active Flutter engine.
  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "modu_note/image_clipboard",
      binaryMessenger: registrar.messenger()
    )
    let instance = ModuNoteImageClipboardPlugin()
    registrar.addMethodCallDelegate(instance, channel: channel)
  }

  /// Handles method calls from the Dart extension handoff service.
  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "writePngImage" else {
      result(FlutterMethodNotImplemented)
      return
    }
    guard
      let arguments = call.arguments as? [String: Any],
      let pngBytes = arguments["pngBytes"] as? FlutterStandardTypedData,
      let image = UIImage(data: pngBytes.data)
    else {
      result(
        FlutterError(
          code: "invalid-png-image",
          message: "PNG image data is invalid.",
          details: nil
        )
      )
      return
    }
    UIPasteboard.general.image = image
    result([
      "accepted": true,
      "transferKind": "native-image-clipboard",
      "mimeType": arguments["mimeType"] as? String ?? "image/png",
      "captureId": arguments["captureId"] as? String ?? "",
      "requiresManualUpload": false,
      "message": "PNG image copied to the native clipboard."
    ])
  }
}
