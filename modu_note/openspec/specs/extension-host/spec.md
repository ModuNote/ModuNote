# extension-host Specification

## Purpose
TBD - created by archiving change add-typescript-html-extension-host. Update Purpose after archive.
## Requirements
### Requirement: Local npm extension package contract
The system SHALL support locally side-loaded extension packages whose npm
`package.json` contains a ModuNote-specific manifest section for extension
identity, compatibility, activation events, contributions, and capabilities.

#### Scenario: Load a valid project-local extension package
- **WHEN** the extension host scans the supported project-local `extensions/`
  directory and finds a package directory containing a valid npm `package.json`
  with a `moduNote` manifest section
- **THEN** it SHALL parse the extension identity, version, display metadata,
  engine compatibility, activation events, contribution declarations, and
  capability declarations
- **AND** it SHALL expose the parsed extension through a typed host model
  rather than passing raw JSON maps through the workbench
- **AND** it SHALL leave npm install and TypeScript build steps outside normal
  app startup

#### Scenario: Resolve the supported project-local root
- **WHEN** the extension host resolves a default project-local root
- **THEN** it SHALL prefer an explicit host-provided project root when present
- **AND** automatic discovery SHALL require strong project markers such as
  `pubspec.yaml`, `lib/`, and `extensions/` together before treating an ancestor
  directory as the trusted project root
- **AND** an ancestor directory that only contains `extensions/` SHALL NOT be
  enough to become the trusted extension root
- **AND** inaccessible root directories SHALL produce a redacted diagnostic
  instead of crashing startup
- **AND** Profile and Release macOS behavior SHALL NOT depend on disabling the
  app sandbox

#### Scenario: Ignore unsupported extension roots
- **WHEN** extension packages exist outside the supported project-local
  `extensions/` directory, including user-data directories, global extension
  directories, remote package locations, path-escaped sibling directories, or
  arbitrary ancestor directories that only contain `extensions/`
- **THEN** the first-stage extension host SHALL NOT scan or activate those
  packages
- **AND** support for additional extension roots SHALL require a later proposal

#### Scenario: Reject an invalid extension package
- **WHEN** a package is missing required ModuNote manifest fields, declares an
  invalid stable identifier, references missing HTML assets, or requires an
  unsupported ModuNote engine range
- **THEN** the extension host SHALL reject that package before contribution
  registration
- **AND** it SHALL emit a typed diagnostic that identifies the package and
  rejection reason without exposing unrelated local filesystem contents
- **AND** other valid extension packages SHALL remain eligible for activation

#### Scenario: Reject mixed-case stable identifiers
- **WHEN** an extension manifest declares an extension id, contribution id,
  command id, or command capability target such as `lectureTimer.start` that
  does not match the workbench stable identifier pattern
- **THEN** the extension host SHALL reject the affected package or contribution
  before registration
- **AND** the diagnostic SHALL identify the invalid identifier field and a stable
  rejection reason suitable for tests

### Requirement: TypeScript widget authoring API
The system SHALL provide a TypeScript authoring surface for extension widgets
so extension authors can compile npm packages against a stable ModuNote bridge
contract.

#### Scenario: Compile a widget against the ModuNote API
- **WHEN** an extension author writes TypeScript widget code that imports or
  references the ModuNote extension API declarations
- **THEN** the code SHALL type-check calls for command execution, widget-owned
  command invocation handling, public event subscription, state reads, region
  capture, image handoff, approved external opening, and diagnostics
- **AND** unsupported bridge methods SHALL fail at TypeScript authoring time
  when the declarations are used
- **AND** the compiled JavaScript SHALL still be validated by the Flutter host
  at runtime before any command, event, state, capture, handoff, or external
  open access is granted

### Requirement: Host-owned extension lifecycle
The system SHALL manage extension discovery, activation, failure, and disposal
through a host-owned lifecycle that is separate from editor controller state.

#### Scenario: Activate extensions on workbench readiness
- **WHEN** the workbench reaches an activation event declared by a valid
  extension package
- **THEN** the extension host SHALL activate the package once for the current
  workbench scope
- **AND** it SHALL register declared contributions through host-owned adapters
- **AND** activation SHALL NOT store extension runtime objects inside
  `WorkspaceState`

#### Scenario: Dispose active extensions with the workspace
- **WHEN** the active workbench scope is disposed or replaced
- **THEN** the extension host SHALL dispose active extension bridge
  registrations and widget sessions for that scope
- **AND** duplicate disposal attempts SHALL be safe no-ops
- **AND** stale extension messages from disposed widgets SHALL be rejected

### Requirement: HTML widget panel hosting
The system SHALL allow enabled extensions to contribute HTML widget panels that
render inside existing workbench panel slots while keeping the concrete HTML
rendering implementation behind a host adapter boundary.

#### Scenario: Render an extension HTML panel
- **WHEN** an enabled extension contributes a panel with a validated `html`
  asset and a supported placement, and the workbench selects that panel
  descriptor for rendering
- **THEN** the workbench SHALL request the extension widget layer to render that
  HTML asset in the selected panel slot through an extension widget host
- **AND** the widget context SHALL receive only the supported ModuNote bridge
- **AND** the bridge SHALL expose host-backed command execution, approved
  snapshot reads, diagnostics, and public event delivery according to declared
  capabilities
- **AND** the widget SHALL NOT receive direct Dart controller objects, process
  handles, raw input streams, or unrestricted local file handles

#### Scenario: Handle an HTML panel load failure
- **WHEN** an extension HTML panel fails to resolve, load, or initialize its
  bridge
- **THEN** the host SHALL show or record an extension diagnostic for that panel
- **AND** the editor canvas and other active contributions SHALL remain usable
- **AND** the failed widget SHALL NOT leave a live bridge subscription or widget
  session behind

### Requirement: Dedicated extension widget layer
The system SHALL host extension-provided widgets through a dedicated extension
widget layer that is separate from ordinary workbench workspace widgets,
contribution descriptors, editor core, and concrete layout adapters.

#### Scenario: Build an extension widget through the widget layer
- **WHEN** the workbench needs to render a selected extension HTML panel
  contribution
