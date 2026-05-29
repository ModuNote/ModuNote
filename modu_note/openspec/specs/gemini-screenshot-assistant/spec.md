# gemini-screenshot-assistant Specification

## Purpose
TBD - created by archiving change add-region-screenshot-extension-api. Update Purpose after archive.
## Requirements
### Requirement: Gemini Screenshot Assistant Extension
The system SHALL provide a TypeScript HTML example extension that uses the
region screenshot capture API to prepare selected editor content and a
user-mediated prompt handoff for Gemini web across supported desktop and mobile
platforms.

#### Scenario: Discover the Gemini screenshot assistant panel
- **WHEN** the extension host scans an eligible extension package source for
  the current platform
- **THEN** it SHALL discover a valid Gemini screenshot assistant extension
  package when that package is bundled or available through a supported
  project-local source
- **AND** the package SHALL contribute one right-panel HTML widget panel
- **AND** the package SHALL declare exactly these capabilities:
  `capture:request:editor.region`, `clipboard:write:image`, and
  `external:open:gemini.web`
- **AND** the package SHALL NOT request raw pointer, raw stroke, whole-document,
  unrestricted file-system, network fetch, host command-observation, state
  snapshot, or background runtime capabilities

#### Scenario: Capture and preview a selected editor region
- **WHEN** the user presses the assistant's select-region control on a supported
  platform
- **THEN** the extension SHALL call the ModuNote region screenshot bridge API
  instead of directly reading the canvas or DOM outside its panel
- **AND** after a successful capture it SHALL show the captured PNG preview,
  dimensions, and handoff controls inside the extension panel
- **AND** the captured image SHALL remain in widget memory unless the user
  explicitly clears it

#### Scenario: Prepare a Gemini web handoff
- **WHEN** a captured PNG exists and the user chooses the Gemini handoff action
- **THEN** the extension SHALL ask the host to prepare the image for
  user-mediated paste or upload
- **AND** it SHALL show prompt guidance that the user can paste or adapt in
  Gemini
- **AND** it SHALL enable the Gemini open action only after image preparation
  succeeds
- **AND** it SHALL ask the host to open Gemini web through the approved external
  handoff surface only after the image has been prepared
- **AND** it SHALL display whether the image was copied as a native image or
  whether a fallback requires manual upload
- **AND** it SHALL NOT load Gemini web inside the trusted extension panel
- **AND** it SHALL NOT claim that upload or model analysis completed until the
  user has performed the paste or upload step in Gemini web

#### Scenario: Prepare a native iPadOS or iOS image handoff
- **WHEN** the assistant prepares a captured PNG on iPadOS or iOS and the native
  image clipboard channel is available
- **THEN** the host SHALL write the PNG as an image to the native pasteboard
- **AND** the bridge result SHALL report `requiresManualUpload: false`
- **AND** the extension SHALL present the next step as user-mediated paste or
  upload in Gemini web

#### Scenario: Handle capture and handoff failures
- **WHEN** capture is cancelled, the bridge rejects the request, clipboard or
  fallback preparation fails, the current platform lacks native image clipboard,
  or Gemini web opening is denied
- **THEN** the extension SHALL show a recoverable error or fallback state
- **AND** existing captured previews SHALL remain visible unless the user clears
  them
- **AND** the extension SHALL keep capture, preparation, and external opening as
  separate explicit user actions
- **AND** the extension SHALL NOT retry capture or external opening in a loop
  without another explicit user action

