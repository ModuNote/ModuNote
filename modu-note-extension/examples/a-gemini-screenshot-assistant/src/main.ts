import {
  GeminiScreenshotAssistant,
  type GeminiAssistantSnapshot
} from "./assistant.js";

/** DOM nodes required by the Gemini assistant widget. */
type GeminiAssistantDom = {
  readonly selectButton: HTMLButtonElement;
  readonly prepareButton: HTMLButtonElement;
  readonly openButton: HTMLButtonElement;
  readonly clearButton: HTMLButtonElement;
  readonly status: HTMLElement;
  readonly prompt: HTMLElement;
  readonly metadata: HTMLElement;
  readonly error: HTMLElement;
  readonly preview: HTMLImageElement;
};

/** Boots the Gemini screenshot assistant widget. */
function bootstrapGeminiScreenshotAssistant(): void {
  const dom: GeminiAssistantDom | null = readDom();
  if (dom === null) {
    return;
  }
  const assistant: GeminiScreenshotAssistant = new GeminiScreenshotAssistant(moduNote);
  const render = (): void => {
    renderSnapshot(dom, assistant.getSnapshot());
  };
  bindButtonActivation(dom.selectButton, (): void => {
    void assistant.selectRegion().finally(render);
    render();
  });
  bindButtonActivation(dom.prepareButton, (): void => {
    void assistant.prepareImage().finally(render);
    render();
  });
  bindButtonActivation(dom.openButton, (): void => {
    void assistant.openGemini().finally(render);
    render();
  });
  bindButtonActivation(dom.clearButton, (): void => {
    assistant.clear();
    render();
  });
  render();
}

const duplicateActivationWindowMs: number = 500;

/** Binds a button action across pointer and keyboard activation paths. */
export function bindButtonActivation(
  button: HTMLButtonElement,
  activate: () => void
): void {
  let lastPointerActivationAt: number | null = null;
  button.addEventListener("pointerdown", (event: PointerEvent): void => {
    if (button.disabled || event.button > 0) {
      return;
    }
    lastPointerActivationAt = event.timeStamp;
    activate();
  });
  button.addEventListener("click", (event: MouseEvent): void => {
    if (button.disabled || isDuplicatePointerClick(event, lastPointerActivationAt)) {
      return;
    }
    activate();
  });
}

/** Returns whether a click is the browser follow-up to a handled pointer event. */
function isDuplicatePointerClick(
  event: MouseEvent,
  lastPointerActivationAt: number | null
): boolean {
  return (
    lastPointerActivationAt !== null &&
    event.timeStamp >= lastPointerActivationAt &&
    event.timeStamp - lastPointerActivationAt < duplicateActivationWindowMs
  );
}

/** Reads the assistant DOM elements. */
function readDom(): GeminiAssistantDom | null {
  const selectButton: HTMLButtonElement | null =
    document.querySelector<HTMLButtonElement>("#select");
  const prepareButton: HTMLButtonElement | null =
    document.querySelector<HTMLButtonElement>("#prepare");
  const openButton: HTMLButtonElement | null =
    document.querySelector<HTMLButtonElement>("#open");
  const clearButton: HTMLButtonElement | null =
    document.querySelector<HTMLButtonElement>("#clear");
  const status: HTMLElement | null = document.querySelector<HTMLElement>("#status");
  const metadata: HTMLElement | null =
    document.querySelector<HTMLElement>("#metadata");
  const prompt: HTMLElement | null = document.querySelector<HTMLElement>("#prompt");
  const error: HTMLElement | null = document.querySelector<HTMLElement>("#error");
  const preview: HTMLImageElement | null =
    document.querySelector<HTMLImageElement>("#preview");
  if (
    selectButton === null ||
    prepareButton === null ||
    openButton === null ||
    clearButton === null ||
    status === null ||
    prompt === null ||
    metadata === null ||
    error === null ||
    preview === null
  ) {
    return null;
  }
  return {
    selectButton,
    prepareButton,
    openButton,
    clearButton,
    status,
    prompt,
    metadata,
    error,
    preview
  };
}

/** Renders assistant state into the HTML panel. */
function renderSnapshot(dom: GeminiAssistantDom, snapshot: GeminiAssistantSnapshot): void {
  dom.selectButton.disabled = !snapshot.canSelect;
  dom.prepareButton.disabled = !snapshot.canPrepare;
  dom.openButton.disabled = !snapshot.canOpenGemini;
  dom.clearButton.disabled = !snapshot.canClear;
  dom.status.textContent = snapshot.message;
  dom.prompt.textContent = snapshot.prompt ?? "";
  dom.error.textContent = snapshot.error ?? "";
  if (snapshot.capture === null) {
    dom.metadata.textContent = "";
    dom.preview.removeAttribute("src");
    dom.preview.style.display = "none";
    return;
  }
  dom.metadata.textContent = `${snapshot.capture.width} x ${snapshot.capture.height} PNG`;
  dom.preview.src = snapshot.capture.dataUrl;
  dom.preview.style.display = "block";
}

if (typeof document !== "undefined" && typeof moduNote !== "undefined") {
  bootstrapGeminiScreenshotAssistant();
}
