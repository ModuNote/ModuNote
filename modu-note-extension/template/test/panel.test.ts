import { describe, expect, test, vi } from "vitest";

import type { Disposable, ModuNoteApi } from "@modunote/extension-api";
import {
  ExtensionTemplatePanel,
  formatWorkspaceSnapshot
} from "../src/panel";

/** Creates a ModuNote API mock for template panel tests. */
function createApi(): ModuNoteApi {
  const disposable: Disposable = { dispose: vi.fn() };
  return {
    commands: {
      execute: vi.fn().mockResolvedValue({})
    },
    events: {
      subscribe: vi.fn().mockReturnValue(disposable)
    },
    hostCommands: {
      onInvoke: vi.fn().mockReturnValue(disposable)
    },
    state: {
      getSnapshot: vi.fn().mockResolvedValue({
        documentId: "document-1",
        pageId: "page-1",
        documentRevision: 7,
        activeTool: "pen",
        canUndo: true,
        canRedo: false
      })
    },
    capture: {
      requestRegionScreenshot: vi.fn()
    },
    clipboard: {
      writeImage: vi.fn()
    },
    external: {
      openUrl: vi.fn()
    },
    diagnostics: {
      log: vi.fn()
    }
  };
}

describe("ExtensionTemplatePanel", () => {
  test("reads the workspace snapshot required by the template panel", async () => {
    const api: ModuNoteApi = createApi();
    const panel: ExtensionTemplatePanel = new ExtensionTemplatePanel(api);

    const state = await panel.refreshSnapshot();

    expect(api.state.getSnapshot).toHaveBeenCalledWith({
      fields: [
        "documentId",
        "pageId",
        "documentRevision",
        "activeTool",
        "canUndo",
        "canRedo"
      ]
    });
    expect(state).toMatchObject({
      statusMessage: "Workspace snapshot refreshed",
      canUndo: true,
      canRedo: false
    });
  });

  test("routes editor history commands through declared command capabilities", async () => {
    const api: ModuNoteApi = createApi();
    const panel: ExtensionTemplatePanel = new ExtensionTemplatePanel(api);

    await panel.executeEditorCommand("undo");
    await panel.executeEditorCommand("redo");

    expect(api.commands.execute).toHaveBeenNthCalledWith(
      1,
      "editor.history.undo",
      {}
    );
    expect(api.commands.execute).toHaveBeenNthCalledWith(
      2,
      "editor.history.redo",
      {}
    );
    expect(panel.getState().statusMessage).toBe("Redo command requested");
  });

  test("formats unloaded and loaded workspace snapshots", () => {
    expect(formatWorkspaceSnapshot(null)).toBe("No workspace snapshot loaded");
    expect(
      formatWorkspaceSnapshot({
        documentId: "document-1",
        pageId: "page-1",
        documentRevision: 3,
        activeTool: "highlighter"
      })
    ).toBe("document-1 / page-1 / rev 3 / highlighter");
  });
});
