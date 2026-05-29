## ADDED Requirements
### Requirement: Capability-Gated Region Screenshot Capture Bridge
The extension host SHALL provide a capability-gated bridge API that lets an
authorized extension widget request one user-selected editor region screenshot.

#### Scenario: Request an authorized editor region screenshot
- **WHEN** an active extension widget sends a
  `capture.requestRegionScreenshot` bridge request and its manifest declares
  `capture:request:editor.region`
- **THEN** the bridge SHALL ask the host workbench to start the editor region
  screenshot selection flow
- **AND** after the user completes selection it SHALL return a structured
  success response containing PNG capture metadata and a serializable image
  payload or image payload reference
- **AND** the response SHALL be correlated with the original bridge request
- **AND** the response SHALL omit raw strokes, raw pointer traces, direct Dart
  controller objects, full note payloads, local filesystem paths, and
  credentials

#### Scenario: Reject unauthorized screenshot capture
- **WHEN** an extension widget sends a `capture.requestRegionScreenshot`
  request without the `capture:request:editor.region` capability
- **THEN** the bridge SHALL return a structured permission error
- **AND** it SHALL NOT start the editor selection overlay
- **AND** it SHALL NOT expose any image bytes or editor metadata

#### Scenario: Handle capture cancellation and failures
- **WHEN** screenshot selection is cancelled, the selected region is empty, the
  editor surface is unavailable, image encoding fails, or the host size limit
  is exceeded
- **THEN** the bridge SHALL return a structured failure response correlated with
  the original request
- **AND** the diagnostic SHALL identify the extension and stable failure reason
  without logging image payloads or local document contents
- **AND** the extension widget session, editor session, and other workbench
  contributions SHALL remain usable

### Requirement: Safe External AI Web Handoff
The extension host SHALL provide narrow, capability-gated helpers for
user-mediated handoff of captured screenshots to external AI web pages without
embedding remote pages in the trusted extension bridge context.

#### Scenario: Open Gemini web from an authorized extension
- **WHEN** an extension widget requests to open `https://gemini.google.com/`
  or another host-approved Gemini web URL and declares the matching external
  open capability
- **THEN** the host SHALL open the URL outside the trusted extension bridge
  context or in an untrusted surface without ModuNote bridge access
- **AND** the remote page SHALL NOT receive direct access to `moduNote`,
  extension session ids, local file handles, or captured image data unless the
  user explicitly transfers it
- **AND** unsupported or undeclared external URLs SHALL be rejected with a
  structured permission error

#### Scenario: Prepare a captured image for user-mediated upload
- **WHEN** an authorized extension asks the host to prepare a captured PNG for
  Gemini web upload or paste
- **THEN** the host SHALL resolve the image from a capture id issued by the same
  active bridge session
- **AND** it SHALL reject unknown, stale, malformed, or extension-fabricated
  capture ids without decoding extension-supplied image bytes
- **AND** it SHALL provide only an explicit user-mediated transfer mechanism
  such as native image clipboard write, temporary download, save prompt, or a
  clearly reported data URL fallback covered by declared capabilities
- **AND** the host SHALL NOT attempt to inject the image into a remote web
  page's file input by default
- **AND** the transfer response SHALL identify whether the handoff used a native
  image clipboard or a fallback that may require manual upload
- **AND** the transfer result SHALL avoid logging image bytes, local paths, or
  document contents in diagnostics

#### Scenario: Preserve default-deny remote content policy
- **WHEN** an extension HTML panel uses the screenshot capture API for an AI
  handoff workflow
- **THEN** the panel's trusted WebView SHALL continue to block remote scripts,
  frames, navigation targets, and network resources by default
- **AND** opening Gemini web SHALL happen through the external handoff surface
  rather than by loading Gemini inside the trusted extension panel
- **AND** the ModuNote bridge SHALL remain available only to package-local
  extension HTML assets that passed host validation
