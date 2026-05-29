## ADDED Requirements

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
