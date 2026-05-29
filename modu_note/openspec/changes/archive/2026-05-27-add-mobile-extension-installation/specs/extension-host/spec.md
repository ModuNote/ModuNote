## ADDED Requirements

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
