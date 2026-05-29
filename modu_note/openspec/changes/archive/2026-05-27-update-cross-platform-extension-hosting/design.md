## Context
ModuNote's extension model currently assumes a desktop developer environment:
extension packages live under the repository `extensions/` directory, widget
HTML is read from local files, and the widget runtime prepares a temporary
directory served to an embedded WebView over `127.0.0.1`. This is useful for
first-party iteration, but it does not describe how an iPadOS or Android app
finds extension packages after installation.

The extension bridge and manifest capability model are already a good boundary.
The change should keep that boundary and replace platform assumptions below it:
package discovery, widget asset loading, external URL opening, image clipboard
handoff, and process-runtime availability.

## Goals
- Support bundled first-party HTML panel extensions on iPadOS/iOS and Android.
- Preserve project-local file-system extensions for desktop development.
- Keep extension widgets behind the existing widget host and bridge boundaries.
- Make unsupported desktop-only runtime features visibly unavailable on mobile.
- Keep Gemini screenshot handoff explicit and user-mediated on every platform.
- Add tests for package source selection, platform gating, bridge behavior, and
  handoff contracts.

## Non-Goals
- Support arbitrary marketplace or remote extension installation.
- Run Python, Node.js, or background extension subprocesses on mobile.
- Allow extension widgets unrestricted network fetch, raw file-system access,
  raw editor controller access, or direct canvas DOM access.
- Automate Gemini upload or claim model analysis completed inside ModuNote.

## Proposed Architecture

### Extension Package Sources
Introduce a host-facing package source abstraction:

```dart
abstract interface class ExtensionPackageSource {
  /// Loads extension package candidates for the current host platform.
  Future<List<ExtensionPackageCandidate>> loadPackages();
}
```

The first implementation set should include:

- `FileSystemExtensionPackageSource` for the existing desktop project-local
  `extensions/` directory.
- `BundledAssetExtensionPackageSource` for first-party extension manifests and
  widget assets packaged in Flutter assets.

The parsed manifest model should stop assuming that a package has an absolute
`packageRootPath`. A package should instead carry an asset locator or file
locator that the widget layer can resolve without exposing raw paths to
contribution descriptors.

### Source Precedence
When multiple active sources provide the same extension id, the host should pick
exactly one package before contribution registration. Desktop debug builds
should prefer project-local packages over bundled packages so local extension
changes can override bundled samples. Profile and release builds should prefer
bundled packages when available so profiling and shipped behavior are
reproducible from app resources.

Shadowed packages should produce a redacted diagnostic such as
`duplicate-extension-shadowed`, but they should not register panels, commands,
capabilities, widget sessions, or separate enablement state. Enablement remains
keyed by stable extension id rather than by source path or asset key.

### Async Discovery Lifecycle
Package sources are allowed to load asynchronously because bundled asset
manifests, future install roots, or platform resource APIs may require async
access. The host controller should treat each refresh as a generation:

```dart
int _refreshGeneration = 0;

Future<void> refresh() async {
  final int generation = ++_refreshGeneration;
  final ExtensionDiscoveryResult result = await _discoveryService.discover();
  if (_isDisposed || generation != _refreshGeneration) {
    return;
  }
  _applyDiscoveryResult(result);
}
```

The implementation should expose structured loading, ready, and failed states.
Slow discovery results must not overwrite newer results, and completion after
dispose must not notify listeners or mutate session state.

### Widget Asset Loading
Keep `ExtensionWidgetHost` as the boundary for rendering panels. Add a runtime
strategy for bundled assets:

- Desktop file-system packages may continue to use copied temporary assets and
  a scoped loopback server if that remains the safest WebView path.
- Bundled packages on mobile should use a mobile-safe renderer path, preferably
  an inline HTML document or a custom WebView asset scheme, so app execution
  does not depend on repository paths or subprocess-style setup.

Any renderer path must still inject the ModuNote bridge, enforce the content
security policy, block arbitrary navigation, and report structured load
diagnostics.

### External URL Opening
Replace direct desktop command execution with a platform URL opener contract.
The bridge should still approve only known targets such as `gemini.web`, but
the implementation should use a Flutter platform launcher rather than
`Process.start('open', ...)`. Desktop-specific process openers may remain only
as an internal fallback when the platform launcher is unavailable.

### Image Clipboard Handoff
Keep the current bridge contract:

- The extension requests `clipboard.writeImage`.
- The host verifies the capture id came from the same bridge session.
- The host returns whether native image clipboard or manual upload fallback is
  required.

Add iOS/iPadOS native handling through `UIPasteboard`. Android image clipboard
support can be implemented if practical for the milestone; otherwise Android
must return a structured fallback result and the support matrix must say so.

### Bundled Asset Freshness
First-party bundled extension assets should be generated from package manifests
and built widget output. Verification should fail when regenerated bundled
assets differ from committed or packaged assets. This keeps mobile builds from
shipping stale HTML, JavaScript, package metadata, or bundle indexes after
TypeScript source changes.

The freshness check may live in a Dart tool or shell script, but it should cover
both the bundle index and the widget assets used by Flutter. The check should be
usable in CI and locally before release builds.

The freshness check should not remain an optional local command. It should be
wired into the standard verification path used before push, in CI, or before
release builds. Mobile profile and release builds are considered unverified
when this check has not passed.

### Runtime Availability
The JSON-RPC runtime console and process-backed transports remain desktop-only.
Mobile workbench surfaces should either hide the runtime console contribution
or render an unavailable state that does not attempt to start local processes.

## Risks
- WebView asset loading differs across platforms; iPadOS must be verified in a
  simulator or on device, not only with Flutter widget tests.
- Clipboard image behavior varies by OS version and destination app. The bridge
  result must be honest about native image support versus manual upload.
- Bundling generated extension assets can drift from source TypeScript unless
  build and test commands enforce freshness.
- Asynchronous package discovery can race with repeated refreshes or disposal
  unless refresh generation and stale-result handling are explicit.

## Test Strategy
- Unit-test package source parsing and platform filtering.
- Unit-test duplicate extension id precedence across bundled and project-local
  sources.
- Unit-test stale asynchronous discovery completion and disposed-controller
  completion paths.
- Widget-test bundled extension contribution registration with fake renderers.
- Bridge-test external open and clipboard responses, including unsupported
  platform fallbacks.
- Add a bundled extension freshness check that fails when regenerated bundle
  artifacts differ from committed artifacts.
- Add iOS simulator smoke coverage for bundled panel render, screenshot
  capture, image clipboard handoff, and Gemini URL launch where automation is
  available.
- Keep existing macOS project-local extension tests passing.
