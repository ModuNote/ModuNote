## ADDED Requirements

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
- **WHEN** the renderer prepares an extension HTML document
- **THEN** it SHALL inject a policy equivalent to
  `default-src 'none'; script-src 'self' 'unsafe-inline'; style-src 'self'
  'unsafe-inline'; img-src 'self' data:; connect-src 'none'; frame-src 'none';
  object-src 'none'; base-uri 'none'; form-action 'none'`
- **AND** the policy SHALL be present before extension-authored module scripts
  are allowed to execute
- **AND** the injected ModuNote bridge bootstrap SHALL remain the only
  host-provided inline script in the first-stage renderer

#### Scenario: Load package-local widget assets
- **WHEN** an enabled extension widget loads a validated package-local HTML
  asset
- **THEN** the renderer SHALL allow the HTML document, injected ModuNote bridge,
  and approved sibling package assets required for first-stage widgets
- **AND** the bridge bootstrap SHALL execute before extension-authored module
  scripts that call `moduNote`
- **AND** the renderer SHALL continue to keep direct WebView controller objects
  inside the extension widget adapter layer

#### Scenario: Block remote widget content by default
- **WHEN** extension HTML attempts to load remote scripts, frames, navigation
  targets, CSS imports, or network resources through `http` or `https`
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
