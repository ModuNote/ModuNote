# Design: InAppWebView extension widget runtime

## Context
Extension widgets are authored as npm TypeScript packages that compile to
package-local HTML and JavaScript assets. The current renderer prepares the HTML
as a string, injects the ModuNote bridge, and asks `webview_all` to load that
string with a base URI. That keeps the implementation small, but it leaves ES
module loading dependent on platform-specific behavior around string-loaded
documents, file origins, CSP, and relative asset resolution.

The next renderer should behave more like a browser loading a local web app:
each widget receives one stable origin, package-local assets resolve normally,
and bridge calls cross one explicit JavaScript handler boundary.

## Goals
- Render selected extension HTML panels with `flutter_inappwebview`.
- Preserve the extension authoring API exposed as both `window.moduNote` and the
  existing bare global `moduNote` identifier declared by
  `@modunote/extension-api`.
- Make `type="module" src="./main.js"` and sibling module imports work through
  same-origin local serving.
- Keep concrete WebView dependencies contained inside the extension widget
  layer.
- Fail closed for unsupported platforms, stale sessions, malformed bridge
  messages, and unauthorized navigation.

## Non-Goals
- Linux support in the first migration.
- Remote marketplace, remote widget content, or remote extension package
  loading.
- Loading Gemini or other remote AI pages inside the trusted extension panel.
- Background extension hosts or persistent extension processes.
- Reintroducing docking or detachable extension windows.

## Decisions

### Renderer
Use `flutter_inappwebview` as the single embedded extension widget renderer.
The adapter owns `InAppWebViewController`, JavaScript handlers, user scripts,
page-load diagnostics, navigation policy, and disposal. Public workbench,
contribution, editor-core, and bloc boundaries continue to see only
`ExtensionWidgetHost` and `ExtensionWidgetBuildRequest`.

### Widget asset serving
The renderer prepares a per-session runtime asset root before loading the
WebView:

1. Resolve and validate the selected package-local HTML file.
2. Copy only the selected widget asset directory into an app-owned temporary
   session directory.
3. Write a prepared `index.html` into that session directory with the
   default-deny CSP before extension-authored scripts.
4. Serve the prepared session directory through an InAppWebView-compatible
   localhost server bound only to `127.0.0.1` on a random available port.
5. Load the prepared `index.html` URL through `InAppWebView`.

Copying the widget asset directory avoids exposing the full extension package
root through the local server. The server URL must include an unguessable
session path segment or token, directory listing must be disabled, non-asset
paths must fail closed, and the server must be stopped when the widget session
is disposed.

### Bridge transport
Keep the public TypeScript API stable:

```javascript
moduNote.commands.execute(...)
moduNote.state.getSnapshot(...)
moduNote.events.subscribe(...)
window.moduNote.commands.execute(...)
window.moduNote.state.getSnapshot(...)
window.moduNote.events.subscribe(...)
```

The bootstrap must assign the API object in a way that preserves the
`declare global { const moduNote: ModuNoteApi; }` authoring contract used by
existing TypeScript widgets. Internally, the injected bootstrap sends bridge
envelopes through
`window.flutter_inappwebview.callHandler("ModuNoteBridge", envelope)`. Because
InAppWebView exposes its handler after platform readiness, the bootstrap must
queue requests made before `flutterInAppWebViewPlatformReady` and flush them in
order once the handler becomes available. This includes module top-level startup
calls such as `moduNote.state.getSnapshot(...)`. Host responses resolve the
original JavaScript promises by evaluating the existing
`window.__moduNoteResolve(requestId, response)` callback. Host-to-widget events
continue to use `window.__moduNoteDeliver(message)`.

### Content and navigation policy
The trusted widget origin is the generated localhost URL for the prepared
session directory. Package-local scripts, styles, and images are allowed from
that origin. Remote scripts, frames, navigations, and network resources remain
blocked by default. External web handoff, including Gemini, remains routed
through the host external-open bridge API rather than the trusted widget
WebView.

### Platform support
The first migration targets platforms supported by stable
`flutter_inappwebview` that matter for the current development path. Linux is
explicitly unsupported in this change. If the renderer is constructed on an
unsupported platform, the selected panel must show or record a renderer
diagnostic and leave the editor and inspector controls interactive.

## Risks
- Platform-view focus and pointer behavior may change again after replacing the
  renderer. Widget tests should cover that note controls and canvas interaction
  remain usable before and after opening extension panels.
- The local asset server creates a loopback surface. The runtime root must be
  limited to copied widget assets, and diagnostics must avoid logging absolute
  local paths.
- The bridge readiness sequence changes. Tests should cover immediate
  extension startup calls such as `moduNote.state.getSnapshot(...)`.

## Alternatives Considered
- Keep `webview_all` and use `loadFile`: simpler, but still leaves platform
  differences around `file://` origins, Windows virtual hosts, and bridge
  injection ordering.
- Keep `webview_all` and add `shelf_static`: strong serving model, but does not
  improve WebView bridge, user-script, or debug surfaces.
- Switch to `webview_flutter_plus`: local HTML support is convenient, but the
  platform story is narrower than the desired extension runtime path.
