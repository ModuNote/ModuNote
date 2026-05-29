## Context
The current extension host renders project-local HTML panels through a dedicated
extension widget layer and gates privileged bridge calls by manifest
capabilities. Extension widgets can execute declared public commands, read
approved state snapshots, subscribe to public events, and record diagnostics.
They cannot access raw editor input, whole-document payloads, local files, or
remote web content.

The requested screenshot workflow adds a new data surface: pixels from the
editor viewport. Even though pixels are less privileged than raw document data,
they can contain private handwriting or imported document content. The host
therefore needs to own selection, capture, permission checks, diagnostics,
memory limits, and external handoff behavior.

## Goals / Non-Goals
- Goals:
  - Add a user-driven editor region selection mode for screenshot capture.
  - Return bounded PNG capture results to authorized extension widgets.
  - Keep capture data serializable and detached from editor internals.
  - Provide a Gemini web handoff example extension that uses the new API.
  - Preserve the default-deny extension HTML policy for remote content.
- Non-Goals:
  - Continuous screen recording or background screenshot access.
  - Raw stroke/document export through the screenshot API.
  - Automatic Gemini web file input manipulation.
  - Gemini API calls, API key storage, or AI response rendering.
  - Capturing arbitrary desktop windows outside the ModuNote editor surface.

## Decisions
- Decision: Make screenshot capture host-owned and gesture-driven.
  - Reason: Extensions should not observe the editor screen without a visible
    user selection flow.
- Decision: Add a new bridge message such as `capture.requestRegionScreenshot`.
  - Reason: Capture is neither command execution nor state snapshot reading;
    keeping it as a distinct bridge surface makes permission and diagnostics
    clearer.
- Decision: Gate capture with `capture:request:editor.region`.
  - Reason: The capability explicitly describes the privileged data surface and
    prevents existing extensions from receiving screenshots accidentally.
- Decision: Return PNG as serializable metadata plus an image payload reference.
  - Reason: The first implementation can use a `dataUrl` for simplicity, while
    the contract can also carry `captureId`, `mimeType`, dimensions, and source
    metadata for future memory-managed payloads.
- Decision: Keep remote Gemini web outside the extension WebView bridge.
  - Reason: Remote pages must not run inside the trusted extension bridge
    context or inherit ModuNote capabilities.
- Decision: Treat Gemini web upload as a user-mediated handoff in the MVP.
  - Reason: Browser security intentionally blocks arbitrary file-input
    injection; clipboard/download plus opening Gemini is predictable and safe.
- Decision: Keep captured image handoff tied to host-issued capture ids.
  - Reason: Extensions should not be able to pass arbitrary base64 payloads to
    privileged host clipboard helpers; the bridge can reuse the host-owned
    capture result that was returned by the same active widget session.
- Decision: Prefer native image clipboard and report fallback transfer kind.
  - Reason: Gemini paste only works reliably when the OS clipboard contains an
    image object. If a platform implementation is unavailable, the host may
    fall back to a data URL text transfer, but the API response and extension UI
    must say that manual upload may still be needed.

## API Sketch
The TypeScript authoring API should expose a capture namespace:

```ts
type ModuNoteRegionScreenshot = {
  captureId: string;
  mimeType: "image/png";
  width: number;
  height: number;
  dataUrl: string;
  source: "editor";
  pageId?: string;
  documentId?: string;
  createdAt: string;
};

const capture = await moduNote.capture.requestRegionScreenshot({
  source: "editor",
  format: "image/png"
});
```

The external handoff surface should remain narrow:

```ts
const handoff = await moduNote.clipboard.writeImage(capture);
await moduNote.external.openUrl("https://gemini.google.com/app");
```

Both helpers require separate declared capabilities so an extension that can
capture an image does not automatically gain clipboard or external URL access.
The clipboard helper uses `capture.captureId` to resolve the host-owned image
created by the current bridge session; extension-provided `dataUrl` bytes are
not trusted as the transfer source.

## Security / Privacy
- Capture SHALL require foreground user action and visible selection feedback.
- Capture SHALL fail if no editor surface is available, if the selected region
  is empty, or if the encoded image exceeds host-defined size limits.
- Capture results SHALL omit raw strokes, document JSON, filesystem paths, and
  credentials.
- Remote Gemini pages SHALL open outside the trusted extension bridge context.
- Diagnostics SHALL avoid logging captured image payloads or local document
  contents.
- Clipboard handoff SHALL reject unknown or stale capture ids and SHALL NOT
  decode arbitrary extension-supplied image data as privileged host input.

## Validation Strategy
- Unit tests for region normalization, empty/too-large rejection, and payload
  metadata.
- Widget tests for selection overlay lifecycle, cancellation, and successful
  capture request completion.
- Bridge tests for capability checks, malformed requests, disabled extensions,
  and redacted failure diagnostics.
- TypeScript tests for the Gemini assistant extension's capture, preview,
  clipboard/download handoff, and unauthorized API handling.
- OpenSpec validation before implementation and archive.
