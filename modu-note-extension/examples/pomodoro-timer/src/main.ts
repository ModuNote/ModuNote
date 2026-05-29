import {
  formatTime,
  PomodoroTimer,
  type PomodoroMode,
  type PomodoroSnapshot
} from "./pomodoro.js";

/** DOM nodes required by the Pomodoro widget. */
type PomodoroDom = {
  readonly modeButtons: NodeListOf<HTMLButtonElement>;
  readonly toggleButton: HTMLButtonElement;
  readonly resetButton: HTMLButtonElement;
  readonly time: HTMLTimeElement;
  readonly mode: HTMLElement;
  readonly next: HTMLElement;
  readonly sessions: HTMLElement;
  readonly progress: HTMLProgressElement;
};

/** Boots the Pomodoro widget once the HTML document is available. */
function bootstrapPomodoroTimer(): void {
  const dom: PomodoroDom | null = readPomodoroDom();
  if (dom === null) {
    return;
  }
  const timer: PomodoroTimer = new PomodoroTimer();
  let intervalId: number | null = null;
  const render = (): void => {
    renderSnapshot(dom, timer.getSnapshot());
  };
  const stopInterval = (): void => {
    if (intervalId !== null) {
      window.clearInterval(intervalId);
      intervalId = null;
    }
  };
  const syncInterval = (): void => {
    stopInterval();
    if (!timer.getSnapshot().isRunning) {
      return;
    }
    intervalId = window.setInterval((): void => {
      timer.tick();
      render();
      if (!timer.getSnapshot().isRunning) {
        stopInterval();
      }
    }, 1000);
  };

  for (const button of dom.modeButtons) {
    bindButtonActivation(button, (): void => {
      const mode: PomodoroMode | null = readMode(button);
      if (mode === null) {
        return;
      }
      timer.setMode(mode);
      syncInterval();
      render();
    });
  }
  bindButtonActivation(dom.toggleButton, (): void => {
    timer.toggle();
    syncInterval();
    render();
  });
  bindButtonActivation(dom.resetButton, (): void => {
    timer.reset();
    syncInterval();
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

/** Reads and validates required Pomodoro DOM nodes. */
function readPomodoroDom(): PomodoroDom | null {
  const modeButtons: NodeListOf<HTMLButtonElement> =
    document.querySelectorAll<HTMLButtonElement>("[data-mode]");
  const toggleButton: HTMLButtonElement | null =
    document.querySelector<HTMLButtonElement>("#toggle");
  const resetButton: HTMLButtonElement | null =
    document.querySelector<HTMLButtonElement>("#reset");
  const time: HTMLTimeElement | null =
    document.querySelector<HTMLTimeElement>("#time");
  const mode: HTMLElement | null = document.querySelector<HTMLElement>("#mode");
  const next: HTMLElement | null = document.querySelector<HTMLElement>("#next");
  const sessions: HTMLElement | null =
    document.querySelector<HTMLElement>("#sessions");
  const progress: HTMLProgressElement | null =
    document.querySelector<HTMLProgressElement>("#progress");

  if (
    modeButtons.length === 0 ||
    toggleButton === null ||
    resetButton === null ||
    time === null ||
    mode === null ||
    next === null ||
    sessions === null ||
    progress === null
  ) {
    return null;
  }
  return {
    modeButtons,
    toggleButton,
    resetButton,
    time,
    mode,
    next,
    sessions,
    progress
  };
}

/** Renders Pomodoro timer state into the HTML panel. */
function renderSnapshot(dom: PomodoroDom, snapshot: PomodoroSnapshot): void {
  dom.time.textContent = formatTime(snapshot.remainingSeconds);
  dom.time.dateTime = `PT${snapshot.remainingSeconds}S`;
  dom.mode.textContent = snapshot.label;
  dom.next.textContent = `Next: ${snapshot.nextLabel}`;
  dom.sessions.textContent = `${snapshot.completedFocusSessions} completed`;
  dom.progress.value = snapshot.progress;
  dom.toggleButton.textContent = snapshot.isRunning ? "Pause" : "Start";
  for (const button of dom.modeButtons) {
    button.setAttribute(
      "aria-pressed",
      readMode(button) === snapshot.mode ? "true" : "false"
    );
  }
}

/** Reads a Pomodoro mode from a mode button dataset. */
function readMode(button: HTMLButtonElement): PomodoroMode | null {
  const mode: string | undefined = button.dataset.mode;
  if (mode === "focus" || mode === "shortBreak" || mode === "longBreak") {
    return mode;
  }
  return null;
}

if (typeof document !== "undefined") {
  bootstrapPomodoroTimer();
}
