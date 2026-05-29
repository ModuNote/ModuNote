import { describe, expect, test, vi } from "vitest";

import type { ModuNoteApi, ModuNoteCommandArguments } from "@modunote/extension-api";
import {
  CommandTimelineRecorder,
  handleRecorderHostCommand,
  recorderRecordCommandId,
  type TimerCancel,
  type TimelineClock,
  type TimelineScheduler
} from "../src/recorder";

/** Deferred promise helper used to control bridge response order. */
type Deferred<T> = {
  readonly promise: Promise<T>;
  readonly resolve: (value: T) => void;
  readonly reject: (error: unknown) => void;
};

/** Captured scheduled replay callback. */
type ScheduledJob = {
  readonly delayMs: number;
  readonly callback: () => void;
  cancelled: boolean;
};

/** Creates a deferred promise for command bridge tests. */
function createDeferred<T>(): Deferred<T> {
  let resolve!: (value: T) => void;
  let reject!: (error: unknown) => void;
  const promise: Promise<T> = new Promise<T>(
    (promiseResolve: (value: T) => void, promiseReject: (error: unknown) => void): void => {
      resolve = promiseResolve;
      reject = promiseReject;
    }
  );
  return { promise, resolve, reject };
}

/** Test clock with manually controlled milliseconds. */
class FakeClock implements TimelineClock {
  private timestampMs: number;

  /** Creates a fake clock at the supplied timestamp. */
  constructor(timestampMs: number = 0) {
    this.timestampMs = timestampMs;
  }

  /** Returns the current fake timestamp. */
  now(): number {
    return this.timestampMs;
  }

  /** Advances the current fake timestamp. */
  advanceBy(milliseconds: number): void {
    this.timestampMs += milliseconds;
  }
}

/** Test scheduler that exposes scheduled callbacks for manual execution. */
class FakeScheduler implements TimelineScheduler {
  readonly jobs: ScheduledJob[] = [];

  /** Captures a scheduled callback without running it automatically. */
  schedule(callback: () => void, delayMs: number): TimerCancel {
    const job: ScheduledJob = { callback, delayMs, cancelled: false };
    this.jobs.push(job);
    return (): void => {
      job.cancelled = true;
    };
  }

  /** Runs a scheduled callback unless it has been cancelled. */
  run(index: number): void {
    const job: ScheduledJob = this.jobs[index];
    if (!job.cancelled) {
      job.callback();
    }
  }
}

/** Creates a minimal ModuNote API mock with command execution control. */
function createApi(
  execute: (commandId: string, args?: ModuNoteCommandArguments) => Promise<Record<string, unknown>>
): ModuNoteApi {
  return {
    commands: {
      execute
    },
    events: {
      subscribe: vi.fn().mockReturnValue({ dispose: vi.fn() })
    },
    hostCommands: {
      onInvoke: vi.fn().mockReturnValue({ dispose: vi.fn() })
    },
    state: {
      getSnapshot: vi.fn().mockResolvedValue({})
    },
    diagnostics: {
      log: vi.fn()
    }
  };
}

