## 1. Dependencies
- [x] 1.1 Add `flutter_inappwebview` while keeping `webview_all` available until renderer parity tests pass.
- [x] 1.2 Run dependency resolution and confirm the lockfile contains the expected renderer package versions.

## 2. InAppWebView Renderer
- [x] 2.1 Replace the active HTML extension widget adapter with an `InAppWebView` adapter contained under `lib/extensions/widgets/`.
- [x] 2.2 Register a `ModuNoteBridge` JavaScript handler that parses existing bridge envelopes and routes them through `ExtensionBridge`.
- [x] 2.3 Queue JavaScript bridge requests made before `flutterInAppWebViewPlatformReady` and flush them in order once the handler is ready.
- [x] 2.4 Deliver bridge responses and host events back into JavaScript through evaluated callbacks correlated by request id.
- [x] 2.5 Surface renderer initialization, page-load, JavaScript handler, and unsupported-platform failures as redacted extension diagnostics.

## 3. Local Widget Asset Runtime
- [x] 3.1 Prepare a per-session temporary widget asset root from the selected package-local widget directory.
- [x] 3.2 Inject the default-deny CSP into the prepared HTML before extension-authored scripts run.
- [x] 3.3 Serve the prepared widget root through a `127.0.0.1` loopback localhost URL with a random port and unguessable session token or path.
- [x] 3.4 Reject non-GET/HEAD requests, directory listing, path traversal, host mismatches, and requests outside the copied widget asset root.
- [x] 3.5 Dispose the local server and temporary session assets when the widget session is replaced, disabled, or the workbench scope is disposed.

## 4. Policy and Platform Handling
- [x] 4.1 Enforce navigation allowlists so trusted panels can load only their prepared local widget origin.
- [x] 4.2 Keep remote AI pages and other external URLs outside the trusted widget WebView.
- [x] 4.3 Render a diagnostic fallback for Linux or any runtime where `flutter_inappwebview` cannot initialize.
- [x] 4.4 Preserve fixed-panel behavior without docking wrappers, custom native extension windows, or layout-driven session churn.

## 5. Tests
- [x] 5.1 Add unit tests for widget asset root preparation, CSP injection, path containment, and cleanup.
- [x] 5.2 Add local server policy tests for loopback binding, unguessable session routing, method rejection, directory listing denial, and traversal rejection.
- [x] 5.3 Add bridge tests for JavaScript handler parsing, pre-ready request queueing, startup bare-global `moduNote.state.getSnapshot(...)`, `window.moduNote` access, response correlation, malformed messages, stale sessions, and wrong-extension traffic.
- [x] 5.4 Add widget tests covering selected extension panel rendering, renderer fallback, inspector return behavior, and note controls remaining clickable.
- [x] 5.5 Run extension npm build/test suites when sample widget bundles are touched.
- [x] 5.6 Run `flutter test` for focused extension/widget tests and `flutter analyze`.
- [x] 5.7 Add and run a target-desktop integration smoke test that exercises the real `InAppWebView` widget, local asset URL loading, startup bridge queueing, and a host response delivered back into JavaScript.

## 6. OpenSpec and Documentation
- [x] 6.1 Update any architecture tests or import-boundary checks from `webview_all` to `flutter_inappwebview`.
- [x] 6.2 Update developer-facing extension notes if local widget serving or Linux support status changes author expectations.
- [x] 6.3 Remove `webview_all` from the dependency graph only after InAppWebView renderer parity tests pass.
- [x] 6.4 Run `openspec validate migrate-extension-widgets-to-inappwebview --strict`.
