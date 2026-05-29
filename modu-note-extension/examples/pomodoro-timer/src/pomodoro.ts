/** Supported Pomodoro timer modes. */
export type PomodoroMode = "focus" | "shortBreak" | "longBreak";

/** Immutable duration settings in seconds. */
export type PomodoroDurations = {
  readonly focus: number;
  readonly shortBreak: number;
  readonly longBreak: number;
};

/** Immutable user-facing Pomodoro timer state. */
export type PomodoroSnapshot = {
  readonly mode: PomodoroMode;
  readonly isRunning: boolean;
  readonly remainingSeconds: number;
  readonly totalSeconds: number;
  readonly completedFocusSessions: number;
  readonly cycleFocusSessions: number;
  readonly label: string;
  readonly nextLabel: string;
  readonly progress: number;
};

/** Default Pomodoro durations: 25 minute focus, 5 minute break, 15 minute long break. */
export const defaultDurations: PomodoroDurations = {
  focus: 25 * 60,
  shortBreak: 5 * 60,
  longBreak: 15 * 60
};

const longBreakInterval: number = 4;

/** Manages Pomodoro mode transitions and countdown state. */
export class PomodoroTimer {
  private readonly durations: PomodoroDurations;
  private mode: PomodoroMode = "focus";
  private isRunning: boolean = false;
  private remainingSeconds: number;
  private completedFocusSessions: number = 0;

  /** Creates a Pomodoro timer with optional custom durations for tests. */
  constructor(durations: PomodoroDurations = defaultDurations) {
    this.durations = durations;
    this.remainingSeconds = durations.focus;
  }

  /** Returns the current timer state for rendering. */
  getSnapshot(): PomodoroSnapshot {
    const totalSeconds: number = this.durationForMode(this.mode);
    return {
      mode: this.mode,
      isRunning: this.isRunning,
      remainingSeconds: this.remainingSeconds,
      totalSeconds,
      completedFocusSessions: this.completedFocusSessions,
      cycleFocusSessions: this.completedFocusSessions % longBreakInterval,
      label: labelForMode(this.mode),
      nextLabel: labelForMode(this.nextMode()),
      progress:
        totalSeconds === 0
          ? 1
          : (totalSeconds - this.remainingSeconds) / totalSeconds
    };
  }

  /** Starts the countdown. */
  start(): void {
    this.isRunning = true;
  }

  /** Pauses the countdown without changing the current mode. */
  pause(): void {
    this.isRunning = false;
  }

  /** Toggles the countdown between running and paused. */
  toggle(): void {
    this.isRunning = !this.isRunning;
  }

  /** Resets the current mode to its full duration and pauses the countdown. */
  reset(): void {
    this.isRunning = false;
    this.remainingSeconds = this.durationForMode(this.mode);
  }

  /** Switches to a mode manually and pauses at that mode's full duration. */
  setMode(mode: PomodoroMode): void {
    this.mode = mode;
    this.reset();
  }

  /** Advances the countdown by one second when running. */
  tick(): void {
    if (!this.isRunning) {
      return;
    }
    if (this.remainingSeconds > 1) {
      this.remainingSeconds -= 1;
      return;
    }
    this.completeCurrentMode();
  }

  /** Advances the countdown by multiple seconds. */
  advance(seconds: number): void {
    for (let elapsed: number = 0; elapsed < seconds; elapsed += 1) {
      this.tick();
    }
  }

  /** Completes the current mode and moves to the next Pomodoro mode. */
  private completeCurrentMode(): void {
    const nextMode: PomodoroMode = this.nextMode();
    if (this.mode === "focus") {
      this.completedFocusSessions += 1;
    }
    this.mode = nextMode;
    this.remainingSeconds = this.durationForMode(nextMode);
    this.isRunning = false;
  }

  /** Returns the mode that follows the current mode. */
  private nextMode(): PomodoroMode {
    if (this.mode !== "focus") {
      return "focus";
    }
    const nextFocusCount: number = this.completedFocusSessions + 1;
    return nextFocusCount % longBreakInterval === 0 ? "longBreak" : "shortBreak";
  }

  /** Returns the configured duration for a mode. */
  private durationForMode(mode: PomodoroMode): number {
    return this.durations[mode];
  }
}

/** Formats seconds as a stable MM:SS timer string. */
export function formatTime(totalSeconds: number): string {
  const safeSeconds: number = Math.max(0, Math.floor(totalSeconds));
  const minutes: number = Math.floor(safeSeconds / 60);
  const seconds: number = safeSeconds % 60;
  return `${minutes.toString().padStart(2, "0")}:${seconds
    .toString()
    .padStart(2, "0")}`;
}

/** Returns the user-facing label for a timer mode. */
export function labelForMode(mode: PomodoroMode): string {
  switch (mode) {
    case "focus":
      return "Focus";
    case "shortBreak":
      return "Short break";
    case "longBreak":
      return "Long break";
  }
}