- **THEN** it SHALL request a Flutter widget from the extension widget layer
  using host-owned extension panel metadata
- **AND** the extension widget layer SHALL resolve the owning package and panel,
  create widget session identity, construct the extension bridge, inject bridge
  JavaScript, load validated HTML assets, and report load/ready/failure
  diagnostics
- **AND** ordinary workbench workspace widgets SHALL NOT directly own extension
  widget sessions, create WebView controllers, or inject bridge JavaScript

#### Scenario: Contain concrete HTML rendering dependencies
- **WHEN** the implementation uses a WebView package or platform-specific HTML
  rendering adapter
- **THEN** direct imports of that concrete rendering dependency SHALL remain
  inside the extension widget layer implementation files
- **AND** contribution descriptors, editor core, workbench command routing,
  workspace bloc state, and ordinary workbench workspace widgets SHALL NOT
  expose WebView controller objects or concrete HTML adapter types

#### Scenario: Dispose widget sessions independently
- **WHEN** an extension panel is removed, replaced, disabled, or its workbench
  scope is disposed
- **THEN** the extension widget layer SHALL dispose the corresponding widget
  session and bridge subscriptions exactly once
- **AND** stale messages from the disposed widget session SHALL be rejected
  without affecting the active editor session

### Requirement: Capability-gated bridge protocol
The system SHALL expose a structured bridge protocol between extension widget
JavaScript and the Flutter host, and every privileged bridge call SHALL be
checked against the active extension's declared capabilities.

#### Scenario: Execute an allowed public command
- **WHEN** an active widget sends a `command.execute` bridge request for a
  public command listed in its manifest capabilities
- **THEN** the extension bridge SHALL route the request through the
  workbench-owned command path
- **AND** it SHALL return a structured success or failure response correlated
  with the original request
- **AND** accepted commands SHALL observe controller-owned editor truth rather
  than mutating private editor state directly

#### Scenario: Reject an unauthorized command
- **WHEN** an active widget sends a `command.execute` bridge request for a
  command not listed in its manifest capabilities
- **THEN** the extension bridge SHALL return a structured permission error
- **AND** the command SHALL NOT be routed to the editor controller or
  workspace bloc
- **AND** the previous editor and shell state SHALL remain unchanged

#### Scenario: Validate a state snapshot request
- **WHEN** an active widget sends a `state.getSnapshot` bridge request
- **THEN** the extension bridge SHALL verify that the requested snapshot surface
  is listed in the extension manifest capabilities
- **AND** each requested field SHALL be part of the host-approved snapshot
  allowlist for the current milestone
- **AND** unauthorized or unsupported fields SHALL be rejected without exposing
  partial unauthorized data

### Requirement: Extension commands declare an execution owner
The system SHALL require extension-contributed commands to declare whether they
are handled by the host, the owning widget, or a reserved future background
extension runtime.

#### Scenario: Route a host-owned extension command
- **WHEN** an extension command declares `handler: "host"`
- **THEN** its command id SHALL map to an existing public host command route
- **AND** the bridge SHALL enforce declared command capabilities before routing
  the command through the workbench/session command path
- **AND** commands without a public host route SHALL be rejected before they
  appear executable

#### Scenario: Dispatch a widget-owned extension command
- **WHEN** an extension command declares `handler: "widget"` and the command is
  invoked through the workbench or bridge
- **THEN** the host SHALL deliver a command invocation message to the owning
  active widget session
- **AND** the command SHALL fail with a structured error when no widget session
  is active for that extension
- **AND** the widget-owned command SHALL NOT be routed directly to the editor
  controller

#### Scenario: Reject unsupported background commands
- **WHEN** an extension command declares `handler: "background"` in the
  first-stage extension host
- **THEN** the host SHALL reject the command as unsupported for this milestone
- **AND** the extension SHALL NOT appear to provide an executable background
  command until a later proposal defines that runtime

### Requirement: Public editor event subscriptions for widgets
The system SHALL let extension widgets subscribe to public editor events through
the bridge while keeping raw traces and internal signals unavailable by
default.

#### Scenario: Subscribe to an allowed public event
- **WHEN** an active widget requests subscription to a public event listed in
  its manifest capabilities
- **THEN** the extension bridge SHALL attach a filtered subscription to the
  active editor event runtime public stream
- **AND** matching events SHALL be delivered to the widget with serializable
  event data
- **AND** the widget SHALL be able to unsubscribe without affecting other
  runtime subscribers

#### Scenario: Reject raw or internal event access
- **WHEN** an extension widget requests raw pointer traces, internal signals, or
  a public event not listed in its manifest capabilities
- **THEN** the extension bridge SHALL reject the request with a structured
  permission or unsupported-channel error
- **AND** no raw or internal event subscription SHALL be created

### Requirement: Capability-gated lightweight state snapshots
The system SHALL provide a small read-only state snapshot bridge API for
extension widgets and SHALL gate each snapshot surface by manifest capability.

#### Scenario: Read an allowed editor snapshot
- **WHEN** an active widget requests `state.getSnapshot` for fields allowed by
  its manifest capabilities
- **THEN** the bridge SHALL return only host-approved serializable fields such
  as document id, active page id, document revision, active tool, undo
  availability, and redo availability
- **AND** the response SHALL omit raw strokes, raw pointer traces, private
  controller objects, local filesystem paths, and whole-document payloads

#### Scenario: Reject unauthorized state fields
- **WHEN** a widget requests a snapshot field not covered by its manifest
  capabilities or not supported by the first-stage host
- **THEN** the bridge SHALL return a structured permission or unsupported-field
  error
- **AND** the request SHALL NOT expose partial unauthorized data

### Requirement: Extension diagnostics and fault isolation
The system SHALL isolate extension failures from editor mutation and provide
diagnostics that identify the affected extension without leaking sensitive
local data by default.

#### Scenario: Record an extension bridge failure
- **WHEN** a bridge message is malformed, unsupported, stale, or throws during
  handling
- **THEN** the extension host SHALL record a diagnostic associated with the
  extension id and message type
- **AND** the diagnostic SHALL avoid dumping full local paths, document
  payloads, or stable event identifiers by default
- **AND** the editor session SHALL remain authoritative and usable

