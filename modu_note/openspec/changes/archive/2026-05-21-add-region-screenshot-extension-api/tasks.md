## 1. Editor Region Capture
- [x] 1.1 Add a host-owned screenshot selection mode to the editor workbench
      with visible drag feedback, cancel behavior, and normalized editor-local
      rectangle output.
- [x] 1.2 Capture the selected visible editor region as bounded PNG bytes
      without exposing raw stroke models, document JSON, or local file paths.
- [x] 1.3 Add typed result and failure models for successful capture, empty
      selection, unavailable editor surface, cancellation, and size-limit
      failures.
- [x] 1.4 Add unit and widget tests for region normalization, cancellation,
      empty selection rejection, successful capture metadata, and size limits.

## 2. Extension Bridge API
- [x] 2.1 Add manifest capability parsing and validation for
      `capture:request:editor.region`.
- [x] 2.2 Add `capture.requestRegionScreenshot` bridge handling with
      capability checks, request validation, structured responses, and redacted
      diagnostics.
- [x] 2.3 Update `@modunote/extension-api` TypeScript declarations with typed
      capture request and response models.
- [x] 2.4 Add narrow external handoff bridge helpers for Gemini web workflows,
      including capability-gated URL opening and image clipboard or download
      preparation.
- [x] 2.4.1 Bind image handoff to host-issued capture ids so the bridge rejects
      unknown or extension-fabricated image payloads.
- [x] 2.4.2 Prefer native image clipboard transfer and return an explicit
      transfer kind when the host must fall back to data URL handoff.
- [x] 2.5 Add bridge and widget-host tests for authorized capture, unauthorized
      capture rejection, malformed payloads, cancellation, disabled extension
      rejection, and external handoff permission checks.

## 3. Gemini Screenshot Assistant Extension
- [x] 3.1 Create `extensions/gemini-screenshot-assistant/` with npm metadata,
      TypeScript config, package-local HTML panel assets, build output, and
      tests.
- [x] 3.2 Add a `moduNote` manifest with a stable extension id, right-panel HTML
      panel, supported engine constraint, and only the capture, clipboard, and
      external URL capabilities needed for the Gemini handoff.
- [x] 3.3 Implement controls for selecting an editor region, previewing the
      captured PNG, preparing the image for paste/upload, and opening Gemini
      web without embedding the remote page inside the trusted extension
      WebView.
- [x] 3.4 Show clear empty, selecting, captured, handoff-ready, cancelled, and
      error states while keeping captured image data in widget memory only.
- [x] 3.4.1 Keep the Gemini open action disabled until image preparation
      succeeds and report the concrete handoff mechanism to the user.
- [x] 3.5 Add TypeScript tests for successful capture preview, cancelled
      capture, bridge failure, clipboard/download preparation, Gemini open
      request, and disabled states.

## 4. Validation
- [x] 4.1 Run the Gemini assistant package build and tests.
- [x] 4.2 Run focused Flutter tests for editor capture selection and extension
      bridge capability behavior.
- [x] 4.2.1 Add regression coverage for rejecting unissued capture ids and for
      native image clipboard channel payloads.
- [x] 4.3 Run `flutter analyze`.
- [x] 4.4 Run `openspec validate add-region-screenshot-extension-api --strict`.
