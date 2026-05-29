import {
  CommandTimelineRecorder,
  handleRecorderHostCommand,
  type CommandTimelineError,
  type CommandTimelineSnapshot,
  type RecordedCommandEntry,
  type ReplayEntryStatus
} from "./recorder.js";

/** DOM element set required by the command timeline recorder widget. */
type RecorderDom = {
  readonly recordButton: HTMLButtonElement;
  readonly stopButton: HTMLButtonElement;
  readonly clearButton: HTMLButtonElement;
  readonly replayButton: HTMLButtonElement;
  readonly undoButton: HTMLButtonElement;
  readonly redoButton: HTMLButtonElement;
  readonly status: HTMLElement;
  readonly error: HTMLElement;
  readonly timeline: HTMLOListElement;
};

/** Boots the command timeline recorder against the injected ModuNote bridge. */
function bootstrapCommandTimelineRecorder(): void {
  const dom: RecorderDom | null = readRecorderDom();
  if (dom === null) {
    return;
  }
  const recorder: CommandTimelineRecorder = new CommandTimelineRecorder(moduNote);
  const render = (): void => {
    renderSnapshot(dom, recorder.getSnapshot());
  };
  moduNote.hostCommands.onInvoke((invocation): void => {
    if (handleRecorderHostCommand(recorder, invocation)) {
      render();
    }
  });

  bindButtonActivation(dom.recordButton, (): void => {
    recorder.record();
    render();
  });
  bindButtonActivation(dom.stopButton, (): void => {
    recorder.stop();
    render();
  });
  bindButtonActivation(dom.clearButton, (): void => {
    recorder.clear();
    render();
  });
  bindButtonActivation(dom.replayButton, (): void => {
    recorder.replay();
    render();
    scheduleUiRefresh(render);
  });
  bindButtonActivation(dom.undoButton, (): void => {
    void recorder.executeUndo().finally(render);
  });
  bindButtonActivation(dom.redoButton, (): void => {
    void recorder.executeRedo().finally(render);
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

/** Reads and validates required widget DOM nodes. */
function readRecorderDom(): RecorderDom | null {
  const recordButton: HTMLButtonElement | null =
    document.querySelector<HTMLButtonElement>("#record");
  const stopButton: HTMLButtonElement | null =
    document.querySelector<HTMLButtonElement>("#stop");
  const clearButton: HTMLButtonElement | null =
    document.querySelector<HTMLButtonElement>("#clear");
  const replayButton: HTMLButtonElement | null =
    document.querySelector<HTMLButtonElement>("#replay");
  const undoButton: HTMLButtonElement | null =
    document.querySelector<HTMLButtonElement>("#undo");
  const redoButton: HTMLButtonElement | null =
    document.querySelector<HTMLButtonElement>("#redo");
  const status: HTMLElement | null = document.querySelector<HTMLElement>("#status");
  const error: HTMLElement | null = document.querySelector<HTMLElement>("#error");
  const timeline: HTMLOListElement | null =
    document.querySelector<HTMLOListElement>("#timeline");

  if (
    recordButton === null ||
    stopButton === null ||
    clearButton === null ||
    replayButton === null ||
    undoButton === null ||
    redoButton === null ||
    status === null ||
    error === null ||
    timeline === null
  ) {
    return null;
  }

  return {
    recordButton,
    stopButton,
    clearButton,
    replayButton,
    undoButton,
    redoButton,
    status,
    error,
    timeline
  };
}

/** Renders the recorder state into stable controls and timeline text. */
function renderSnapshot(dom: RecorderDom, snapshot: CommandTimelineSnapshot): void {
  dom.recordButton.disabled = !snapshot.canRecord;
  dom.stopButton.disabled = !snapshot.canStop;
  dom.clearButton.disabled = !snapshot.canClear;
  dom.replayButton.disabled = !snapshot.canReplay;
  dom.undoButton.disabled = snapshot.status === "replaying";
  dom.redoButton.disabled = snapshot.status === "replaying";
  dom.status.textContent = statusText(snapshot);
  dom.error.textContent = errorText(snapshot.error);
  dom.timeline.replaceChildren(
    ...snapshot.entries.map((entry: RecordedCommandEntry, index: number): HTMLLIElement => {
      const item: HTMLLIElement = document.createElement("li");
      const replayStatus: ReplayEntryStatus | undefined = snapshot.replayStatuses[index];
      item.textContent = `${entry.elapsedMs} ms: ${entry.commandId}${replayStatus ? ` (${replayStatus})` : ""}`;
      return item;
    })
  );
}

/** Creates compact status text for the current recorder state. */
function statusText(snapshot: CommandTimelineSnapshot): string {
  switch (snapshot.status) {
    case "recording":
      return `Recording ${snapshot.entries.length} command(s)`;
    case "replaying":
      return `Replaying ${snapshot.entries.length} command(s)`;
    case "completed":
      return `Replay complete: ${snapshot.entries.length} command(s)`;
    case "stopped":
      return `Stopped: ${snapshot.entries.length} command(s) captured`;
    case "empty":
      return "No commands recorded";
  }
}

/** Creates compact error text for live and replay command failures. */
function errorText(error: CommandTimelineError | null): string {
  if (error === null) {
    return "";
  }
  return `${error.phase} ${error.commandId}: ${error.message}`;
}

/** Keeps replay statuses fresh while replay timers and promises complete. */
function scheduleUiRefresh(render: () => void): void {
  const startedAt: number = Date.now();
  const refresh = (): void => {
    render();
    if (Date.now() - startedAt < 30000) {
      window.setTimeout(refresh, 120);
    }
  };
  window.setTimeout(refresh, 120);
}

if (typeof document !== "undefined" && typeof moduNote !== "undefined") {
  bootstrapCommandTimelineRecorder();
}
