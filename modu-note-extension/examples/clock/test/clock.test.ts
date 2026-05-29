import { describe, expect, test, vi } from "vitest";

import {
  createClockController,
  createClockSnapshot,
  renderClockSnapshot,
  type ClockDom
} from "../src/clock";

/** Test double for text-only DOM nodes. */
class FakeTextElement {
  textContent: string | null = null;
}

/** Test double for the widget time node. */
class FakeTimeElement extends FakeTextElement {
  readonly attributes: Map<string, string> = new Map<string, string>();

  /** Stores an attribute value for later assertions. */
  setAttribute(name: string, value: string): void {
    this.attributes.set(name, value);
  }
}

/** Creates a complete fake clock DOM for renderer tests. */
function createFakeDom(): ClockDom {
  return {
    time: new FakeTimeElement(),
    date: new FakeTextElement(),
    tick: new FakeTextElement(),
    status: new FakeTextElement()
  };
}

describe("createClockSnapshot", () => {
  test("formats a deterministic clock snapshot", () => {
    const snapshot = createClockSnapshot(
      new Date("2026-05-29T12:34:56.000Z"),
      {
        locale: "en-US",
        timeZone: "UTC",
        tickCount: 7
      }
    );

    expect(snapshot).toEqual({
      isoTime: "2026-05-29T12:34:56.000Z",
      timeText: "12:34:56",
      dateText: "Fri, May 29, 2026",
      tickText: "Tick 7",
      statusText: "JavaScript timer is running"
    });
  });
});

describe("renderClockSnapshot", () => {
  test("writes visible JS state into DOM targets", () => {
    const dom: ClockDom = createFakeDom();
    const snapshot = createClockSnapshot(
      new Date("2026-05-29T12:34:56.000Z"),
      {
        locale: "en-US",
        timeZone: "UTC",
        tickCount: 1
      }
    );

    renderClockSnapshot(dom, snapshot);

    expect(dom.time.textContent).toBe("12:34:56");
    expect((dom.time as FakeTimeElement).attributes.get("datetime")).toBe(
      "2026-05-29T12:34:56.000Z"
    );
    expect(dom.date.textContent).toBe("Fri, May 29, 2026");
    expect(dom.tick.textContent).toBe("Tick 1");
    expect(dom.status.textContent).toBe("JavaScript timer is running");
  });
});

describe("createClockController", () => {
  test("renders immediately and advances on interval ticks", () => {
    vi.useFakeTimers();
    try {
      const dom: ClockDom = createFakeDom();
      const dates: Date[] = [
        new Date("2026-05-29T12:34:56.000Z"),
        new Date("2026-05-29T12:34:57.000Z")
      ];
      const controller = createClockController(dom, {
        intervalMs: 1000,
        locale: "en-US",
        timeZone: "UTC",
        now: (): Date => dates.shift() ?? new Date("2026-05-29T12:34:58.000Z")
      });

      controller.start();
      expect(dom.time.textContent).toBe("12:34:56");
      expect(dom.tick.textContent).toBe("Tick 1");

      vi.advanceTimersByTime(1000);
      expect(dom.time.textContent).toBe("12:34:57");
      expect(dom.tick.textContent).toBe("Tick 2");

      controller.stop();
    } finally {
      vi.useRealTimers();
    }
  });
});
