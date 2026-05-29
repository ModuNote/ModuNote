## ADDED Requirements
### Requirement: InAppWebView extension HTML renderer
The extension widget layer SHALL render selected extension HTML panels through a
single `flutter_inappwebview` based embedded renderer instead of `webview_all`,
custom native extension windows, or direct `webview_flutter` adapters.

#### Scenario: Render selected HTML in the inspector panel
- **WHEN** the user selects an enabled extension HTML panel from the inspector
  list
- **THEN** the extension widget layer SHALL prepare a session-scoped local
  widget runtime for that panel
- **AND** it SHALL render the prepared widget URL through the
  `flutter_inappwebview` adapter in the fixed auxiliary panel
- **AND** it SHALL NOT show an "extension windows unavailable" state when the
  platform can host the `flutter_inappwebview` renderer

#### Scenario: Verify bridge-critical renderer operations before removal
- **WHEN** the implementation replaces the existing `webview_all` renderer with
  `flutter_inappwebview`
- **THEN** it SHALL verify that the adapter can load prepared package-local HTML
  from the local widget runtime
- **AND** it SHALL verify JavaScript-to-host bridge message delivery through the
  InAppWebView JavaScript handler
- **AND** it SHALL verify host-to-JavaScript command delivery for bridge
  responses and host events
- **AND** it SHALL verify module startup bridge calls made before
  `flutterInAppWebViewPlatformReady` are queued and delivered after the handler
  becomes available
- **AND** it SHALL verify navigation outside the prepared widget origin is
  blocked or rejected
- **AND** it SHALL verify renderer initialization and page-load failures can be
  surfaced as extension diagnostics
- **AND** the implementation SHALL NOT remove the existing renderer path until
  those operations are covered by focused tests and a target-desktop
  integration smoke test that runs the real `InAppWebView` widget

#### Scenario: Keep bridge and lifecycle boundaries
- **WHEN** the renderer changes to `flutter_inappwebview`
- **THEN** widget session creation, bridge request handling, capability checks,
  diagnostics, and disposal SHALL remain owned by the extension widget layer
- **AND** workbench widgets, contribution descriptors, editor core, and
  workspace bloc state SHALL NOT expose WebView controller objects or renderer
  implementation details

#### Scenario: Fail gracefully on unsupported platforms
- **WHEN** `flutter_inappwebview` cannot initialize on the current platform or
  Linux is the active runtime for this first migration
- **THEN** the selected extension panel SHALL show or record a diagnostic that
  identifies renderer initialization failure or unsupported platform status
- **AND** the editor canvas, inspector return action, and note controls SHALL
  remain usable

### Requirement: Loopback-served extension widget assets
The extension widget layer SHALL serve prepared extension widget assets from a
session-scoped loopback origin so extension-authored module scripts and sibling
assets resolve consistently.

#### Scenario: Prepare a selected widget asset root
- **WHEN** an enabled extension panel is selected for rendering
- **THEN** the widget layer SHALL resolve the validated package-local HTML asset
  and copy only that widget asset directory into an app-owned temporary session
  directory
- **AND** the prepared runtime SHALL NOT expose the full extension package root,
  project root, arbitrary sibling directories, local credentials, or source
  control metadata through the local server
- **AND** path traversal attempts SHALL fail before reaching the filesystem

#### Scenario: Load module scripts from one local origin
- **WHEN** the prepared widget HTML references package-local assets such as
  `./main.js`, `./recorder.js`, stylesheets, or images
- **THEN** the InAppWebView renderer SHALL load them from the same prepared
  loopback origin as the HTML document
- **AND** the bridge bootstrap SHALL be available before extension-authored
  module scripts call `moduNote`
- **AND** the bootstrap SHALL expose the ModuNote API through both
  `window.moduNote` and the existing bare global `moduNote` identifier expected
  by `@modunote/extension-api`
- **AND** package-local asset load failures SHALL produce an extension
  diagnostic without exposing unrelated local absolute paths

#### Scenario: Queue startup bridge calls until the handler is ready
- **WHEN** an extension-authored module calls `moduNote.state.getSnapshot(...)`,
  `moduNote.diagnostics.log(...)`, or another supported bridge API before
  `flutterInAppWebViewPlatformReady` has fired
- **THEN** the injected bootstrap SHALL queue the bridge request without
  throwing a missing-handler error
- **AND** queued bridge requests SHALL be delivered to the host in original
  request order once the InAppWebView JavaScript handler becomes available
- **AND** each JavaScript promise SHALL resolve or reject with the host response
  correlated to its original request id

#### Scenario: Restrict local widget server access
- **WHEN** the local widget runtime serves a prepared extension panel
- **THEN** it SHALL bind only to `127.0.0.1` on a random available port
- **AND** it SHALL require an unguessable session token or path segment for
  session-scoped widget routes
