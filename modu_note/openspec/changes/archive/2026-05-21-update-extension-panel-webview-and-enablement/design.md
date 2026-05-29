## Context
The current extension widget stack has two concrete HTML renderers:

- `NativeWindowExtensionHtmlRenderer`, which uses the
  `modu_note/extension_window` method channel and macOS-native WKWebView
  windows.
- `WebViewExtensionHtmlRenderer`, which directly imports `webview_flutter` for
  embedded rendering.

The default renderer is the native-window path. That avoids previous embedded
WebView pointer issues, but it fails on platforms or run modes where the native
extension window channel is unavailable. The user-facing result is a selected
extension panel that only shows an "extension windows unavailable" message.

`webview_all` provides a single Flutter WebView widget advertised on pub.dev for
Android, iOS, Linux, macOS, web, and Windows. This proposal intentionally tries
that package as the only concrete extension HTML renderer so the inspector panel
can render widget content in place.

## Decision
Replace custom extension native-window rendering with a `webview_all` embedded
renderer behind the existing `ExtensionHtmlRenderer` boundary.

Implementation SHALL first verify that `webview_all` exposes the operations the
current bridge requires:

- loading a prepared HTML string with a base URI for sibling assets
- receiving JavaScript-to-host bridge messages
- executing host-to-JavaScript callbacks for bridge responses and host events
- preventing navigation outside local widget scope
- surfacing renderer initialization and page-load failures as diagnostics

If any of these operations are unavailable on the target desktop runtime, the
implementation SHALL stop and revise the proposal instead of removing the
existing native-window or direct WebView renderer paths.

The extension widget layer remains responsible for:

- resolving extension HTML assets
- injecting the ModuNote bridge bootstrap
- applying the existing content-security policy
- creating and disposing widget sessions
- enforcing declared bridge capabilities
- publishing diagnostics through the extension host controller

The concrete renderer becomes responsible only for displaying the prepared HTML
document and forwarding bridge messages through the adapter API that the
implementation defines.

## Scope
In scope:

- add `webview_all` dependency
- remove `webview_flutter` direct dependency if no other active code needs it
- remove `NativeWindowExtensionHtmlRenderer`
- remove `WebViewExtensionHtmlRenderer`
- remove `extensionWindowMethodChannel` and related tests
- remove macOS `modu_note/extension_window` channel and
  `ExtensionWebViewWindowController`
- add a `webview_all` renderer adapter inside `lib/extensions/widgets/`
- add a focused renderer compatibility check before deleting existing renderer
  implementations
- keep architecture tests requiring concrete WebView dependencies to stay inside
  extension widget adapters
- update disabled extension rows so clicking them calls
  `ExtensionHostController.setExtensionEnabled(..., isEnabled: true)`
- expose a pending and failed enablement state without opening a widget panel

Out of scope:

- reintroducing docking or tabbed extension panels
- changing extension manifest contracts
- changing the bridge capability model
- supporting background extension runtimes
- adding marketplace installation flows

## Risks And Mitigations
- **Risk:** embedded WebView surfaces may again intercept note controls.
  Mitigation: preserve pointer-gate behavior if `webview_all` embeds native
  platform views and keep widget tests that verify surrounding controls remain
  clickable.
- **Risk:** `webview_all` platform behavior differs by OS. Mitigation: isolate
  usage to one renderer adapter, prove bridge-critical API support before
  deleting the fallback paths, and keep graceful diagnostics for renderer
  initialization failures.
- **Risk:** removing the native macOS window channel breaks tests or bridge
  message delivery assumptions. Mitigation: replace native-window tests with
  webview_all adapter tests and verify widget-owned command delivery still goes
  through the existing session registry.
- **Risk:** clicking a disabled extension accidentally opens a widget. Mitigation:
  disabled-row click SHALL only enable the extension; selecting a panel remains a
  separate click after enabled contributions appear.
- **Risk:** enablement persistence fails and leaves the row in an unclear state.
  Mitigation: show or record a failure diagnostic, keep the extension disabled,
  and avoid creating a widget session.
