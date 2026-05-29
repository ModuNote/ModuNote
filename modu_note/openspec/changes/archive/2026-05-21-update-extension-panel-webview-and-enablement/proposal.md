## Why
The inspector extension list currently shows disabled extensions but does not
offer a way to re-enable them after the toggle UI was removed. Also, selected
HTML panels currently rely on native extension windows by default, so the user
can select a panel but still see a platform-unavailable message instead of the
widget content.

## What Changes
- Make disabled extension rows clickable: clicking a disabled extension enables
  it without immediately creating a widget session.
- Show enablement progress or failure without selecting a widget when disabled
  row enablement is still pending or cannot be persisted.
- Replace the current native-window/default HTML renderer with a `webview_all`
  based embedded renderer.
- Prove `webview_all` supports the bridge-critical WebView operations before
  removing the existing native-window and direct `webview_flutter` paths.
- Remove the custom native extension window method channel and macOS WKWebView
  window controller path for extension widgets.
- Remove the direct `webview_flutter` adapter path from extension widget
  rendering and use `webview_all` as the single concrete HTML rendering adapter.
- Keep the extension bridge, content-security policy injection, capability
  checks, and widget session lifecycle behind the existing extension widget
  layer.

## Dependencies
- Builds on `add-inspector-extension-panel-selector`; that change must be
  applied and archived, or otherwise treated as the implementation baseline,
  before this change is applied.
- `webview_all` is proposed because pub.dev lists version `1.0.3` with support
  for Android, iOS, Linux, macOS, web, and Windows.

## Impact
- Affected specs: `extension-host`, `editor-code-organization`
- Affected code: `pubspec.yaml`, `pubspec.lock`,
  `lib/extensions/widgets/html_extension_widget_host.dart`,
  macOS extension-window platform channel code, extension manager panel tests,
  HTML widget host tests, architecture tests
- User-visible impact: disabled extensions can be re-enabled from the inspector
  list, and selected extension widgets attempt to render in the inspector panel
  instead of opening a separate native window.