### Requirement: Authoritative extension host state
The system SHALL expose one host-owned extension state boundary for project
discovery, diagnostics, enablement, contribution eligibility, and widget session
lifecycle within a workbench scope.

#### Scenario: Populate the manager from real host discovery
- **WHEN** the app or library workspace enters a workbench scope
- **THEN** the extension manager SHALL receive extension discovery state from
  the host-owned extension state boundary
- **AND** valid project-local extensions SHALL be visible in the manager
  without each screen manually constructing an empty default result
- **AND** rejected extension packages SHALL appear as redacted diagnostics
  rather than being silently hidden

#### Scenario: Refresh project-local extensions
- **WHEN** the host refreshes the project-local `extensions/` directory
- **THEN** it SHALL update discovered packages, rejected-package diagnostics,
  and contribution eligibility from one consistent state snapshot
- **AND** packages outside the supported project-local root SHALL remain
  ignored for this milestone
- **AND** existing editor controller state SHALL NOT be stored inside the
  extension host state

### Requirement: Authoritative extension enablement
The system SHALL treat extension enablement as host-owned behavior that affects
contribution registration, widget sessions, and bridge command eligibility.

#### Scenario: Persist extension enablement across restart
- **WHEN** a user enables or disables a discovered extension from the manager
  panel
- **THEN** the extension host SHALL persist the enablement decision through a
  narrow host-owned enablement store
- **AND** the same decision SHALL be restored after extension host controller
  recreation or app restart
- **AND** the persistence layer SHALL store stable extension ids and SHALL NOT
  store extension HTML, document payloads, bridge messages, local absolute
  paths, or credentials

#### Scenario: Persist enablement outside tracked source files
- **WHEN** the enablement store writes local runtime state
- **THEN** it SHALL use an app-owned state location or a project-local path that
  is explicitly ignored by source control
- **AND** generated enablement files SHALL NOT be treated as source artifacts for
  commits or OpenSpec archives
- **AND** the persisted payload SHALL contain only schema version metadata and
  stable extension ids needed to restore enablement

#### Scenario: Preserve enablement during discovery refresh
- **WHEN** the extension host refreshes the project-local `extensions/`
  directory
- **THEN** previously disabled extension ids that are still discovered SHALL
  remain disabled
- **AND** newly discovered valid extensions SHALL use the host default
  enablement policy
- **AND** removed extension ids SHALL NOT leave active widget sessions or
  executable contributions behind

#### Scenario: Disable an active extension
- **WHEN** a user disables an extension from the manager panel
- **THEN** the extension host SHALL mark that extension disabled in host state
- **AND** the workbench SHALL exclude that extension's panel and command
  contributions from active contribution surfaces
- **AND** any active widget sessions owned by the extension SHALL be disposed
  exactly once
- **AND** future bridge messages from disposed widgets SHALL be rejected with a
  structured disabled or stale-session error

#### Scenario: Re-enable a discovered extension
- **WHEN** a user re-enables a valid discovered extension
- **THEN** the extension host SHALL make that extension eligible for activation
  and contribution adaptation again
- **AND** the workbench SHALL register its valid contributions through the same
  descriptor validation path used by first-party contributions
- **AND** previously recorded diagnostics for unrelated rejected packages SHALL
  remain visible

#### Scenario: Reject disabled extension commands
- **WHEN** a command or bridge request targets an extension that is currently
  disabled
- **THEN** the extension host SHALL reject the request before routing it to the
  editor controller, workspace bloc, or widget session
- **AND** the response SHALL be structured and correlated with the original
  request when possible
- **AND** the rejection SHALL produce a redacted diagnostic suitable for tests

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

### Requirement: Fail-closed WebView bridge parsing
The system SHALL parse JavaScript-channel bridge messages through a
fault-tolerant validation boundary before calling the privileged extension
bridge.

#### Scenario: Reject malformed bridge JSON
- **WHEN** extension JavaScript posts malformed JSON, an array, a primitive, or
  any non-object message to the host bridge channel
- **THEN** the WebView adapter SHALL NOT throw an unhandled async error
- **AND** it SHALL record a redacted malformed-message diagnostic
- **AND** the active editor session and other extension sessions SHALL remain
  usable

#### Scenario: Reject incomplete bridge envelopes
- **WHEN** extension JavaScript posts a bridge envelope missing `requestId`,
  `extensionId`, `type`, or a valid object payload
- **THEN** the WebView adapter SHALL reject the message before invoking
  privileged bridge handlers
- **AND** it SHALL reject the JavaScript promise when a request id is available
- **AND** it SHALL record a diagnostic when a structured response cannot be
  correlated

#### Scenario: Reject wrong-extension bridge traffic
- **WHEN** a widget posts a bridge envelope for an extension id other than the
  active widget session's owning extension
- **THEN** the host SHALL reject the request before command routing, event
  subscription, state snapshot reads, or diagnostic attribution
- **AND** the response SHALL identify a stable wrong-extension error without
  exposing private host state

### Requirement: Extension panel bridge host context
The system SHALL provide a narrow host context for rendered extension panels so
bridge requests can use approved workbench behavior without direct access to
workspace internals.

#### Scenario: Read an approved workspace snapshot from a rendered panel
- **WHEN** a rendered extension panel requests `state.getSnapshot` for approved
  fields and has the required capability
- **THEN** the extension bridge SHALL return only the supported serializable
  workspace snapshot fields
- **AND** the response SHALL omit raw strokes, raw pointer traces, private
  controller objects, local filesystem paths, and whole-document payloads

#### Scenario: Execute a permitted public host command from a rendered panel
- **WHEN** a rendered extension panel requests `command.execute` for a public
  command declared in its capabilities
- **THEN** the extension bridge SHALL route the command through workbench-owned
  command routing
- **AND** unsupported or unauthorized commands SHALL fail with structured
  bridge errors
- **AND** the extension SHALL NOT mutate editor state directly

#### Scenario: Record diagnostics from a rendered panel
- **WHEN** a rendered extension panel sends a diagnostic bridge message
- **THEN** the host SHALL record a redacted diagnostic associated with the
  owning extension and panel
