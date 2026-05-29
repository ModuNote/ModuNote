# Change: Support cross-platform extension hosting

## Why
The current extension host works as a macOS development flow because it scans
project-local files, serves widget assets through a loopback server, opens
external URLs through desktop process commands, and only implements native image
clipboard handoff on macOS. That leaves iPadOS, iOS, Android, and other
non-macOS targets unable to reliably discover, render, or use first-party
extension workflows.

## What Changes
- Add a platform-aware extension package source model so first-party extensions
  can be discovered from bundled app assets while the existing project-local
  file-system source remains available for desktop development.
- Add a mobile-safe extension widget asset loading path that does not require
  developer project paths and can render bundled HTML widgets inside the
  existing extension widget layer.
- Replace desktop-only external URL opening with a platform launcher contract
  that preserves the current allowlist and works on iPadOS/iOS and Android.
- Add native iOS/iPadOS image clipboard handoff for captured PNGs and keep a
  structured fallback when native image clipboard support is unavailable.
- Gate desktop-only process-backed runtime surfaces so mobile platforms do not
  expose Python or JavaScript subprocess execution as if it were available.
- Document and test the support matrix for bundled HTML panel extensions,
  side-loaded desktop extensions, Gemini handoff, and desktop process runtime.

## Impact
- Affected specs: `extension-host`, `gemini-screenshot-assistant`,
  `json-rpc-script-runtime`
- Affected code: `lib/extensions/**`, `lib/workbench/runtime/**`,
  `lib/workbench/workspace/widgets/blank_note_workspace_screen.dart`,
  `extension_api/index.d.ts`, `extensions/**`, `ios/Runner/AppDelegate.swift`,
  `android/**`, `pubspec.yaml`, `docs/extensions.md`, `test/extensions/**`,
  and platform smoke/integration tests
- New dependency likely required: `url_launcher` for platform URL opening
- No intended change to editor-core ink behavior or existing public editor
  command semantics
