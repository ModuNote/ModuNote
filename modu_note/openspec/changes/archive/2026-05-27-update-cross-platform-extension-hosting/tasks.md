## 1. Discovery And Packaging
- [x] 1.1 Add a typed extension package source abstraction with explicit return types and documentation comments.
- [x] 1.2 Move existing project-local file-system discovery behind a desktop-oriented source implementation.
- [x] 1.3 Add bundled first-party extension manifest and widget asset generation or registration.
- [x] 1.4 Load bundled extension packages without depending on repository paths or absolute `packageRootPath` values.
- [x] 1.5 Resolve duplicate extension ids across package sources with deterministic build-mode precedence: desktop debug prefers project-local packages, while profile and release prefer bundled resources.
- [x] 1.6 Add asynchronous discovery generation handling so stale refreshes and disposed-controller completions cannot mutate host state.
- [x] 1.7 Document the desktop, iPadOS/iOS, Android, Windows, Linux, and web support matrix in `docs/extensions.md`.

## 2. Widget Hosting
- [x] 2.1 Add a widget asset locator model that supports both file-system and bundled asset packages.
- [x] 2.2 Implement a mobile-safe bundled HTML widget render path behind the existing extension widget host boundary.
- [x] 2.3 Preserve bridge injection, content security policy, navigation blocking, and structured diagnostics for all render paths.
- [x] 2.4 Add widget tests for bundled panel render requests using fake renderers.

## 3. Platform Handoff
- [x] 3.1 Replace desktop command-based URL opening with a platform URL launcher contract while preserving external target allowlisting.
- [x] 3.2 Add native iOS/iPadOS PNG clipboard handling through `UIPasteboard` with the existing `modu_note/image_clipboard` channel shape.
- [x] 3.3 Keep a structured manual-upload fallback for platforms without native image clipboard support.
- [x] 3.4 Add bridge and platform-channel tests for native clipboard, fallback clipboard, approved URL open, and rejected URL open.

## 4. Runtime Platform Gating
- [x] 4.1 Add a platform capability check for process-backed JSON-RPC runtime execution.
- [x] 4.2 Hide or disable runtime console contributions on platforms that cannot launch local subprocesses.
- [x] 4.3 Add tests proving mobile runtime startup does not call `Process.start` and surfaces a clear unavailable state.

## 5. Verification
- [x] 5.1 Run focused Flutter tests for extension host, widget host, bridge, Gemini assistant, and runtime gating.
- [x] 5.2 Run TypeScript tests and builds for bundled first-party extensions.
- [x] 5.3 Add and run tests for duplicate extension id precedence across bundled and project-local sources.
- [x] 5.4 Add and run tests for stale async discovery completion and disposed-controller completion paths.
- [x] 5.5 Add and run a bundled extension freshness check that fails when regenerated bundle artifacts differ from committed artifacts.
- [x] 5.6 Wire the bundled extension freshness check into the standard pre-push, CI, or release verification path so stale bundled extension assets cannot pass verified builds.
- [x] 5.7 Run `openspec validate update-cross-platform-extension-hosting --strict`.
- [x] 5.8 Run an iPadOS/iOS simulator smoke test for bundled extension discovery, panel render, screenshot capture, image handoff, and Gemini URL launch when the local toolchain is available.
