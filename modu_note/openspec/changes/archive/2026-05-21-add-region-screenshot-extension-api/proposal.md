# Change: Add Region Screenshot Extension API

## Why
ModuNote extension widgets need a safe way to receive user-selected editor
screenshots so classroom workflows can send selected handwriting or document
regions into external AI tools. The host must own the selection and capture
flow because extension HTML widgets should not gain raw screen, pointer, or
document access.

## What Changes
- Add a host-owned editor region screenshot selection flow that captures a
  user-selected editor rectangle as a PNG.
- Add a capability-gated extension bridge API for requesting one editor-region
  screenshot and receiving only serializable image metadata plus image data.
- Add safe external handoff helpers for opening Gemini web and preparing the
  captured image without giving remote pages access to the ModuNote bridge.
- Add a project-local TypeScript HTML example extension,
  `gemini-screenshot-assistant`, that requests a region screenshot, previews
  it, opens Gemini web, and prepares the image for user-mediated upload or
  paste.

## Impact
- Affected specs:
  - `pen-tool-workbench`
  - `extension-host`
  - `gemini-screenshot-assistant`
- Affected code:
  - editor/workbench tool state and selection overlay for screenshot capture
  - extension bridge request/response models and TypeScript declarations
  - HTML extension content policy and bridge host context for external handoff
  - `extensions/gemini-screenshot-assistant/`
  - focused unit, widget, bridge, and extension package tests

## Assumptions
- Screenshot capture is initiated by explicit user interaction and returns one
  selected editor region, not a continuous screen stream.
- The first version captures the visible rendered editor region as PNG; it does
  not expose raw strokes, full note JSON, local files, or private controller
  objects.
- Gemini web upload automation through a remote page's file input is not
  reliable or safe as an MVP because browser/WebView security policies prevent
  arbitrary file injection. The first version prepares the image via preview,
  clipboard, or download and opens Gemini web for user-mediated paste/upload.
- Full Gemini API integration, credential storage, and automatic model requests
  are out of scope for this change and should be handled by a separate proposal.