- **AND** the diagnostic SHALL avoid dumping local paths, document payloads, or
  raw event data

### Requirement: Click-to-enable disabled extensions
The extension host SHALL let users re-enable a disabled discovered extension
from the inspector extension list without reintroducing toggle controls.

#### Scenario: Click a disabled extension row
- **WHEN** the inspector extension list shows a disabled discovered extension
- **THEN** clicking that disabled extension row SHALL request enablement for the
  extension through the host controller
- **AND** the click SHALL NOT select or render an extension widget panel in the
  same interaction
- **AND** no widget session SHALL be created until an enabled panel row is
  selected after the contribution catalog refreshes

#### Scenario: Enablement is pending
- **WHEN** a disabled extension row has already requested enablement and the
  enablement update has not completed
- **THEN** the extension list SHALL prevent duplicate enablement requests for
  that extension
- **AND** the row SHALL remain unavailable for widget selection until the
  refreshed contribution catalog marks it enabled
- **AND** no widget session SHALL be created while enablement is pending

#### Scenario: Enablement cannot be persisted
- **WHEN** clicking a disabled extension row cannot persist the enabled state
- **THEN** the extension SHALL remain disabled in the inspector list
- **AND** the host SHALL show or record a diagnostic for the enablement failure
- **AND** no widget session SHALL be created by the failed enablement attempt

#### Scenario: Refresh enabled contributions
- **WHEN** a disabled extension is enabled from the inspector list
- **THEN** the extension host SHALL refresh enablement state
- **AND** enabled extension panel contributions SHALL become eligible for the
  existing inspector panel selector
- **AND** extension diagnostics and unrelated installed extensions SHALL remain
  visible

### Requirement: Inspector extension panel selector
The extension host SHALL expose enabled extension HTML panel contributions to
the inspector so users can open a widget panel from the fixed auxiliary slot.

#### Scenario: Select an enabled extension panel
- **WHEN** the inspector extension list shows an enabled extension with a
  validated HTML panel contribution
- **THEN** the user SHALL be able to click the panel row to select it
- **AND** the workbench SHALL render that panel through `ExtensionPanelRenderer`
  and the existing extension widget layer
- **AND** the selection SHALL NOT create a second HTML rendering path outside
  the extension widget layer

#### Scenario: Do not open disabled extensions
- **WHEN** an extension is discovered but disabled
- **THEN** the inspector list MAY show its disabled status
- **AND** clicking it SHALL NOT select or render an extension widget panel
- **AND** no widget session SHALL be created for the disabled extension

#### Scenario: Return to extension list
- **WHEN** an extension widget panel is selected from the inspector
- **THEN** the selected panel view SHALL provide a user action that returns the
  auxiliary slot to the inspector extension list
- **AND** the selected widget session SHALL be disposed according to the
  extension widget layer lifecycle when the panel is replaced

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

### Requirement: Capability-Gated Region Screenshot Capture Bridge
The extension host SHALL provide a capability-gated bridge API that lets an
authorized extension widget request one user-selected editor region screenshot.

#### Scenario: Request an authorized editor region screenshot
- **WHEN** an active extension widget sends a
  `capture.requestRegionScreenshot` bridge request and its manifest declares
  `capture:request:editor.region`
- **THEN** the bridge SHALL ask the host workbench to start the editor region
  screenshot selection flow
- **AND** after the user completes selection it SHALL return a structured
  success response containing PNG capture metadata and a serializable image
  payload or image payload reference
- **AND** the response SHALL be correlated with the original bridge request
- **AND** the response SHALL omit raw strokes, raw pointer traces, direct Dart
  controller objects, full note payloads, local filesystem paths, and
  credentials

#### Scenario: Reject unauthorized screenshot capture
- **WHEN** an extension widget sends a `capture.requestRegionScreenshot`
  request without the `capture:request:editor.region` capability
- **THEN** the bridge SHALL return a structured permission error
- **AND** it SHALL NOT start the editor selection overlay
- **AND** it SHALL NOT expose any image bytes or editor metadata

#### Scenario: Handle capture cancellation and failures
- **WHEN** screenshot selection is cancelled, the selected region is empty, the
  editor surface is unavailable, image encoding fails, or the host size limit
  is exceeded
- **THEN** the bridge SHALL return a structured failure response correlated with
  the original request
- **AND** the diagnostic SHALL identify the extension and stable failure reason
  without logging image payloads or local document contents
- **AND** the extension widget session, editor session, and other workbench
  contributions SHALL remain usable

### Requirement: Safe External AI Web Handoff
The extension host SHALL provide narrow, capability-gated helpers for
user-mediated handoff of captured screenshots to external AI web pages without
embedding remote pages in the trusted extension bridge context.

#### Scenario: Open Gemini web from an authorized extension
- **WHEN** an extension widget requests to open `https://gemini.google.com/`
  or another host-approved Gemini web URL and declares the matching external
  open capability
- **THEN** the host SHALL open the URL outside the trusted extension bridge
  context or in an untrusted surface without ModuNote bridge access
- **AND** the remote page SHALL NOT receive direct access to `moduNote`,
  extension session ids, local file handles, or captured image data unless the
  user explicitly transfers it
- **AND** unsupported or undeclared external URLs SHALL be rejected with a
  structured permission error

#### Scenario: Prepare a captured image for user-mediated upload
- **WHEN** an authorized extension asks the host to prepare a captured PNG for
  Gemini web upload or paste
- **THEN** the host SHALL resolve the image from a capture id issued by the same
  active bridge session
- **AND** it SHALL reject unknown, stale, malformed, or extension-fabricated
  capture ids without decoding extension-supplied image bytes
- **AND** it SHALL provide only an explicit user-mediated transfer mechanism
  such as native image clipboard write, temporary download, save prompt, or a
  clearly reported data URL fallback covered by declared capabilities
- **AND** the host SHALL NOT attempt to inject the image into a remote web
  page's file input by default
- **AND** the transfer response SHALL identify whether the handoff used a native
  image clipboard or a fallback that may require manual upload
- **AND** the transfer result SHALL avoid logging image bytes, local paths, or
  document contents in diagnostics

#### Scenario: Preserve default-deny remote content policy
- **WHEN** an extension HTML panel uses the screenshot capture API for an AI
  handoff workflow
