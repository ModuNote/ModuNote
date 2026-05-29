import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  /// Registers host platform channels after the Flutter engine is ready.
  override func applicationDidFinishLaunching(_ notification: Notification) {
    super.applicationDidFinishLaunching(notification)
    registerImageClipboardChannel()
  }

  /// Keeps the desktop app lifecycle window-scoped.
  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return true
  }

  /// Enables secure state restoration for the macOS runner.
  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }

  /// Exposes native PNG image clipboard writes to the Dart extension handoff service.
  private func registerImageClipboardChannel() {
    guard let controller = mainFlutterWindow?.contentViewController as? FlutterViewController else {
      return
    }
    let channel = FlutterMethodChannel(
      name: "modu_note/image_clipboard",
      binaryMessenger: controller.engine.binaryMessenger
    )
    channel.setMethodCallHandler { call, result in
      guard call.method == "writePngImage" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard
        let arguments = call.arguments as? [String: Any],
        let pngBytes = arguments["pngBytes"] as? FlutterStandardTypedData,
        let image = NSImage(data: pngBytes.data)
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
      let pasteboard = NSPasteboard.general
      pasteboard.clearContents()
      let accepted = pasteboard.writeObjects([image])
      result([
        "accepted": accepted,
        "transferKind": "native-image-clipboard",
        "mimeType": arguments["mimeType"] as? String ?? "image/png",
        "captureId": arguments["captureId"] as? String ?? "",
        "requiresManualUpload": false,
        "message": "PNG image copied to the native clipboard."
      ])
    }
  }
}
