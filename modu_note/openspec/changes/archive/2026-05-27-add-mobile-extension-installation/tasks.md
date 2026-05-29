## 1. Package Format And Tooling
- [x] 1.1 Define the `.mnext` archive layout and package metadata contract with explicit Dart types and documentation comments.
- [x] 1.2 Define and implement strict SemVer 2.0.0 parsing/comparison for installed extension install, update, downgrade, replacement, and duplicate-selection decisions.
- [x] 1.3 Add a developer packaging command that verifies a built extension package and creates a deterministic `.mnext` archive.
- [x] 1.4 Add a package verification command that validates `.mnext` archives without installing them.
- [x] 1.5 Add committed valid and invalid `.mnext` fixtures for package validation and CI verification.
- [ ] 1.6 Add tests for deterministic archive output, package metadata, missing required files, malformed manifests, unsupported archive entries, invalid SemVer, downgrade rejection, same-version replacement, and duplicate version tie-breaks.

## 2. Import Validation And Storage
- [x] 2.1 Add an installed-extension storage abstraction backed by app-owned Application Support storage.
- [x] 2.2 Implement safe archive staging and extraction with path traversal, symlink, duplicate entry, compression, and size-limit rejection.
- [x] 2.3 Validate imported manifests, widget assets, engine ranges, stable ids, strict SemVer versions, capabilities, and reserved first-party id conflicts before install.
- [x] 2.4 Persist an installed extension index with schema version, extension id, version, install id, digest, source filename, and install timestamp.
- [x] 2.5 Make install/update writes atomic so failed imports do not corrupt already installed packages or the install index.
- [ ] 2.6 Add tests for successful install, rejected install, failed staging cleanup, atomic rollback, app restart discovery, reserved id rejection, downgrade rejection, same-version replacement confirmation, and redacted diagnostics.
- [ ] 2.7 Keep a last-known-good index backup after successful writes and test corrupt primary-index recovery without manually creating the backup in the test.
- [ ] 2.8 Remove newly extracted final package directories when a post-extraction index write or refresh failure aborts an install/update.

## 3. Discovery And Source Precedence
- [x] 3.1 Add a user-installed package source that loads installed packages from app-owned storage on supported platforms.
- [x] 3.2 Merge installed packages into extension discovery without changing the existing bundled/project-local behavior.
- [x] 3.3 Derive reserved extension ids from bundled extension index entries and bundled package manifests through one shared resolver.
- [x] 3.4 Reject or shadow installed packages that conflict with bundled first-party or reserved extension ids, including conflicts introduced by app updates.
- [x] 3.5 Resolve duplicate installed packages deterministically by SemVer precedence, confirmed install timestamp, and install id.
- [x] 3.6 Preserve enablement by stable extension id across install, update, duplicate shadowing, and app restart.
- [x] 3.7 Dispose sessions and remove contributions when an installed extension is uninstalled, replaced, or made non-eligible by a reserved id conflict.
- [ ] 3.8 Add tests for precedence across bundled, project-local, and installed sources.

## 4. Extension Manager UI
- [x] 4.1 Add an "Import Extension" action to the extension manager using an injectable platform import service.
- [x] 4.2 Show install confirmation with extension identity, version, source filename, requested capabilities, and warnings.
- [x] 4.3 Add update confirmation when the same installed extension id is imported with a newer version, changed digest at the same SemVer precedence, or changed capabilities.
- [x] 4.4 Add uninstall flow for installed extensions without allowing bundled packages to be removed.
- [x] 4.5 Show installed, bundled, project-local, disabled, and rejected package states clearly in the manager.
- [ ] 4.6 Add widget tests for import, confirmation, cancellation, update, downgrade rejection, same-version replacement rejection/confirmation, uninstall, disabled state, and diagnostics.
- [ ] 4.7 Handle picker-selected archive staging exceptions in the manager with structured user-visible errors rather than uncaught asynchronous exceptions.

## 5. Platform Integration
- [x] 5.1 Evaluate and select platform import and archive-reading dependencies that expose enough metadata for fail-closed validation before implementation.
- [x] 5.2 Add iPadOS/iOS file picker or document-open/share handling for `.mnext` archives, copying the input into app-owned staging before validation.
- [x] 5.3 Add Android Storage Access Framework or content-URI based handling for `.mnext` archives without broad all-files storage permission.
- [x] 5.4 Add desktop import support where supported by the same import service abstraction.
- [x] 5.5 Keep unsupported platforms hidden or returning a structured unavailable result.
- [ ] 5.6 Add platform tests or fakes for picker cancellation, unsupported file types, permission denial, content URI copy failures, iOS document import/share input, and repeated imports.

## 6. Widget Runtime And Security
- [x] 6.1 Ensure installed HTML widgets use the same bridge injection, CSP, navigation blocking, and capability checks as bundled widgets.
- [x] 6.2 Reject installed widgets that attempt to reference files outside their installed package asset root.
- [x] 6.3 Keep installed extensions from receiving raw Dart controllers, process handles, local document paths, or unrestricted network access.
- [ ] 6.4 Add tests for installed widget rendering, missing installed assets, blocked navigation, unauthorized bridge requests, and session cleanup.

## 7. Documentation And Verification
- [x] 7.1 Update `docs/extensions.md` with the installed extension support matrix, packaging command, install flow, and security limitations.
- [x] 7.2 Add committed `.mnext` valid and invalid fixtures and always run package verification in the standard project verification gate.
- [ ] 7.3 Verify any checked-in reserved id registry against bundled extension index entries and package manifests in the standard project verification gate.
- [x] 7.4 Run focused Flutter tests for package validation, installed discovery, manager UI, and widget runtime behavior.
- [x] 7.5 Run `flutter analyze` and `flutter test`.
- [ ] 7.6 Run iPadOS/iOS simulator or device smoke for import, discovery, panel render, external handoff, image handoff, and uninstall cleanup.
- [ ] 7.7 Run Android emulator smoke for import, discovery, panel render, external handoff, fallback image handoff, and uninstall cleanup.
- [x] 7.8 Run `openspec validate add-mobile-extension-installation --strict`.