- **THEN** the panel's trusted WebView SHALL continue to block remote scripts,
  frames, navigation targets, and network resources by default
- **AND** opening Gemini web SHALL happen through the external handoff surface
  rather than by loading Gemini inside the trusted extension panel
- **AND** the ModuNote bridge SHALL remain available only to package-local
  extension HTML assets that passed host validation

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

### Requirement: User-Installed Extension Package Archives
The extension host SHALL support explicit user-installed extension packages
from a prebuilt archive format without requiring repository access, npm, or
arbitrary filesystem scanning on the target device.

#### Scenario: Import a valid extension archive
- **WHEN** the user selects a supported ModuNote extension archive through a
  platform-approved import surface
- **THEN** the app SHALL stage the archive in an app-owned temporary location
  before modifying installed extension state
- **AND** it SHALL validate the package manifest, extension identity, engine
  compatibility, widget assets, capabilities, archive layout, and size limits
  before installation
- **AND** it SHALL install the package into app-owned extension storage only
  after the user confirms the extension identity, version, source, and requested
  capabilities
- **AND** discovery SHALL expose the installed package through the same typed
  manifest, contribution, capability, enablement, diagnostic, and widget asset
  model used by bundled and project-local packages

#### Scenario: Report archive staging failures
- **WHEN** the platform picker returns a selected archive but the archive cannot
  be copied from a platform path, byte payload, or read stream into app-owned
  staging
- **THEN** the extension manager SHALL treat the import as a failed import rather
  than user cancellation
- **AND** it SHALL surface a structured, redacted user-visible error for the
  staging or copy failure
- **AND** it SHALL NOT throw an unhandled asynchronous exception from the import
  action
- **AND** installed extension state, active widget sessions, and enablement state
  SHALL remain unchanged

#### Scenario: Reject unsafe archive contents
- **WHEN** an imported archive contains absolute paths, parent-directory path
  traversal segments before or after normalization, duplicate normalized
  entries, symlinks, device files, unsupported compression, missing
  `package.json`, missing widget HTML, oversized entries, or unsupported package
  metadata
- **THEN** installation SHALL fail before any installed extension state is
  changed
- **AND** the app SHALL remove staging artifacts it created
- **AND** the diagnostic SHALL identify the affected package or archive reason
  without exposing unrelated local filesystem paths or document contents

#### Scenario: Keep mobile import prebuilt
- **WHEN** a user imports an extension package on iPadOS, iOS, Android, or
  another non-development runtime
- **THEN** the app SHALL NOT run `npm install`, package scripts, TypeScript
  compilation, Node.js, Python, native build steps, or platform plugin code on
  the target device
- **AND** imported packages SHALL be limited to validated manifest data and
  static widget assets consumed by the extension widget layer

### Requirement: Installed Extension Storage And Recovery
The system SHALL store user-installed extensions in app-owned storage with an
atomic install index so failed imports, updates, or deletes do not corrupt
existing extension state.

#### Scenario: Persist installed extension metadata
- **WHEN** an extension archive is installed successfully
- **THEN** the system SHALL write a recoverable installed-extension index with
  schema version, extension id, package version, install id, content digest,
  source filename, installed timestamp, and package asset root
- **AND** the system SHALL keep a last-known-good app-owned backup for the latest
  successfully written index after the write succeeds
- **AND** the index SHALL NOT store raw HTML contents, bridge messages, document
  payloads, local user file paths outside app storage, credentials, or image
  captures
- **AND** app restart discovery SHALL reconstruct installed packages from the
  index and app-owned package assets

#### Scenario: Recover from a failed install or update
- **WHEN** archive staging, validation, extraction, index writing, or discovery
  refresh fails during install or update
- **THEN** the previously installed packages and enablement decisions SHALL
  remain usable
- **AND** partially staged or partially extracted package data SHALL NOT become
  eligible for contribution registration
- **AND** if package extraction has already moved data into the final package
  directory before a later failure, the host SHALL remove that newly extracted
  package directory before returning failure
- **AND** a failed index write SHALL preserve or recover the last valid index
  through an app-owned backup before installed packages are hidden from
  discovery
- **AND** the host SHALL surface a redacted diagnostic for the failed operation

#### Scenario: Recover from a corrupt primary install index
- **WHEN** the primary installed-extension index becomes unreadable after at
  least one successful index write
- **THEN** discovery SHALL recover from the last-known-good app-owned backup
  without requiring manually created backup files
- **AND** recovered packages SHALL remain eligible according to normal source
  precedence and reserved-id rules
- **AND** the host SHALL surface a redacted recovery diagnostic

#### Scenario: Uninstall an installed extension
- **WHEN** the user confirms uninstall for a user-installed extension
- **THEN** the system SHALL remove that installed package from the install index
  and installed package storage
- **AND** the extension host SHALL dispose active widget sessions owned by that
  extension exactly once
- **AND** the workbench SHALL remove that extension's installed contributions
  without removing bundled packages or unrelated installed packages

### Requirement: Installed Extension Source Precedence
The extension host SHALL resolve installed, bundled, and project-local package
sources deterministically before registering contributions or widget sessions.

#### Scenario: Reject installed packages that spoof bundled extensions
- **WHEN** a user-installed package declares an extension id reserved by a
  bundled first-party package or another host-reserved extension id
- **THEN** the installed package SHALL be rejected or kept in a non-eligible
  diagnostic state
- **AND** the bundled package SHALL remain the selected package for that
  extension id
- **AND** the installed package SHALL NOT register panels, commands, widget
  sessions, capabilities, or enablement mutations

#### Scenario: Select a non-conflicting installed package
- **WHEN** a valid installed package declares an extension id that does not
  conflict with bundled first-party, host-reserved, or selected project-local
  packages
- **THEN** the installed package SHALL be eligible for enablement and
  contribution registration
- **AND** its HTML panels SHALL render through the existing extension widget
  layer rather than a separate installed-extension renderer
- **AND** enablement SHALL remain keyed by stable extension id instead of
  install path, source filename, or archive digest

#### Scenario: Resolve duplicate installed packages
- **WHEN** app-owned installed extension storage contains multiple valid
  installed packages for the same extension id