describe("CommandTimelineRecorder", () => {
  test("records successful widget command entries", async () => {
    const clock: FakeClock = new FakeClock();
    const api: ModuNoteApi = createApi(vi.fn().mockResolvedValue({}));
    const recorder: CommandTimelineRecorder = new CommandTimelineRecorder(api, clock);

    recorder.record();
    clock.advanceBy(150);
    await recorder.executeUndo();
    recorder.stop();

    expect(api.commands.execute).toHaveBeenCalledWith("editor.history.undo", {});
    expect(recorder.getSnapshot().entries).toEqual([
      {
        elapsedMs: 150,
        commandId: "editor.history.undo",
        arguments: {}
      }
    ]);
    expect(recorder.getSnapshot().canReplay).toBe(true);
  });

  test("preserves invocation elapsed time across delayed bridge responses", async () => {
    const clock: FakeClock = new FakeClock(1000);
    const deferred: Deferred<Record<string, unknown>> = createDeferred();
    const api: ModuNoteApi = createApi(vi.fn().mockReturnValue(deferred.promise));
    const recorder: CommandTimelineRecorder = new CommandTimelineRecorder(api, clock);

    recorder.record();
    clock.advanceBy(75);
    const execution: Promise<void> = recorder.executeRedo();
    clock.advanceBy(5000);
    deferred.resolve({});
    await execution;

    expect(recorder.getSnapshot().entries[0].elapsedMs).toBe(75);
  });

  test("excludes failed live commands from the replayable timeline", async () => {
    const api: ModuNoteApi = createApi(
      vi.fn().mockRejectedValue(new Error("undo unavailable"))
    );
    const recorder: CommandTimelineRecorder = new CommandTimelineRecorder(api);

    recorder.record();
    await recorder.executeUndo();

    const snapshot = recorder.getSnapshot();
    expect(snapshot.entries).toHaveLength(0);
    expect(snapshot.error).toEqual({
      commandId: "editor.history.undo",
      phase: "live",
      message: "undo unavailable"
    });
  });

  test("ignores stale successful responses from previous recording generations", async () => {
    const first: Deferred<Record<string, unknown>> = createDeferred();
    const second: Deferred<Record<string, unknown>> = createDeferred();
    const api: ModuNoteApi = createApi(
      vi
        .fn()
        .mockReturnValueOnce(first.promise)
        .mockReturnValueOnce(second.promise)
    );
    const recorder: CommandTimelineRecorder = new CommandTimelineRecorder(api);

    recorder.record();
    const staleExecution: Promise<void> = recorder.executeUndo();
    recorder.record();
    const currentExecution: Promise<void> = recorder.executeRedo();
    first.resolve({});
    second.resolve({});
    await staleExecution;
    await currentExecution;

    expect(recorder.getSnapshot().entries).toEqual([
      {
        elapsedMs: 0,
        commandId: "editor.history.redo",
        arguments: {}
      }
    ]);
  });

  test("replaces old entries when a new recording starts", async () => {
    const api: ModuNoteApi = createApi(vi.fn().mockResolvedValue({}));
    const recorder: CommandTimelineRecorder = new CommandTimelineRecorder(api);

    recorder.record();
    await recorder.executeUndo();
    recorder.stop();
    recorder.record();
    await recorder.executeRedo();

    expect(recorder.getSnapshot().entries.map((entry) => entry.commandId)).toEqual([
      "editor.history.redo"
    ]);
  });

  test("prevents delayed successes from repopulating a cleared timeline", async () => {
    const deferred: Deferred<Record<string, unknown>> = createDeferred();
    const api: ModuNoteApi = createApi(vi.fn().mockReturnValue(deferred.promise));
    const recorder: CommandTimelineRecorder = new CommandTimelineRecorder(api);

    recorder.record();
    const execution: Promise<void> = recorder.executeUndo();
    recorder.clear();
    deferred.resolve({});
    await execution;

    expect(recorder.getSnapshot().entries).toHaveLength(0);
    expect(recorder.getSnapshot().status).toBe("empty");
  });

  test("schedules replay with recorded elapsed timing", async () => {
    const scheduler: FakeScheduler = new FakeScheduler();
    const executedCommands: string[] = [];
    const api: ModuNoteApi = createApi(async (commandId: string): Promise<Record<string, unknown>> => {
      executedCommands.push(commandId);
      return {};
    });
    const clock: FakeClock = new FakeClock();
    const recorder: CommandTimelineRecorder = new CommandTimelineRecorder(
      api,
      clock,
      scheduler
    );

    recorder.record();
    clock.advanceBy(40);
    await recorder.executeUndo();
    clock.advanceBy(90);
    await recorder.executeRedo();
    recorder.stop();
    recorder.replay();

    expect(scheduler.jobs.map((job: ScheduledJob) => job.delayMs)).toEqual([40, 130]);
    scheduler.run(0);
    scheduler.run(1);
    await Promise.resolve();
    await Promise.resolve();

    expect(executedCommands.slice(-2)).toEqual([
      "editor.history.undo",
      "editor.history.redo"
    ]);
    expect(recorder.getSnapshot().status).toBe("completed");
  });

  test("cancels scheduled replay callbacks on stop", async () => {
    const scheduler: FakeScheduler = new FakeScheduler();
    const api: ModuNoteApi = createApi(vi.fn().mockResolvedValue({}));
    const recorder: CommandTimelineRecorder = new CommandTimelineRecorder(
      api,
      new FakeClock(),
      scheduler
    );

    recorder.record();
    await recorder.executeUndo();
    recorder.stop();
    recorder.replay();
    recorder.stop();
    scheduler.run(0);
    await Promise.resolve();

    expect(api.commands.execute).toHaveBeenCalledTimes(1);
    expect(recorder.getSnapshot().status).toBe("stopped");
  });

  test("marks failed replay entries without deleting recorded entries", async () => {
    const scheduler: FakeScheduler = new FakeScheduler();
    const api: ModuNoteApi = createApi(
      vi
        .fn()
        .mockResolvedValueOnce({})
        .mockRejectedValueOnce(new Error("replay failed"))
    );
    const recorder: CommandTimelineRecorder = new CommandTimelineRecorder(
      api,
      new FakeClock(),
      scheduler
    );

    recorder.record();
    await recorder.executeUndo();
    recorder.stop();
    recorder.replay();
    scheduler.run(0);
    await Promise.resolve();
    await Promise.resolve();

    const snapshot = recorder.getSnapshot();
    expect(snapshot.entries).toHaveLength(1);
    expect(snapshot.replayStatuses).toEqual(["failed"]);
    expect(snapshot.error).toEqual({
      commandId: "editor.history.undo",
      phase: "replay",
      message: "replay failed"
    });
  });

  test("exposes deterministic button state transitions", async () => {
    const api: ModuNoteApi = createApi(vi.fn().mockResolvedValue({}));
    const recorder: CommandTimelineRecorder = new CommandTimelineRecorder(api);

    expect(recorder.getSnapshot()).toMatchObject({
      canRecord: true,
      canStop: false,
      canClear: false,
      canReplay: false
    });

    recorder.record();
    expect(recorder.getSnapshot()).toMatchObject({
      canRecord: false,
      canStop: true,
      canClear: false,
      canReplay: false
    });

    await recorder.executeUndo();
    recorder.stop();
    expect(recorder.getSnapshot()).toMatchObject({
      canRecord: true,
      canStop: false,
      canClear: true,
      canReplay: true
    });

    recorder.clear();
    expect(recorder.getSnapshot()).toMatchObject({
      canRecord: true,
      canStop: false,
      canClear: false,
      canReplay: false
    });
  });

  test("starts recording from the host-delivered widget command", () => {
    const api: ModuNoteApi = createApi(vi.fn().mockResolvedValue({}));
    const recorder: CommandTimelineRecorder = new CommandTimelineRecorder(api);

    const handled: boolean = handleRecorderHostCommand(recorder, {
      commandId: recorderRecordCommandId,
      arguments: {}
    });

    expect(handled).toBe(true);
    expect(recorder.getSnapshot().status).toBe("recording");
  });

  test("ignores unrelated host-delivered widget commands", () => {
    const api: ModuNoteApi = createApi(vi.fn().mockResolvedValue({}));
    const recorder: CommandTimelineRecorder = new CommandTimelineRecorder(api);

    const handled: boolean = handleRecorderHostCommand(recorder, {
      commandId: "other.command",
      arguments: {}
    });

    expect(handled).toBe(false);
    expect(recorder.getSnapshot().status).toBe("empty");
  });
});
