import { describe, expect, test, vi } from "vitest";

import { bindButtonActivation } from "../src/main";

type StoredListener = (event: Event) => void;

/** Minimal button event target used to verify activation binding. */
class FakeButton {
  disabled: boolean = false;
  private readonly listeners: Map<string, StoredListener[]> = new Map();

  /** Stores one event listener by event type. */
  addEventListener(
    type: string,
    listener: EventListenerOrEventListenerObject
  ): void {
    const stored: StoredListener =
      typeof listener === "function"
        ? (event: Event): void => listener(event)
        : (event: Event): void => listener.handleEvent(event);
    const listeners: StoredListener[] = this.listeners.get(type) ?? [];
    listeners.push(stored);
    this.listeners.set(type, listeners);
  }

  /** Dispatches a stored listener event. */
  dispatch(type: string, event: Event): void {
    for (const listener of this.listeners.get(type) ?? []) {
      listener(event);
    }
  }

  /** Returns this fake as a typed HTML button. */
  asButton(): HTMLButtonElement {
    return this as unknown as HTMLButtonElement;
  }
}

/** Creates a minimal pointer event payload. */
function pointerEvent(timeStamp: number, button: number = 0): PointerEvent {
  return { button, timeStamp } as PointerEvent;
}

/** Creates a minimal mouse event payload. */
function mouseEvent(timeStamp: number): MouseEvent {
  return { timeStamp } as MouseEvent;
}

describe("bindButtonActivation", () => {
  test("activates on pointerdown when WebView does not emit click", () => {
    const fakeButton: FakeButton = new FakeButton();
    const activate = vi.fn();

    bindButtonActivation(fakeButton.asButton(), activate);
    fakeButton.dispatch("pointerdown", pointerEvent(10));

    expect(activate).toHaveBeenCalledTimes(1);
  });

  test("deduplicates a browser click following pointer activation", () => {
    const fakeButton: FakeButton = new FakeButton();
    const activate = vi.fn();

    bindButtonActivation(fakeButton.asButton(), activate);
    fakeButton.dispatch("pointerdown", pointerEvent(10));
    fakeButton.dispatch("click", mouseEvent(12));

    expect(activate).toHaveBeenCalledTimes(1);
  });

  test("keeps keyboard click activation available", () => {
    const fakeButton: FakeButton = new FakeButton();
    const activate = vi.fn();

    bindButtonActivation(fakeButton.asButton(), activate);
    fakeButton.dispatch("click", mouseEvent(50));

    expect(activate).toHaveBeenCalledTimes(1);
  });

  test("accepts platform pointerdown events without a changed button", () => {
    const fakeButton: FakeButton = new FakeButton();
    const activate = vi.fn();

    bindButtonActivation(fakeButton.asButton(), activate);
    fakeButton.dispatch("pointerdown", pointerEvent(10, -1));

    expect(activate).toHaveBeenCalledTimes(1);
  });
});
