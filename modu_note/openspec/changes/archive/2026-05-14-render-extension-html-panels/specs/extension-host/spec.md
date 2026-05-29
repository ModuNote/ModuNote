## MODIFIED Requirements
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

## ADDED Requirements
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
