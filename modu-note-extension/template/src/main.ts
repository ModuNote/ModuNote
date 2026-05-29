import {
  ExtensionTemplatePanel,
  formatWorkspaceSnapshot,
  type ExtensionTemplatePanelState
} from "./panel.js";

/** DOM element set required by the extension template widget. */
type ExtensionTemplateDom = {
  readonly refreshButton: HTMLButtonElement;
  readonly undoButton: HTMLButtonElement;
  readonly redoButton: HTMLButtonElement;
  readonly status: HTMLElement;
  readonly workspace: HTMLElement;
};

/** Starts the extension template widget after the host bridge is injected. */
function bootstrapExtensionTemplate(): void {
  const dom: ExtensionTemplateDom | null = readDom();
  if (dom === null) {
    return;
  }
  const panel: ExtensionTemplatePanel = new ExtensionTemplatePanel(moduNote);
  const render = (state: ExtensionTemplatePanelState): void => {
    renderPanel(dom, state);
  };
  const refresh = async (): Promise<void> => {
    render(await panel.refreshSnapshot());
  };

  dom.refreshButton.addEventListener("click", (): void => {
    void refresh();
  });
  dom.undoButton.addEventListener("click", (): void => {
    void panel.executeEditorCommand("undo").then(render);
  });
  dom.redoButton.addEventListener("click", (): void => {
    void panel.executeEditorCommand("redo").then(render);
  });
  moduNote.hostCommands.onInvoke((invocation): void => {
    if (invocation.commandId === "modunote.extension-template.refresh") {
      void refresh();
    }
  });
  void refresh();
}

/** Reads and validates required DOM nodes. */
function readDom(): ExtensionTemplateDom | null {
  const refreshButton: HTMLButtonElement | null =
    document.querySelector<HTMLButtonElement>("#refresh");
  const undoButton: HTMLButtonElement | null =
    document.querySelector<HTMLButtonElement>("#undo");
  const redoButton: HTMLButtonElement | null =
    document.querySelector<HTMLButtonElement>("#redo");
  const status: HTMLElement | null = document.querySelector<HTMLElement>("#status");
  const workspace: HTMLElement | null =
    document.querySelector<HTMLElement>("#workspace");
  if (
    refreshButton === null ||
    undoButton === null ||
    redoButton === null ||
    status === null ||
    workspace === null
  ) {
    return null;
  }
  return {
    refreshButton,
    undoButton,
    redoButton,
    status,
    workspace
  };
}

/** Renders panel state into the HTML widget. */
function renderPanel(
  dom: ExtensionTemplateDom,
  state: ExtensionTemplatePanelState
): void {
  dom.status.textContent = state.statusMessage;
  dom.workspace.textContent = formatWorkspaceSnapshot(state.snapshot);
  dom.undoButton.disabled = !state.canUndo;
  dom.redoButton.disabled = !state.canRedo;
}

if (typeof document !== "undefined" && typeof moduNote !== "undefined") {
  bootstrapExtensionTemplate();
}
