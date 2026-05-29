import {
  createClockController,
  type ClockController,
  type ClockDom
} from "./clock.js";

/** Starts the clock widget once the HTML document is available. */
function bootstrapClock(): void {
  const dom: ClockDom | null = readClockDom();
  if (dom === null) {
    return;
  }
  const controller: ClockController = createClockController(dom);
  controller.start();
}

/** Reads and validates required clock DOM nodes. */
function readClockDom(): ClockDom | null {
  const time: HTMLTimeElement | null =
    document.querySelector<HTMLTimeElement>("#clock-time");
  const date: HTMLElement | null = document.querySelector<HTMLElement>("#clock-date");
  const tick: HTMLElement | null = document.querySelector<HTMLElement>("#clock-tick");
  const status: HTMLElement | null =
    document.querySelector<HTMLElement>("#clock-status");

  if (time === null || date === null || tick === null || status === null) {
    return null;
  }
  return {
    time,
    date,
    tick,
    status
  };
}

if (typeof document !== "undefined") {
  bootstrapClock();
}