- **THEN** the host SHALL select one package deterministically according to the
  confirmed installed package version and install metadata
- **AND** non-selected installed packages SHALL be shadowed before contribution
  registration
- **AND** the host SHALL record a redacted diagnostic that identifies selected
  and shadowed source kinds without exposing unrelated local paths

### Requirement: Installed Extension Version Policy
The extension importer SHALL apply one deterministic version policy to install,
update, downgrade, replacement, and duplicate package selection decisions.

#### Scenario: Reject invalid package versions
- **WHEN** an imported package declares a `package.json` version that is not
  strict SemVer 2.0.0
- **THEN** the importer SHALL reject the package before installation
- **AND** the diagnostic SHALL identify the package version field and stable
  rejection reason without exposing unrelated archive or filesystem paths

#### Scenario: Reject installed extension downgrades
- **WHEN** the user imports a package with the same extension id as an installed
  package and a SemVer precedence lower than the installed package version
- **THEN** the importer SHALL reject the package as a downgrade
- **AND** the previously installed package, enablement state, contributions, and
  active widget sessions SHALL remain unchanged

#### Scenario: Confirm same-version replacement
- **WHEN** the user imports a package with the same extension id and the same
  SemVer precedence as an installed package but a different content digest
- **THEN** the extension manager SHALL require explicit replacement
  confirmation before installing the new package
- **AND** build metadata differences such as `1.0.0+2` versus `1.0.0+1` SHALL
  NOT by themselves make either package a newer version
- **AND** rejecting the replacement SHALL preserve the previous package and
  enablement state

#### Scenario: Select duplicate installed versions deterministically
- **WHEN** installed extension storage contains multiple otherwise valid
  packages for the same extension id
- **THEN** the host SHALL prefer the package with the highest SemVer precedence
- **AND** if SemVer precedence is equal, it SHALL prefer the most recent
  confirmed install timestamp
- **AND** if install timestamps are equal, it SHALL break ties by stable install
  id ordering
- **AND** shadowed packages SHALL NOT register contributions, sessions,
  capabilities, or enablement mutations

### Requirement: Reserved Extension Identity Registry
The system SHALL derive reserved extension identities from bundled first-party
extension metadata so installed package validation cannot drift from packaged
app resources.

#### Scenario: Derive reserved identities from bundled packages
- **WHEN** the host or verification tooling needs the reserved extension id set
- **THEN** it SHALL derive the set from bundled extension index entries and
  bundled package manifests
- **AND** runtime discovery, package verification tooling, and installed package
  validation SHALL use the same reserved-id resolver
- **AND** a checked-in fallback reserved-id list, if one exists, SHALL be
  verified against bundled package metadata by the standard verification gate

#### Scenario: Reject imported package with a reserved identity
- **WHEN** an imported package declares an extension id in the reserved
  first-party or host-reserved identity set
- **THEN** the importer SHALL reject the package before installation
- **AND** the bundled package SHALL remain the only eligible package for that
  extension id
- **AND** the rejected package SHALL NOT mutate enablement state, contribution
  registration, widget sessions, or capability grants

#### Scenario: App update reserves an already installed identity
- **WHEN** an app update introduces a bundled first-party package whose extension
  id matches an already installed user package
- **THEN** the installed package SHALL become non-eligible and produce a
  redacted diagnostic
- **AND** the bundled package SHALL be selected for that extension id
- **AND** existing installed package files MAY remain in app-owned storage for
  user review or uninstall, but SHALL NOT register contributions or sessions

### Requirement: User-Approved Install, Update, And Capability Review
The extension manager SHALL require explicit user approval before an imported
extension package becomes installed, updated, or enabled with new capabilities.

#### Scenario: Confirm a new extension install
- **WHEN** a valid imported package is ready to install
- **THEN** the extension manager SHALL show the extension display name,
  extension id, package version, source filename, and requested capabilities
  before committing the install
- **AND** cancelling the confirmation SHALL leave installed extension state
  unchanged
- **AND** confirming the install SHALL refresh discovery and show the installed
  extension in the manager

#### Scenario: Confirm an installed extension update
- **WHEN** the user imports a package with the same installed extension id and a
  newer package version or changed requested capabilities
- **THEN** the extension manager SHALL show an update confirmation that
  identifies version changes and capability changes
- **AND** the confirmation SHALL distinguish first install, newer-version
  update, and same-version replacement decisions
- **AND** newly requested capabilities SHALL NOT become usable until the user
  confirms the update
- **AND** rejecting the update SHALL preserve the previously installed package
  and enablement state

#### Scenario: Reject unsafe replacement attempts
- **WHEN** an imported package attempts to change the extension id of an
  existing install, downgrade a package version, replace a bundled first-party
  package, or bypass capability review
- **THEN** the app SHALL reject the install or update with a structured
  diagnostic
- **AND** active widget sessions and existing contribution state SHALL remain
  consistent

### Requirement: Installed Extension Widget Sandbox
Installed extension widgets SHALL use the same bridge, content policy, asset
loading restrictions, and failure isolation as bundled and project-local HTML
widgets.

#### Scenario: Render an installed HTML panel
- **WHEN** an enabled installed extension contributes a validated HTML panel and
  the workbench selects that panel
- **THEN** the extension widget layer SHALL load only assets under that
  installed package's validated asset root
- **AND** it SHALL inject the ModuNote bridge before extension-owned scripts run
- **AND** it SHALL enforce the extension widget content security policy,
  navigation allowlist, and manifest capability checks
- **AND** the widget SHALL NOT receive direct Dart controller objects, process
  handles, raw local paths, unrestricted network access, or arbitrary files from
  outside the installed package

#### Scenario: Isolate installed widget failures
- **WHEN** an installed widget asset is missing, malformed, blocked by the
  renderer, removed during uninstall, or fails bridge initialization
- **THEN** the host SHALL show or record a structured diagnostic for that
  extension panel
- **AND** other bundled, project-local, installed extension packages, first-party
  workbench panels, and the editor canvas SHALL remain usable
- **AND** the failed widget SHALL NOT leave an active bridge subscription,
  loopback server, temporary extracted asset, or widget session behind

