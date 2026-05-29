import type {
  ModuNoteApi,
  ModuNoteCommandArguments,
  ModuNoteHostCommandInvocation
} from "@modunote/extension-api";

/** Widget-owned command id that starts a new macro recording. */
export const recorderRecordCommandId = "command-timeline-recorder.record";

/** Command ids supported by the first command timeline recorder widget. */
export type RecorderCommandId = "editor.history.undo" | "editor.history.redo";

/** Durable command invocation data stored inside one in-memory timeline. */
export type RecordedCommandEntry = {
  readonly elapsedMs: number;
  readonly commandId: RecorderCommandId;
  readonly arguments: ModuNoteCommandArguments;
};

/** Widget status exposed to the DOM layer. */
export type RecorderStatus =
  | "empty"
  | "recording"
  | "stopped"
  | "replaying"
  | "completed";

/** Replay status for one entry during the current replay attempt. */
export type ReplayEntryStatus =
  | "pending"
  | "scheduled"
  | "running"
  | "succeeded"
  | "failed";

/** Command execution error data suitable for user-visible status text. */
export type CommandTimelineError = {
  readonly commandId: RecorderCommandId;
  readonly phase: "live" | "replay";
  readonly message: string;
};

/** Immutable snapshot used by tests and UI rendering. */
export type CommandTimelineSnapshot = {
  readonly entries: readonly RecordedCommandEntry[];
  readonly replayStatuses: readonly ReplayEntryStatus[];
  readonly status: RecorderStatus;
  readonly error: CommandTimelineError | null;
  readonly canRecord: boolean;
  readonly canStop: boolean;
  readonly canClear: boolean;
  readonly canReplay: boolean;
};

/** Clock abstraction used to make elapsed command timing deterministic in tests. */
export interface TimelineClock {
  /** Returns the current monotonic-ish timestamp in milliseconds. */
  now(): number;
}

/** Cancels one scheduled replay callback. */
export type TimerCancel = () => void;

/** Scheduler abstraction used by timeline replay. */
export interface TimelineScheduler {
  /** Schedules one callback after the supplied delay in milliseconds. */
  schedule(callback: () => void, delayMs: number): TimerCancel;
}

/** Browser-backed default clock. */
export class BrowserTimelineClock implements TimelineClock {
  /** Returns `performance.now()` when available, otherwise `Date.now()`. */
  now(): number {
    if (typeof performance !== "undefined") {
      return performance.now();
    }
    return Date.now();
  }
}

/** Browser-backed default replay scheduler. */
export class BrowserTimelineScheduler implements TimelineScheduler {
  /** Schedules callbacks through `setTimeout`. */
  schedule(callback: () => void, delayMs: number): TimerCancel {
    const handle: ReturnType<typeof setTimeout> = setTimeout(
      callback,
      Math.max(0, delayMs)
    );
    return (): void => {
      clearTimeout(handle);
    };
  }
}

/** Coordinates in-memory recording and replay of widget-triggered commands. */
export class CommandTimelineRecorder {
  private readonly api: ModuNoteApi;
  private readonly clock: TimelineClock;
  private readonly scheduler: TimelineScheduler;
  private entries: RecordedCommandEntry[] = [];
  private replayStatuses: ReplayEntryStatus[] = [];
  private status: RecorderStatus = "empty";
  private error: CommandTimelineError | null = null;
  private recordingStartedAtMs: number = 0;
  private recordingGeneration: number = 0;
  private replayGeneration: number = 0;
  private replayCancels: TimerCancel[] = [];

  /** Creates a command timeline recorder over the supplied ModuNote API. */
  constructor(
    api: ModuNoteApi,
    clock: TimelineClock = new BrowserTimelineClock(),
    scheduler: TimelineScheduler = new BrowserTimelineScheduler()
  ) {
    this.api = api;
    this.clock = clock;
    this.scheduler = scheduler;
  }

  /** Returns a read-only snapshot of the current recorder state. */
  getSnapshot(): CommandTimelineSnapshot {
    return {
      entries: this.entries.map(cloneRecordedCommandEntry),
      replayStatuses: [...this.replayStatuses],
      status: this.status,
      error: this.error,
      canRecord: this.status !== "recording" && this.status !== "replaying",
      canStop: this.status === "recording" || this.status === "replaying",
      canClear:
        this.status !== "recording" &&
        this.status !== "replaying" &&
        this.entries.length > 0,
      canReplay: this.status !== "recording" &&
        this.status !== "replaying" &&
        this.entries.length > 0
    };
  }

  /** Starts a new recording generation and replaces any previous timeline. */
  record(): void {
    if (this.status === "replaying") {
      this.cancelReplay("stopped");
    }
    this.entries = [];
    this.replayStatuses = [];
    this.error = null;
    this.recordingGeneration += 1;
    this.recordingStartedAtMs = this.clock.now();
    this.status = "recording";
  }

