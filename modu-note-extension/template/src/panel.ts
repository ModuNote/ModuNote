import type {
  ModuNoteApi,
  ModuNoteCommandArguments,
  ModuNoteSnapshot
} from "@modunote/extension-api";

/** Snapshot shown by the template panel. */
export type ExtensionTemplatePanelState = {
  readonly snapshot: ModuNoteSnapshot | null;
  readonly statusMessage: string;
  readonly canUndo: boolean;
  readonly canRedo: boolean;
};

/** Command names supported by the template panel. */
export type ExtensionTemplateCommand = "undo" | "redo";

/** Coordinates workspace snapshot reads and editor command execution. */
export class ExtensionTemplatePanel {
  private readonly api: ModuNoteApi;
  private snapshot: ModuNoteSnapshot | null = null;
  private statusMessage: string = "Ready";

  /** Creates a panel model backed by the ModuNote extension bridge. */
  constructor(api: ModuNoteApi) {
    this.api = api;
  }

  /** Reads the minimal workspace snapshot used by the widget. */
  async refreshSnapshot(
    statusMessage: string = "Workspace snapshot refreshed"
  ): Promise<ExtensionTemplatePanelState> {
    this.snapshot = await this.api.state.getSnapshot({
      fields: [
        "documentId",
        "pageId",
        "documentRevision",
        "activeTool",
        "canUndo",
        "canRedo"
      ]
    });
    this.statusMessage = statusMessage;
    return this.getState();
  }

  /** Executes one editor history command through the typed bridge. */
  async executeEditorCommand(
    command: ExtensionTemplateCommand
  ): Promise<ExtensionTemplatePanelState> {
    const commandId: string =
      command === "undo" ? "editor.history.undo" : "editor.history.redo";
    const args: ModuNoteCommandArguments = {};
    await this.api.commands.execute(commandId, args);
    const statusMessage: string =
      command === "undo" ? "Undo command requested" : "Redo command requested";
    return this.refreshSnapshot(statusMessage);
  }

  /** Returns the current render-friendly state. */
  getState(): ExtensionTemplatePanelState {
    return {
      snapshot: this.snapshot,
      statusMessage: this.statusMessage,
      canUndo: this.snapshot?.canUndo ?? false,
      canRedo: this.snapshot?.canRedo ?? false
    };
  }
}

/** Formats a workspace snapshot for compact panel display. */
export function formatWorkspaceSnapshot(snapshot: ModuNoteSnapshot | null): string {
  if (snapshot === null) {
    return "No workspace snapshot loaded";
  }
  const documentId: string = snapshot.documentId ?? "unknown document";
  const pageId: string = snapshot.pageId ?? "unknown page";
  const revision: string =
    typeof snapshot.documentRevision === "number"
      ? `rev ${snapshot.documentRevision}`
      : "rev unknown";
  const activeTool: string = snapshot.activeTool ?? "idle";
  return `${documentId} / ${pageId} / ${revision} / ${activeTool}`;
}