- **AND** it SHALL reject host mismatches, non-GET/HEAD methods, directory
  listing requests, path traversal, and requests outside the copied widget
  asset root
- **AND** the accepted `Host` header SHALL match the bound loopback host and
  random port exactly
- **AND** rejection diagnostics SHALL identify the extension and stable policy
  reason without logging unrelated local absolute paths

#### Scenario: Dispose a widget asset runtime
- **WHEN** an extension panel is replaced, disabled, fails to initialize, or its
  workbench scope is disposed
- **THEN** the widget layer SHALL stop the corresponding local widget server or
  route
- **AND** it SHALL clean up the corresponding temporary session assets
- **AND** stale requests for that session-scoped widget origin SHALL fail closed

## MODIFIED Requirements
### Requirement: Default-deny HTML widget content policy
The system SHALL apply a default-deny content policy to extension HTML widgets
before extension-authored scripts run.

#### Scenario: Inject the first-stage content policy
- **WHEN** the renderer prepares an extension HTML document for the local widget
  runtime
- **THEN** it SHALL inject a policy equivalent to
  `default-src 'none'; script-src 'self' 'unsafe-inline'; style-src 'self'
  'unsafe-inline'; img-src 'self' data:; connect-src 'none'; frame-src 'none';
  object-src 'none'; base-uri 'none'; form-action 'none'`
- **AND** the policy SHALL be present before extension-authored module scripts
  are allowed to execute
- **AND** any host-provided bridge bootstrap SHALL remain controlled by the
  extension widget layer rather than extension-authored HTML

#### Scenario: Load package-local widget assets
- **WHEN** an enabled extension widget loads a validated package-local HTML
  asset through the prepared loopback widget origin
- **THEN** the renderer SHALL allow the HTML document, injected ModuNote bridge,
  and approved sibling package assets required for first-stage widgets
- **AND** the bridge bootstrap SHALL execute or become ready before
  extension-authored module scripts that call `moduNote`
- **AND** the renderer SHALL continue to keep direct WebView controller objects
  inside the extension widget adapter layer

#### Scenario: Block remote widget content by default
- **WHEN** extension HTML attempts to load remote scripts, frames, navigation
  targets, CSS imports, or network resources through non-widget `http` or
  `https` origins
- **THEN** the renderer SHALL block the remote content by default
- **AND** the blocked resource SHALL NOT gain access to the ModuNote bridge
- **AND** any diagnostic SHALL identify the extension and policy reason without
  logging unrelated local filesystem paths or document payloads

#### Scenario: Limit data URLs to images
- **WHEN** extension HTML uses a `data:` URL
- **THEN** the renderer SHALL allow it only for image sources covered by
  `img-src`
- **AND** `data:` scripts, frames, stylesheets, or network endpoints SHALL
  remain blocked
- **AND** the decision SHALL be covered by tests so future policy changes are
  explicit

### Requirement: Extension panels in fixed layout
The extension host SHALL render extension HTML panels through the fixed
workbench panel slot without relying on docking item lifecycle, docking tabs,
custom native extension windows, or docking-specific wrapper widgets.

#### Scenario: Render an extension panel in the fixed auxiliary slot
- **WHEN** the fixed workbench layout selects an enabled extension HTML panel
- **THEN** the workbench SHALL render it through `ExtensionPanelRenderer` and
  the extension widget layer
- **AND** the panel SHALL NOT be wrapped in a docking item, docking tab, or
  docking package widget
- **AND** the panel SHALL NOT open a separate native extension window
- **AND** the extension widget session SHALL remain scoped to the selected
  fixed panel slot and SHALL be disposed when that selected panel is replaced,
  disabled, or the workspace is disposed

#### Scenario: Avoid session churn from layout rebuilds
- **WHEN** the extension host publishes widget session state or the workspace
  rebuilds for unrelated editor UI updates
- **THEN** the fixed layout SHALL NOT create repeated extension widget sessions
  for the same still-selected panel
- **AND** session id suffixes SHALL NOT appear to increment continuously while
  the user is not intentionally opening or replacing an extension panel

#### Scenario: Keep note controls interactive with extension panels installed
- **WHEN** extension packages are installed and enabled
- **THEN** the left-side note controls and editor canvas SHALL remain clickable
  before and after an extension panel is selected
- **AND** extension HTML widgets SHALL continue to open through the embedded
  `flutter_inappwebview` renderer inside the fixed auxiliary panel

## REMOVED Requirements
### Requirement: webview_all extension HTML renderer
**Reason**: `webview_all` string-loaded HTML has proven brittle for
package-local ES module widgets and provides a weaker JavaScript bridge surface
than the `flutter_inappwebview` runtime selected for extension panels.

**Migration**: Replace the active `webview_all` adapter and dependency with the
new `flutter_inappwebview` renderer, local widget runtime, and JavaScript
handler bridge defined in this change.
