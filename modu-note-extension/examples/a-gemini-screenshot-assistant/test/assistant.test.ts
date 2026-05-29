import { describe, expect, test, vi } from "vitest";

import type { ModuNoteApi, ModuNoteRegionScreenshot } from "@modunote/extension-api";
import { GeminiScreenshotAssistant } from "../src/assistant";

/** Creates a representative PNG capture payload for tests. */
function capture(): ModuNoteRegionScreenshot {
  return {
    captureId: "capture-1",
    mimeType: "image/png",
    width: 24,
    height: 16,
    dataUrl: "data:image/png;base64,AAAA",
    source: "editor",
    documentId: "document-1",
    pageId: "page-1",
    createdAt: "2026-05-21T00:00:00.000Z"
  };
}

/** Creates a minimal ModuNote API mock for assistant tests. */
function createApi(overrides: Partial<ModuNoteApi> = {}): ModuNoteApi {
  return {
    commands: {
      execute: vi.fn().mockResolvedValue({})
    },
    events: {
      subscribe: vi.fn().mockReturnValue({ dispose: vi.fn() })
    },
    hostCommands: {
      onInvoke: vi.fn().mockReturnValue({ dispose: vi.fn() })
    },
    state: {
      getSnapshot: vi.fn().mockResolvedValue({})
    },
    capture: {
      requestRegionScreenshot: vi.fn().mockResolvedValue(capture())
    },
    clipboard: {
      writeImage: vi.fn().mockResolvedValue({
        accepted: true,
        transferKind: "native-image-clipboard",
        requiresManualUpload: false
      })
    },
    external: {
      openUrl: vi.fn().mockResolvedValue({ accepted: true })
    },
    diagnostics: {
      log: vi.fn()
    },
    ...overrides
  };
}

describe("GeminiScreenshotAssistant", () => {
  test("captures and previews a selected region", async () => {
    const api: ModuNoteApi = createApi();
    const assistant: GeminiScreenshotAssistant = new GeminiScreenshotAssistant(api);

    await assistant.selectRegion();

    expect(api.capture.requestRegionScreenshot).toHaveBeenCalledWith({
      source: "editor",
      format: "image/png"
    });
    expect(assistant.getSnapshot()).toMatchObject({
      status: "captured",
      capture: capture(),
      prompt: "Use the attached 24 x 16 note screenshot from note document-1 and explain the key ideas clearly.",
      canPrepare: true,
      canOpenGemini: false
    });
  });

  test("surfaces cancelled capture without retaining stale image data", async () => {
    const api: ModuNoteApi = createApi({
      capture: {
        requestRegionScreenshot: vi.fn().mockRejectedValue({
          code: "capture-cancelled",
          message: "cancelled"
        })
      }
    } as Partial<ModuNoteApi>);
    const assistant: GeminiScreenshotAssistant = new GeminiScreenshotAssistant(api);

    await assistant.selectRegion();

    expect(assistant.getSnapshot()).toMatchObject({
      status: "cancelled",
      capture: null,
      error: "cancelled"
    });
  });

  test("surfaces bridge capture failures as recoverable errors", async () => {
    const api: ModuNoteApi = createApi({
      capture: {
        requestRegionScreenshot: vi.fn().mockRejectedValue(new Error("denied"))
      }
    } as Partial<ModuNoteApi>);
    const assistant: GeminiScreenshotAssistant = new GeminiScreenshotAssistant(api);

    await assistant.selectRegion();

    expect(assistant.getSnapshot()).toMatchObject({
      status: "error",
      capture: null,
      error: "denied"
    });
  });

  test("prepares the captured image for handoff", async () => {
    const api: ModuNoteApi = createApi();
    const assistant: GeminiScreenshotAssistant = new GeminiScreenshotAssistant(api);

    await assistant.selectRegion();
    await assistant.prepareImage();

    expect(api.clipboard.writeImage).toHaveBeenCalledWith(capture());
    expect(assistant.getSnapshot()).toMatchObject({
      status: "handoffReady",
      message: "Image copied. Paste it in Gemini. Prompt is ready.",
      canOpenGemini: true
    });
  });

  test("reports data URL fallback handoff accurately", async () => {
    const api: ModuNoteApi = createApi({
      clipboard: {
        writeImage: vi.fn().mockResolvedValue({
          accepted: true,
          transferKind: "clipboard-data-url",
          requiresManualUpload: true
        })
      }
    } as Partial<ModuNoteApi>);
    const assistant: GeminiScreenshotAssistant = new GeminiScreenshotAssistant(api);

    await assistant.selectRegion();
    await assistant.prepareImage();

    expect(assistant.getSnapshot()).toMatchObject({
      status: "handoffReady",
      message: "Image data URL copied. Use manual upload if paste does not attach an image. Prompt is ready."
    });
  });

  test("keeps the preview visible when image preparation fails", async () => {
    const api: ModuNoteApi = createApi({
      clipboard: {
        writeImage: vi.fn().mockRejectedValue(new Error("clipboard unavailable"))
      }
    } as Partial<ModuNoteApi>);
    const assistant: GeminiScreenshotAssistant = new GeminiScreenshotAssistant(api);

    await assistant.selectRegion();
    await assistant.prepareImage();

    expect(assistant.getSnapshot()).toMatchObject({
      status: "error",
      capture: capture(),
      error: "clipboard unavailable",
      canPrepare: true
    });
  });

  test("opens Gemini through the host external handoff", async () => {
    const api: ModuNoteApi = createApi();
    const assistant: GeminiScreenshotAssistant = new GeminiScreenshotAssistant(api);

    await assistant.selectRegion();
    await assistant.prepareImage();
    await assistant.openGemini();

    expect(api.external.openUrl).toHaveBeenCalledWith(
      "https://gemini.google.com/app"
    );
    expect(assistant.getSnapshot().message).toBe("Gemini opened");
  });

  test("does not open Gemini before the image handoff is prepared", async () => {
    const api: ModuNoteApi = createApi();
    const assistant: GeminiScreenshotAssistant = new GeminiScreenshotAssistant(api);

    await assistant.selectRegion();
    await assistant.openGemini();

    expect(api.external.openUrl).not.toHaveBeenCalled();
    expect(assistant.getSnapshot()).toMatchObject({
      status: "captured",
      canOpenGemini: false
    });
  });

  test("clears captured image and disables handoff controls", async () => {
    const api: ModuNoteApi = createApi();
    const assistant: GeminiScreenshotAssistant = new GeminiScreenshotAssistant(api);

    await assistant.selectRegion();
    assistant.clear();

    expect(assistant.getSnapshot()).toMatchObject({
      status: "empty",
      capture: null,
      canPrepare: false,
      canOpenGemini: false
    });
  });
});
