## 1. Spec And Dependency Planning
- [x] 1.1 Apply and archive `add-inspector-extension-panel-selector`, or confirm
      its completed code and spec deltas are the implementation baseline for
      this change.
- [x] 1.2 Confirm `add-inspector-extension-panel-selector` remains compatible
      with click-to-enable disabled extension rows.
- [x] 1.3 Run a focused `webview_all` compatibility spike that proves prepared
      HTML string loading with base URI, JavaScript-to-host messages,
      host-to-JavaScript execution, local navigation blocking, and renderer
      failure diagnostics are available on the target desktop runtime.
- [x] 1.4 Add `webview_all` and remove direct `webview_flutter` if it is no
      longer used by active code.
- [x] 1.5 Run `openspec validate update-extension-panel-webview-and-enablement --strict`.

## 2. Extension Enablement UX
- [x] 2.1 Make disabled extension rows clickable.
- [x] 2.2 On disabled row click, call
      `ExtensionHostController.setExtensionEnabled(extensionId, isEnabled: true)`.
- [x] 2.3 Keep disabled-row clicks from selecting or rendering a widget in the
      same interaction.
- [x] 2.4 Show or record pending enablement state so repeated clicks do not issue
      duplicate enable requests for the same extension.
- [x] 2.5 Preserve the disabled row and show or record a failure diagnostic when
      enablement cannot be persisted.
- [x] 2.6 Update extension manager tests for click-to-enable behavior, pending
      and failed enablement behavior, and no
      widget session creation.

## 3. webview_all Renderer
- [x] 3.1 Do not remove existing renderer paths until the compatibility spike in
      task 1.3 has passed.
- [x] 3.2 Replace the default extension HTML renderer with a `webview_all`
      embedded renderer.
- [x] 3.3 Remove `NativeWindowExtensionHtmlRenderer`, native-window status UI,
      and `extensionWindowMethodChannel` from Dart code.
- [x] 3.4 Remove the direct `webview_flutter` renderer implementation.
- [x] 3.5 Keep bridge bootstrap injection, CSP injection, asset base URI
      handling, diagnostics, and session disposal behavior intact.
- [x] 3.6 Preserve or adapt pointer-gate behavior so inactive embedded WebView
      content cannot block surrounding note controls.

## 4. Platform Cleanup
- [x] 4.1 Remove the macOS `modu_note/extension_window` method channel.
- [x] 4.2 Remove `ExtensionWebViewWindowController` and related WKWebView window
      code from `AppDelegate.swift`.
- [x] 4.3 Keep unrelated native image clipboard handoff code intact.

## 5. Validation
- [x] 5.1 Update HTML widget host tests from native-window expectations to
      `webview_all` renderer expectations.
- [x] 5.2 Update architecture tests so concrete WebView imports allow
      `webview_all` only inside extension widget adapters.
- [x] 5.3 Run focused extension manager, HTML widget host, workspace, and
      architecture tests.
- [x] 5.4 Run `flutter analyze`.
- [x] 5.5 Run `flutter build macos --debug`.
- [x] 5.6 Run `openspec validate update-extension-panel-webview-and-enablement --strict`.
