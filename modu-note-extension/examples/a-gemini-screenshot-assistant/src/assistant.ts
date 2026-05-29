import type {
  ModuNoteApi,
  ModuNoteImageHandoffResult,
  ModuNoteRegionScreenshot
} from "@modunote/extension-api";

/** User-facing assistant status. */
export type GeminiAssistantStatus =
  | "empty"
  | "selecting"
  | "captured"
  | "handoffReady"
  | "cancelled"
  | "error";

/** Immutable snapshot for rendering the assistant widget. */
export type GeminiAssistantSnapshot = {
  readonly status: GeminiAssistantStatus;
  readonly capture: ModuNoteRegionScreenshot | null;
  readonly prompt: string | null;
  readonly message: string;
  readonly error: string | null;
  readonly canSelect: boolean;
  readonly canPrepare: boolean;
  readonly canOpenGemini: boolean;
  readonly canClear: boolean;
};

/** Coordinates capture and Gemini web handoff operations. */
export class GeminiScreenshotAssistant {
  private readonly api: ModuNoteApi;
  private status: GeminiAssistantStatus = "empty";
  private capture: ModuNoteRegionScreenshot | null = null;
  private handoff: ModuNoteImageHandoffResult | null = null;
  private prompt: string | null = null;
  private message: string = "No screenshot captured";
  private error: string | null = null;

  /** Creates a Gemini screenshot assistant. */
  constructor(api: ModuNoteApi) {
    this.api = api;
  }

  /** Returns the current assistant state. */
  getSnapshot(): GeminiAssistantSnapshot {
    return {
      status: this.status,
      capture: this.capture,
      prompt: this.prompt,
      message: this.message,
      error: this.error,
      canSelect: this.status !== "selecting",
      canPrepare: this.capture !== null && this.status !== "selecting",
      canOpenGemini: this.capture !== null && this.status === "handoffReady",
      canClear: this.capture !== null || this.status === "error" || this.status === "cancelled"
    };
  }

  /** Requests a user-selected editor region screenshot from the host. */
  async selectRegion(): Promise<void> {
    this.status = "selecting";
    this.error = null;
    this.message = "Select an editor region";
    try {
      this.capture = await this.api.capture.requestRegionScreenshot({
        source: "editor",
        format: "image/png"
      });
      this.handoff = null;
      this.prompt = promptForCapture(this.capture);
      this.status = "captured";
      this.message = "Screenshot captured. Prepare it before opening Gemini.";
    } catch (error: unknown) {
      this.handoff = null;
      this.prompt = null;
      this.status = isCancellation(error) ? "cancelled" : "error";
      this.error = errorMessage(error);
      this.message = this.status === "cancelled" ? "Capture cancelled" : "Capture failed";
    }
  }

  /** Prepares the captured screenshot for user-mediated Gemini upload. */
  async prepareImage(): Promise<void> {
    const capture: ModuNoteRegionScreenshot | null = this.capture;
    if (capture === null) {
      return;
    }
    this.error = null;
    try {
      this.handoff = await this.api.clipboard.writeImage(capture);
      this.status = "handoffReady";
      this.message = `${handoffMessage(this.handoff)} Prompt is ready.`;
    } catch (error: unknown) {
      this.status = "error";
      this.error = errorMessage(error);
      this.message = "Image preparation failed";
    }
  }

  /** Opens Gemini web through the host external handoff surface. */
  async openGemini(): Promise<void> {
    if (this.capture === null || this.status !== "handoffReady") {
      return;
    }
    this.error = null;
    try {
      await this.api.external.openUrl("https://gemini.google.com/app");
      this.message = "Gemini opened";
    } catch (error: unknown) {
      this.status = "error";
      this.error = errorMessage(error);
      this.message = "Gemini could not be opened";
    }
  }

  /** Clears the in-memory captured screenshot. */
  clear(): void {
    this.capture = null;
    this.handoff = null;
    this.prompt = null;
    this.status = "empty";
    this.error = null;
    this.message = "No screenshot captured";
  }
}

/** Creates a compact prompt paired with the captured note image. */
function promptForCapture(capture: ModuNoteRegionScreenshot): string {
  const location: string =
    capture.documentId === null || capture.documentId === undefined
      ? "this note region"
      : `note ${capture.documentId}`;
  return `Use the attached ${capture.width} x ${capture.height} note screenshot from ${location} and explain the key ideas clearly.`;
}

/** Produces accurate handoff status text for the selected transfer mechanism. */
function handoffMessage(result: ModuNoteImageHandoffResult): string {
  if (result.transferKind === "native-image-clipboard") {
    return "Image copied. Paste it in Gemini.";
  }
  return "Image data URL copied. Use manual upload if paste does not attach an image.";
}

/** Converts unknown thrown values into compact status text. */
function errorMessage(error: unknown): string {
  if (error instanceof Error) {
    return error.message;
  }
  if (
    typeof error === "object" &&
    error !== null &&
    "message" in error &&
    typeof error.message === "string"
  ) {
    return error.message;
  }
  return "Request failed.";
}

/** Returns whether a bridge error represents user cancellation. */
function isCancellation(error: unknown): boolean {
  return (
    typeof error === "object" &&
    error !== null &&
    "code" in error &&
    error.code === "capture-cancelled"
  );
}
