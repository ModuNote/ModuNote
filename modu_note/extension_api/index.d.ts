export type ModuNoteCommandArguments = Record<string, unknown>;

export type ModuNoteSnapshotField =
  | "documentId"
  | "pageId"
  | "documentRevision"
  | "activeTool"
  | "canUndo"
  | "canRedo";

export type ModuNoteSnapshot = {
  documentId?: string;
  pageId?: string;
  documentRevision?: number;
  activeTool?: "pen" | "highlighter" | "eraser" | "selection" | "idle";
  canUndo?: boolean;
  canRedo?: boolean;
};

export type ModuNoteRegionScreenshotRequest = {
  source: "editor";
  format: "image/png";
};

export type ModuNoteRegionScreenshot = {
  captureId: string;
  mimeType: "image/png";
  width: number;
  height: number;
  dataUrl: string;
  source: "editor";
  documentId?: string | null;
  pageId?: string | null;
  createdAt: string;
};

export type ModuNoteImageHandoffResult = {
  accepted: boolean;
  transferKind: "native-image-clipboard" | "clipboard-data-url";
  mimeType?: "image/png";
  captureId?: string;
  requiresManualUpload: boolean;
  message?: string;
};

export type ModuNotePublicEvent = {
  eventId: string;
  eventName: string;
  eventVersion: number;
  eventScope: string;
  entityIds: Record<string, string>;
  occurredAt: string;
  source: string;
  documentRevision?: number | null;
  payload: Record<string, unknown>;
};

export type ModuNoteHostCommandInvocation = {
  commandId: string;
  arguments: ModuNoteCommandArguments;
};

export type Disposable = {
  dispose(): void;
};

export type ModuNoteApi = {
  commands: {
    execute(
      commandId: string,
      args?: ModuNoteCommandArguments
    ): Promise<Record<string, unknown>>;
  };
  events: {
    subscribe(
      eventName: string,
      handler: (event: ModuNotePublicEvent) => void
    ): Disposable;
  };
  hostCommands: {
    onInvoke(
      handler: (
        invocation: ModuNoteHostCommandInvocation
      ) => void | Promise<void>
    ): Disposable;
  };
  state: {
    getSnapshot(request: { fields: ModuNoteSnapshotField[] }): Promise<ModuNoteSnapshot>;
  };
  capture: {
    requestRegionScreenshot(
      request: ModuNoteRegionScreenshotRequest
    ): Promise<ModuNoteRegionScreenshot>;
  };
  clipboard: {
    writeImage(image: ModuNoteRegionScreenshot): Promise<ModuNoteImageHandoffResult>;
  };
  external: {
    openUrl(url: string): Promise<Record<string, unknown>>;
  };
  diagnostics: {
    log(message: string): void;
  };
};

declare global {
  const moduNote: ModuNoteApi;
}
