import { describe, expect, test } from "vitest";

import {
  formatTime,
  labelForMode,
  PomodoroTimer,
  type PomodoroDurations
} from "../src/pomodoro";

const testDurations: PomodoroDurations = {
  focus: 3,
  shortBreak: 2,
  longBreak: 4
};

describe("PomodoroTimer", () => {
  test("starts with a full focus session", () => {
    const timer: PomodoroTimer = new PomodoroTimer(testDurations);

    expect(timer.getSnapshot()).toMatchObject({
      mode: "focus",
      isRunning: false,
      remainingSeconds: 3,
      label: "Focus",
      nextLabel: "Short break"
    });
  });

  test("counts down only while running", () => {
    const timer: PomodoroTimer = new PomodoroTimer(testDurations);

    timer.tick();
    expect(timer.getSnapshot().remainingSeconds).toBe(3);

    timer.start();
    timer.tick();

    expect(timer.getSnapshot()).toMatchObject({
      isRunning: true,
      remainingSeconds: 2
    });
  });

  test("moves from focus into a short break after one completed session", () => {
    const timer: PomodoroTimer = new PomodoroTimer(testDurations);

    timer.start();
    timer.advance(3);

    expect(timer.getSnapshot()).toMatchObject({
      mode: "shortBreak",
      isRunning: false,
      remainingSeconds: 2,
      completedFocusSessions: 1,
      nextLabel: "Focus"
    });
  });

  test("moves into a long break after four completed focus sessions", () => {
    const timer: PomodoroTimer = new PomodoroTimer(testDurations);

    for (let session: number = 0; session < 4; session += 1) {
      timer.setMode("focus");
      timer.start();
      timer.advance(3);
    }

    expect(timer.getSnapshot()).toMatchObject({
      mode: "longBreak",
      remainingSeconds: 4,
      completedFocusSessions: 4
    });
  });

  test("resets the current mode without clearing completed sessions", () => {
    const timer: PomodoroTimer = new PomodoroTimer(testDurations);

    timer.start();
    timer.advance(3);
    timer.start();
    timer.tick();
    timer.reset();

    expect(timer.getSnapshot()).toMatchObject({
      mode: "shortBreak",
      isRunning: false,
      remainingSeconds: 2,
      completedFocusSessions: 1
    });
  });
});

describe("Pomodoro formatting helpers", () => {
  test("formats seconds as MM:SS", () => {
    expect(formatTime(1500)).toBe("25:00");
    expect(formatTime(9)).toBe("00:09");
  });

  test("labels all timer modes", () => {
    expect(labelForMode("focus")).toBe("Focus");
    expect(labelForMode("shortBreak")).toBe("Short break");
    expect(labelForMode("longBreak")).toBe("Long break");
  });
});