  /** Stops the active recording or replay without deleting timeline entries. */
  stop(): void {
    if (this.status === "recording") {
      this.status = this.entries.length > 0 ? "stopped" : "empty";
      return;
    }
    if (this.status === "replaying") {
      this.cancelReplay(this.entries.length > 0 ? "stopped" : "empty");
    }
  }

  /** Clears all timeline state and invalidates pending recording responses. */
  clear(): void {
    this.cancelReplay("empty");
    this.recordingGeneration += 1;
    this.entries = [];
    this.replayStatuses = [];
    this.error = null;
    this.status = "empty";
  }

  /** Executes Undo immediately and records it if recording is active. */
  executeUndo(): Promise<void> {
    return this.executeLiveCommand("editor.history.undo", {});
  }

  /** Executes Redo immediately and records it if recording is active. */
  executeRedo(): Promise<void> {
    return this.executeLiveCommand("editor.history.redo", {});
  }

  /** Replays the captured command timeline with recorded elapsed delays. */
  replay(): void {
    if (
      this.status === "recording" ||
      this.status === "replaying" ||
      this.entries.length === 0
    ) {
      return;
    }
    this.cancelReplay(this.status);
    this.error = null;
    this.status = "replaying";
    this.replayStatuses = this.entries.map(() => "scheduled");
    this.replayGeneration += 1;
    const generation: number = this.replayGeneration;
    let remainingEntries: number = this.entries.length;

    this.entries.forEach((entry: RecordedCommandEntry, index: number): void => {
      const cancel: TimerCancel = this.scheduler.schedule((): void => {
        void this.executeReplayCommand(entry, index, generation).finally((): void => {
          remainingEntries -= 1;
          if (remainingEntries === 0 && this.replayGeneration === generation) {
            this.replayCancels = [];
            this.status = "completed";
          }
        });
      }, entry.elapsedMs);
      this.replayCancels.push(cancel);
    });
  }

  private async executeLiveCommand(
    commandId: RecorderCommandId,
    args: ModuNoteCommandArguments
  ): Promise<void> {
    const isRecording: boolean = this.status === "recording";
    const capturedElapsedMs: number = isRecording
      ? this.elapsedSinceRecordingStart()
      : 0;
    const capturedGeneration: number = this.recordingGeneration;
    try {
      await this.api.commands.execute(commandId, args);
      if (
        isRecording &&
        this.recordingGeneration === capturedGeneration &&
        this.status === "recording"
      ) {
        this.entries.push({
          elapsedMs: capturedElapsedMs,
          commandId,
          arguments: cloneCommandArguments(args)
        });
      }
    } catch (error: unknown) {
      this.error = {
        commandId,
        phase: "live",
        message: errorMessage(error)
      };
    }
  }

  private async executeReplayCommand(
    entry: RecordedCommandEntry,
    index: number,
    generation: number
  ): Promise<void> {
    if (this.replayGeneration !== generation || this.status !== "replaying") {
      return;
    }
    this.replayStatuses[index] = "running";
    try {
      await this.api.commands.execute(entry.commandId, entry.arguments);
      if (this.replayGeneration === generation) {
        this.replayStatuses[index] = "succeeded";
      }
    } catch (error: unknown) {
      if (this.replayGeneration === generation) {
        this.replayStatuses[index] = "failed";
        this.error = {
          commandId: entry.commandId,
          phase: "replay",
          message: errorMessage(error)
        };
      }
    }
  }

  private elapsedSinceRecordingStart(): number {
    return Math.max(0, Math.round(this.clock.now() - this.recordingStartedAtMs));
  }

  private cancelReplay(nextStatus: RecorderStatus): void {
    if (this.replayCancels.length === 0 && this.status !== "replaying") {
      return;
    }
    this.replayGeneration += 1;
    this.replayCancels.forEach((cancel: TimerCancel): void => {
      cancel();
    });
    this.replayCancels = [];
    if (this.status === "replaying") {
      this.status = nextStatus;
    }
  }
}

/** Applies a host-delivered widget command to the recorder state. */
export function handleRecorderHostCommand(
  recorder: CommandTimelineRecorder,
  invocation: ModuNoteHostCommandInvocation
): boolean {
  if (invocation.commandId !== recorderRecordCommandId) {
    return false;
  }
  recorder.record();
  return true;
}

/** Returns a cloned command entry to keep timeline snapshots immutable. */
function cloneRecordedCommandEntry(entry: RecordedCommandEntry): RecordedCommandEntry {
  return {
    elapsedMs: entry.elapsedMs,
    commandId: entry.commandId,
    arguments: cloneCommandArguments(entry.arguments)
  };
}

/** Clones structured command arguments without preserving object identity. */
function cloneCommandArguments(args: ModuNoteCommandArguments): ModuNoteCommandArguments {
  return JSON.parse(JSON.stringify(args)) as ModuNoteCommandArguments;
}

/** Converts unknown thrown values into compact user-visible messages. */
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
  return "Command execution failed.";
}