### Requirement: Installed Extension Platform Support
The system SHALL document and enforce platform support for installed extension
import, package storage, HTML widget rendering, external handoff, image
clipboard handoff, and process-backed runtime execution.

#### Scenario: Import installed extensions on mobile
- **WHEN** the app runs on iPadOS, iOS, or Android and the platform import
  surface is available
- **THEN** the extension manager SHALL expose an import action for supported
  extension archives
- **AND** imported packages SHALL be copied from a platform path, stream, or
  byte payload into app-owned storage rather than read repeatedly from the
  original user-selected file location
- **AND** unsupported picker, permission, or file-type failures SHALL return a
  structured unavailable or rejected result instead of silently succeeding

#### Scenario: Hide unsupported install surfaces
- **WHEN** the app runs on a platform where extension archive import or
  installed package storage is not supported
- **THEN** the extension manager SHALL hide the install surface or return a
  structured unavailable state
- **AND** documentation SHALL state whether installed extensions are supported,
  supported with limitations, or unsupported on that platform
- **AND** unsupported platforms SHALL NOT appear to have installed an extension
  that cannot be discovered or rendered

### Requirement: Typed widget-owned command invocation API
The system SHALL expose widget-owned extension command invocations to
TypeScript HTML widgets through a typed ModuNote API instead of requiring
widgets to listen to raw DOM host-message events.

#### Scenario: Receive a widget-owned command invocation
- **WHEN** an active extension widget registers a command invocation handler
  through the ModuNote TypeScript API
- **AND** the workbench invokes a command declared by that extension with
  `handler: "widget"`
- **THEN** the host SHALL deliver the invocation to the owning active widget
  session
- **AND** the widget API SHALL call the registered handler with the command id
  and structured arguments
- **AND** the handler registration SHALL be disposable without affecting other
  bridge subscriptions

#### Scenario: Ignore unrelated host messages
- **WHEN** a widget receives a host message that is not a widget-owned command
  invocation
- **THEN** the typed command invocation API SHALL ignore that message
- **AND** existing public event delivery and bridge request correlation SHALL
  continue to work

#### Scenario: Surface widget command handler failures
- **WHEN** a widget-owned command invocation is delivered to an active widget
  session
- **AND** no widget command handler is registered, or the registered handler
  throws or rejects
- **THEN** the widget API SHALL record a redacted diagnostic through the
  supported diagnostic bridge
- **AND** the failure SHALL NOT crash the widget bridge or break future command
  invocations
- **AND** the original host invocation MAY remain a delivery-level accepted
  result because the first-stage protocol does not require widget command
  acknowledgements

### Requirement: Handler-aware extension command invocation
The system SHALL route extension-contributed commands according to their
declared execution owner before any editor or widget side effect occurs.

#### Scenario: Invoke a widget-owned command with an active session
- **WHEN** the user invokes a workbench command contribution whose manifest
  command declares `handler: "widget"`
- **AND** the owning extension is enabled and has an active widget session
- **THEN** the host SHALL deliver a `command.invoke` message to that session
- **AND** it SHALL return a structured accepted result to the command invoker
- **AND** it SHALL NOT route the command directly to the editor controller or
  workspace bloc

#### Scenario: Reject a widget-owned command without an active session
- **WHEN** the user invokes a widget-owned extension command while no owning
  widget session is active
- **THEN** the host SHALL reject the invocation with a stable
  `extension-widget-session-unavailable` reason
- **AND** it SHALL record a redacted extension diagnostic
- **AND** the editor and shell state SHALL remain unchanged

#### Scenario: Reject a disabled extension command
- **WHEN** an extension command contribution is invoked after the owning
  extension has been disabled
- **THEN** the host SHALL reject the invocation with a stable
  `extension-disabled` reason
- **AND** it SHALL NOT deliver a widget message or execute a host command

#### Scenario: Reject unsupported background command handlers
- **WHEN** an extension command declares `handler: "background"`
- **THEN** the host SHALL reject the contribution or invocation as
  `unsupported-command-handler`
- **AND** it SHALL NOT expose the command as executable in the first-stage host

### Requirement: Platform-Aware Extension Package Sources
The extension host SHALL discover extension packages through platform-aware
package sources instead of assuming every package lives in the development
repository `extensions/` directory.

#### Scenario: Discover bundled first-party extensions on mobile
- **WHEN** the app runs on iPadOS, iOS, Android, or another platform where the
  development repository is not available at runtime
- **THEN** the extension host SHALL load eligible first-party extension
  manifests and widget assets from app-bundled resources
- **AND** the discovered packages SHALL expose the same typed manifest,
  contribution, and capability model used by project-local packages
- **AND** discovery SHALL NOT require scanning a developer project root,
  invoking npm, or reading arbitrary user file-system locations

#### Scenario: Preserve project-local extension discovery on desktop
- **WHEN** the app runs in a supported desktop development environment with an
  approved project-local extension source
- **THEN** the extension host MAY discover valid packages from the
  project-local `extensions/` directory
- **AND** the existing manifest validation and diagnostic behavior SHALL still
  apply
- **AND** project-local discovery SHALL remain separate from bundled asset
  discovery so one source can be disabled without corrupting the other

#### Scenario: Report unsupported extension sources
- **WHEN** a platform does not support side-loaded or project-local extension
  roots
- **THEN** the extension host SHALL skip those roots without crashing startup
- **AND** user-visible or diagnostic state SHALL distinguish "no extensions
  bundled" from "source unsupported on this platform"

### Requirement: Deterministic Extension Source Precedence
The extension host SHALL resolve duplicate extension ids across active package
sources deterministically before contributions, sessions, or capabilities are
registered.

#### Scenario: Prefer project-local packages during desktop debug development
- **WHEN** a desktop debug build discovers the same extension id from both a
  project-local package source and a bundled package source
- **THEN** the project-local package SHALL be selected for that extension id
- **AND** the bundled package SHALL be shadowed for that extension id
- **AND** the shadowed package SHALL NOT register panels, commands, widget
  sessions, or capabilities
- **AND** the host SHALL record a redacted `duplicate-extension-shadowed`
  diagnostic that identifies the selected source kind and shadowed source kind
  without exposing unrelated local paths

