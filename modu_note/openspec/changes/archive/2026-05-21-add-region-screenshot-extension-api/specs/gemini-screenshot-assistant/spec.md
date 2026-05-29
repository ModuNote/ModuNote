## ADDED Requirements
### Requirement: Gemini Screenshot Assistant Extension
The system SHALL provide a project-local TypeScript HTML example extension that
uses the region screenshot capture API to prepare selected editor content for
Gemini web.

#### Scenario: Discover the Gemini screenshot assistant panel
- **WHEN** the extension host scans the project-local `extensions/` directory
- **THEN** it SHALL discover a valid Gemini screenshot assistant extension
  package
- **AND** the package SHALL contribute one right-panel HTML widget panel
- **AND** the package SHALL declare only the capture, image handoff, and
  Gemini web external-open capabilities required by the workflow
- **AND** the package SHALL NOT request raw pointer, raw stroke, whole-document,
  unrestricted file-system, network fetch, or host command-observation
  capabilities

#### Scenario: Capture and preview a selected editor region
- **WHEN** the user presses the assistant's select-region control
- **THEN** the extension SHALL call the ModuNote region screenshot bridge API
  instead of directly reading the canvas or DOM outside its panel
- **AND** after a successful capture it SHALL show the captured PNG preview,
  dimensions, and handoff controls inside the extension panel
- **AND** the captured image SHALL remain in widget memory for the first
  version unless the user explicitly chooses a handoff action

#### Scenario: Prepare a Gemini web handoff
- **WHEN** a captured PNG exists and the user chooses the Gemini handoff action
- **THEN** the extension SHALL ask the host to prepare the image for
  user-mediated paste or upload
- **AND** it SHALL enable the Gemini open action only after image preparation
  succeeds
- **AND** it SHALL ask the host to open Gemini web through the approved external
  handoff surface only after the image has been prepared
- **AND** it SHALL display whether the image was copied as a native image or
  whether a fallback requires manual upload
- **AND** it SHALL NOT load Gemini web inside the trusted extension panel
- **AND** it SHALL NOT claim that upload completed until the user has performed
  the paste or upload step in Gemini web

#### Scenario: Handle capture and handoff failures
- **WHEN** capture is cancelled, the bridge rejects the request, clipboard or
  download preparation fails, or Gemini web opening is denied
- **THEN** the extension SHALL show a recoverable error state
- **AND** existing captured previews SHALL remain visible unless the user clears
  them
- **AND** the extension SHALL NOT retry capture or external opening in a loop
  without another explicit user action
