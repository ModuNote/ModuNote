## ADDED Requirements

### Requirement: Local npm extension package contract
The system SHALL support locally side-loaded extension packages whose npm
`package.json` contains a ModuNote-specific manifest section for extension
identity, compatibility, activation events, contributions, and capabilities.

#### Scenario: Load a valid project-local extension package
- **WHEN** the extension host scans the project-local `extensions/` directory
  and finds a package directory containing a valid npm `package.json` with a
  `moduNote` manifest section
- **THEN** it SHALL parse the extension identity, version, display metadata,
  engine compatibility, activation events, contribution declarations, and
  capability declarations
- **AND** it SHALL expose the parsed extension through a typed host model
  rather than passing raw JSON maps through the workbench
- **AND** it SHALL leave npm install and TypeScript build steps outside normal
  app startup

#### Scenario: Ignore unsupported extension roots
- **WHEN** extension packages exist outside the project-local `extensions/`
  directory, including user-data directories, global extension directories,
  remote package locations, or path-escaped sibling directories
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
- **THEN** the code SHALL type-check calls for command execution, public event
  subscription, state reads, and diagnostics
- **AND** unsupported bridge methods SHALL fail at TypeScript authoring time
  when the declarations are used
- **AND** the compiled JavaScript SHALL still be validated by the Flutter host
  at runtime before any command, event, or state access is granted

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
The system SHALL allow extensions to contribute HTML widget panels that render
inside existing workbench panel slots while keeping the concrete HTML rendering
implementation behind a host adapter boundary.

#### Scenario: Render an extension HTML panel
- **WHEN** an active extension contributes a panel with a validated `html` asset
  and a supported placement
- **THEN** the workbench SHALL render that HTML asset in the selected panel slot
  through an extension widget host
- **AND** the widget context SHALL receive only the supported ModuNote bridge
- **AND** the widget SHALL NOT receive direct Dart controller objects, process
  handles, raw input streams, or unrestricted local file handles

#### Scenario: Handle an HTML panel load failure
- **WHEN** an extension HTML panel fails to load or initialize its bridge
- **THEN** the host SHALL show or record an extension diagnostic for that panel
- **AND** the editor canvas and other active contributions SHALL remain usable
- **AND** the failed widget SHALL NOT leave a live bridge subscription behind

### Requirement: Dedicated extension widget layer
The system SHALL host extension-provided widgets through a dedicated extension
widget layer that is separate from ordinary workbench workspace widgets,
contribution descriptors, editor core, and concrete layout adapters.

#### Scenario: Build an extension widget through the widget layer
- **WHEN** the workbench needs to render a selected extension HTML panel
  contribution
- **THEN** it SHALL request a Flutter widget from the extension widget layer
  using host-owned extension panel metadata
- **AND** the extension widget layer SHALL own widget session identity, bridge
  injection, validated HTML asset loading, and load/ready/failure diagnostics
- **AND** workbench workspace widgets SHALL NOT directly own extension widget
  sessions or inject bridge JavaScript

#### Scenario: Contain concrete HTML rendering dependencies
- **WHEN** the implementation uses a WebView package or platform-specific HTML
  rendering adapter
- **THEN** direct imports of that concrete rendering dependency SHALL remain
  inside the extension widget layer implementation files
- **AND** contribution descriptors, editor core, workbench command routing,
  workspace bloc state, and ordinary workbench workspace widgets SHALL NOT
  expose WebView controller objects or concrete HTML adapter types

#### Scenario: Dispose widget sessions independently
- **WHEN** an extension panel is removed, replaced, or its workbench scope is
  disposed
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
