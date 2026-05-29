## Context
The current extension host has three useful boundaries:

- A typed npm-style `package.json` manifest with ModuNote identity,
  contributions, activation events, and capability declarations.
- Platform-aware package sources that can discover project-local and bundled
  packages without exposing raw paths to the workbench.
- A dedicated HTML widget layer that injects the ModuNote bridge and enforces a
  default-deny content policy before extension-owned scripts run.

Mobile devices cannot rely on a developer repository, npm, or arbitrary
filesystem scanning. A user-installed extension model needs to import prebuilt
package artifacts through platform-approved surfaces, store them in app-owned
storage, and keep the existing sandbox boundaries.

## Goals
- Let users install a prebuilt extension package on iPadOS/iOS and Android
  through an explicit file import/share flow.
- Keep installed extensions offline-first and app-local for the first milestone.
- Reuse the existing extension manifest, contribution, enablement, diagnostics,
  bridge, and widget rendering boundaries.
- Prevent installed packages from spoofing or replacing bundled first-party
  packages.
- Make failures recoverable: rejected imports must not corrupt existing
  installed extensions or active workbench state.
- Add testable tooling for package creation and verification.

## Non-Goals
- No extension marketplace, remote registry, automatic remote update, or
  background download flow.
- No native-code plugins, Flutter plugins, platform channels, subprocesses,
  Node.js, Python, or background services inside imported extensions.
- No unrestricted network access from trusted extension panels.
- No support for importing raw TypeScript source packages on mobile; imported
  packages must contain built widget assets.
- No cryptographic publisher trust model in the first milestone. Reserved
  first-party ids are protected by rejection rather than signature validation.

## Package Format
Introduce a ModuNote extension archive, for example `.mnext`, implemented as a
ZIP file with this logical shape:

```text
package.json
dist/widget/index.html
dist/widget/*.js
dist/widget/*.css
dist/widget/assets/*
```

The root `package.json` remains the authoritative manifest. The importer must
not run `npm install`, `npm test`, `npm run build`, or any package script on the
device. Tooling on the developer machine creates the archive from a package that
has already passed build and validation.

Imported package versions must use strict SemVer 2.0.0. The importer should
reject malformed versions before install. Update decisions should use SemVer
precedence: a lower version is a downgrade and is rejected, a higher version is
an update that requires confirmation, and the same precedence with different
content digest is a same-version replacement that also requires confirmation.
Build metadata does not affect SemVer precedence, so `1.0.0+2` and `1.0.0+1`
are equivalent for ordering even when their archive digests differ.

## Import And Storage Flow
The user flow should be explicit:

1. User taps "Import Extension" from the extension manager.
2. The app opens the platform file picker or accepts a share/open-in document.
3. The importer copies the selected archive into a temporary staging area.
   The copy path must accept platform file paths, bytes, or read streams so
   mobile file providers and content-style selections are not mistaken for user
   cancellation.
   If the picker returns a selected file but staging fails, the manager reports
   a structured import failure instead of letting an asynchronous exception
   escape the import action.
4. The importer validates the archive before touching installed extension state.
5. The app shows an install confirmation with display name, extension id,
   version, source filename, requested capabilities, and warnings.
   Update and replacement confirmations must include the existing version, the
   new version, the decision type, and added or removed capabilities.
6. After confirmation, the app atomically writes the normalized package into
   app-owned extension storage and refreshes discovery.

Installed packages should live under an app-owned location such as Application
Support, not in user-visible shared folders and not beside source repository
files. The install index should store schema version, extension id, package
version, install id, content digest, original filename, installed time, and
enabled/disabled metadata needed to recover discovery state.

## Validation And Safety
Archive extraction must be fail-closed:

- Reject absolute paths, `..` path traversal, duplicate normalized entries,
  symlinks, device files, empty `package.json`, missing widget HTML, and entries
  outside the normalized package root. Raw archive path segments containing
  empty segments, `.`, or `..` are rejected even if normalization would keep the
  result inside the package root.
- Enforce package count, per-file, total uncompressed, manifest, and HTML size
  limits.
- Reject unsupported compression/encryption modes if the ZIP reader cannot
  validate them safely.
- Reject manifests that fail the existing ModuNote schema, engine compatibility,
  stable id, contribution, capability, and asset checks.
- Reject packages whose extension id conflicts with bundled first-party ids or
  other reserved host ids.
- Reject updates that change extension id, downgrade version, or request new
  capabilities without an explicit update confirmation.