#### Scenario: Prefer bundled packages in profile and release builds
- **WHEN** a profile or release build discovers the same extension id from
  multiple package sources
- **THEN** the bundled package SHALL be selected when available
- **AND** non-selected packages SHALL be shadowed for that extension id
- **AND** shadowed packages SHALL NOT contribute panels, commands, widget
  sessions, capabilities, or enablement state mutations
- **AND** first-party profile and release behavior SHALL remain reproducible
  from bundled app resources

#### Scenario: Keep enablement keyed by extension identity
- **WHEN** the selected package source for an extension id changes between
  project-local and bundled discovery
- **THEN** extension enablement state SHALL remain keyed by stable extension id
- **AND** source precedence SHALL NOT create duplicate enablement entries for
  the same extension id

### Requirement: Async Extension Discovery Lifecycle
The extension host SHALL apply asynchronous package discovery results only when
they still belong to the latest active refresh generation.

#### Scenario: Ignore stale discovery results
- **WHEN** a second extension discovery refresh starts before the first refresh
  completes
- **AND** the first refresh completes after the second refresh has started
- **THEN** the extension host SHALL ignore the first refresh result
- **AND** it SHALL NOT replace newer extension state, contribution diagnostics,
  enablement filtering, or widget session disposal decisions with stale data

#### Scenario: Avoid state updates after disposal
- **WHEN** an extension discovery refresh completes after the host controller is
  disposed
- **THEN** the host SHALL discard the discovery result
- **AND** it SHALL NOT notify listeners, create widget sessions, dispose active
  sessions, or record runtime diagnostics after disposal

#### Scenario: Surface discovery loading and failure state
- **WHEN** asynchronous package discovery is in progress or fails
- **THEN** the host state SHALL expose enough structured status for the
  workbench to distinguish loading, ready, and failed discovery
- **AND** discovery failures SHALL produce redacted diagnostics without
  crashing app startup

### Requirement: Bundled HTML Widget Asset Hosting
The extension widget layer SHALL render bundled extension HTML panels through a
mobile-safe asset loading strategy while preserving the existing bridge and
sandbox boundaries.

#### Scenario: Render a bundled HTML panel
- **WHEN** an enabled bundled extension contributes a validated HTML panel and
  the workbench selects that panel
- **THEN** the extension widget layer SHALL load the panel through a renderer
  path that does not depend on repository file paths
- **AND** it SHALL inject the ModuNote bridge before extension-owned scripts run
- **AND** it SHALL enforce the extension widget content security policy,
  navigation allowlist, and manifest capability checks
- **AND** the widget SHALL NOT receive direct Dart controller objects, process
  handles, raw local paths, or unrestricted network access

#### Scenario: Isolate bundled widget load failures
- **WHEN** a bundled widget asset is missing, malformed, blocked by the renderer,
  or fails bridge initialization
- **THEN** the host SHALL show or record a structured diagnostic for that
  extension panel
- **AND** other extension packages, first-party workbench panels, and the editor
  canvas SHALL remain usable
- **AND** the failed widget SHALL NOT leave an active bridge subscription,
  loopback server, or widget session behind

### Requirement: Platform External Handoff
The extension bridge SHALL open approved external targets through a
platform-supported URL opening service instead of desktop-only process
commands.

#### Scenario: Open an approved Gemini web target on mobile
- **WHEN** an active extension with `external:open:gemini.web` asks the host to
  open `https://gemini.google.com`
- **AND** the current platform has a supported URL opening surface
- **THEN** the bridge SHALL ask the platform URL opener to launch that URL
  outside the trusted extension panel
- **AND** it SHALL return a structured result indicating whether the open
  request was accepted
- **AND** the extension panel SHALL NOT navigate itself to Gemini web

#### Scenario: Reject unsupported or unapproved external URLs
- **WHEN** an extension asks to open a URL whose scheme, host, or target is not
  approved by the host allowlist
- **THEN** the bridge SHALL reject the request with a structured error
- **AND** it SHALL NOT call the platform URL opener
- **AND** the rejection SHALL NOT mutate editor or shell state

### Requirement: Platform Extension Support Matrix
The system SHALL maintain an explicit extension platform support matrix for
bundled widgets, project-local side-loaded widgets, external handoff, image
clipboard handoff, and process-backed runtime execution.

#### Scenario: Show honest support for a platform
- **WHEN** a platform does not support a requested extension surface such as
  project-local side loading, native image clipboard, or subprocess runtime
- **THEN** the host SHALL either hide that surface or return a structured
  unavailable result
- **AND** documentation SHALL state whether the platform supports the feature,
  supports it with fallback behavior, or does not support it
- **AND** unsupported surfaces SHALL NOT appear to succeed silently

### Requirement: Bundled Extension Asset Freshness
The build and verification workflow SHALL prevent first-party bundled extension
assets from drifting from their source TypeScript packages and manifests.

#### Scenario: Verify bundled extension assets are current
- **WHEN** the bundled extension verification command runs
- **THEN** it SHALL rebuild or regenerate the first-party extension bundle
  manifest and widget assets from the source extension packages
- **AND** it SHALL fail with a non-zero result when regenerated bundled assets
  differ from the committed or packaged assets
- **AND** the diagnostic SHALL identify the affected extension package without
  exposing unrelated local file-system paths

#### Scenario: Enforce freshness in verification gates
- **WHEN** the project runs its standard pre-push, CI, or release verification
  entrypoint for app builds
- **THEN** the bundled extension freshness check SHALL run as part of that
  verification
- **AND** verification SHALL fail when first-party extension source, package
  metadata, built widget output, bundled asset index, or packaged widget assets
  are out of sync
- **AND** mobile profile and release builds SHALL NOT be considered verified
  unless the freshness check has passed

#### Scenario: Reject inconsistent bundled package metadata
- **WHEN** a bundled extension manifest references a missing widget asset,
  mismatched extension id, mismatched package version, or unsupported engine
  range
- **THEN** bundled discovery SHALL reject that package before contribution
  registration
- **AND** other valid bundled or selected project-local packages SHALL remain
  eligible for activation

