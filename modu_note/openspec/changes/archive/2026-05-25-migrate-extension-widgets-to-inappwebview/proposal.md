# Change: Migrate extension widgets to flutter_inappwebview

## Why
Extension HTML widgets currently rely on a `webview_all` renderer that loads
prepared HTML through `loadHtmlString`. That path is brittle for TypeScript
widgets that load package-local ES modules such as `./main.js`, and it makes
the JavaScript bridge harder to reason about when widget assets need a stable
same-origin runtime.

`flutter_inappwebview` provides a richer embedded WebView surface with
JavaScript handlers, user-script injection, and a localhost serving path that
better matches VS Code-style HTML widget panels.

## What Changes
- Replace the embedded extension widget renderer with a
  `flutter_inappwebview`-backed adapter.
- Serve each selected extension widget from a host-prepared localhost asset
  root so package-local module scripts, styles, and images share one origin.
- Move JavaScript-to-host bridge delivery to `addJavaScriptHandler` while
  preserving the public ModuNote TypeScript API surface, including the existing
  bare global `moduNote` compatibility used by bundled sample extensions.
- Keep the trusted widget renderer default-deny: package-local assets are
  allowed, remote widget content and remote navigation remain blocked.
- Treat Linux as unsupported for the first `flutter_inappwebview` migration and
  surface a renderer diagnostic instead of crashing.
- Remove the active `webview_all` extension renderer path and dependency once
  parity tests cover the bridge-critical operations.

## Impact
- Affected specs: `extension-host`, `editor-code-organization`
- Affected code:
  - `pubspec.yaml` and `pubspec.lock`
  - `lib/extensions/widgets/`
  - `lib/extensions/bridge/`
  - `test/extensions/widgets/`
  - project-local sample extensions under `extensions/` only if bridge
    bootstrap compatibility requires regenerated widget bundles
- New dependency: `flutter_inappwebview`
- Removed dependency: `webview_all`
