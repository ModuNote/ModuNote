# Change: Add user-installed mobile extension packages

## Why
iPadOS and Android builds can now run first-party bundled extensions, but users
cannot add a new extension package after the app is installed. Supporting
explicit user-approved package import gives tablets a practical extension path
without requiring repository access, npm, or desktop-only project-local roots.

## What Changes
- Add a user-installed extension package source for iPadOS/iOS, Android, and
  supported desktop builds that reads from app-owned extension storage.
- Define an offline extension package archive format for prebuilt HTML widget
  packages, with manifest validation, asset validation, size limits, and safe
  extraction rules.
- Add an install/update/uninstall workflow that requires explicit user approval
  of extension identity, version, requested capabilities, and source.
- Keep bundled first-party packages protected from spoofing by rejecting
  user-installed packages that reuse reserved first-party extension ids.
- Preserve the existing HTML widget sandbox, bridge capability checks,
  enablement state, diagnostics, and source precedence model.
- Document the supported package format, platform support matrix, and developer
  packaging workflow.

## Impact
- Affected specs: `extension-host`
- Affected code:
  - Extension package source/discovery: `lib/extensions/host/`
  - Manifest and asset locator model: `lib/extensions/manifest/`
  - Extension manager UI: `lib/extensions/widgets/`
  - Platform import/picker integration and app-owned storage
  - Verification/package tooling under `tool/`
  - Documentation in `docs/extensions.md`