The importer should never expose archive paths, local document contents, raw
image captures, or editor state in diagnostics.

Index persistence must keep a last-known-good backup. A failed write or corrupt
primary index should recover from that backup and surface a redacted diagnostic
rather than silently returning an empty installed package set. Successful index
writes must leave a usable app-owned backup behind so a later corrupt primary
index can recover without test-only or manually created backup files.

Install commits should treat package extraction and index persistence as one
recoverable operation. If extracted package data has already moved from staging
into the final package directory and a later step fails, the newly extracted
directory must be removed before returning the failure. Existing installed
packages and their index records remain the source of truth.

## Dependency Decisions
The implementation must choose archive and platform import dependencies only if
they expose enough metadata to enforce fail-closed validation. If a dependency
cannot identify symlinks, encrypted entries, unsupported compression,
uncompressed sizes before extraction, or normalized entry names, the importer
must reject the archive or use a different dependency.

Use an import-service abstraction so platform details stay outside extension
discovery:

- iPadOS/iOS: Files picker and document open-in/share inputs must be copied into
  app-owned staging before validation. The importer must not retain dependence
  on the original security-scoped location after install.
- Android: use a Storage Access Framework or content-URI based read path and
  copy into app-owned staging. Do not request broad all-files storage
  permission.
- Desktop: use the same import service abstraction with a file picker where the
  platform supports it.

The archive reader should support stream or bytes based validation so mobile
content URIs can be copied and validated without requiring a permanent original
file path.

## Source Precedence
Installed packages become another package source:

- Bundled first-party packages remain authoritative for reserved first-party
  extension ids.
- Project-local packages may continue to override bundled packages in desktop
  debug builds for first-party development.
- Installed packages are eligible only when their extension id is not reserved
  by bundled first-party packages.
- Duplicate installed packages for the same extension id resolve to the latest
  confirmed installed version, with deterministic diagnostics for shadowed
  installs.

Enablement remains keyed by stable extension id. Installing a package should not
implicitly enable it if the user had previously disabled the same extension id.
Uninstalling an active extension must dispose its widget sessions and remove its
contributions from active workbench surfaces.

The reserved first-party id registry should be derived from bundled extension
index entries and bundled package manifests. Runtime discovery, package
verification tooling, and install validation should use the same resolver. If an
implementation temporarily keeps a checked-in reserved id list, the standard
verification gate must fail when that list diverges from bundled assets.

If an app update introduces a bundled extension id that conflicts with an
already installed package, the installed package becomes non-eligible and emits
a diagnostic. It must not shadow, replace, or mutate the bundled package.

## UI And UX
The extension manager should show installed packages separately enough that
users can distinguish:

- Bundled first-party packages.
- Project-local development packages.
- User-installed packages.
- Rejected imports and diagnostics.

Install/update confirmation must list requested capabilities in user-readable
terms. Destructive actions such as uninstall should require confirmation and
must not remove bundled packages.

## Verification Strategy
- Unit-test archive validation for valid packages, malformed manifests, missing
  widget assets, path traversal, duplicate entries, size limits, reserved id
  conflicts, update policy, and atomic failure recovery.
- Unit-test import staging failures from picker-selected path, byte, and stream
  inputs so they surface structured UI errors rather than uncaught asynchronous
  exceptions.
- Unit-test installed package discovery and source precedence with bundled and
  project-local sources.
- Unit-test recovery from a corrupt primary install index using a backup created
  by a successful install, without manually seeding the backup in the test.
- Unit-test cleanup when package data has moved to the final install directory
  but index writing or discovery refresh later fails.
- Unit-test strict SemVer parsing, downgrade rejection, same-version replacement
  confirmation, and deterministic duplicate installed package selection.
- Widget-test extension manager import, confirmation, disabled state, update,
  and uninstall flows with fake import services.
- Bridge/widget tests should prove installed packages use the same CSP,
  navigation blocking, capability checks, and session disposal behavior as
  bundled packages.
- Add packaging tool tests that create a `.mnext` archive from a built extension
  package and verify it with the same validation rules used by the app.
- Commit valid and invalid `.mnext` fixtures, including path traversal, absolute
  path, duplicate normalized entry, missing manifest, missing widget HTML,
  oversized metadata, reserved id conflict, and invalid SemVer cases. The
  standard verification gate should always run package verification against
  these fixtures.
- Run iPadOS/iOS and Android smoke tests for file import, discovery, panel
  render, Gemini external handoff, image handoff fallback/native behavior, and
  uninstall cleanup.
