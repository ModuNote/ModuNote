import { describe, expect, test } from "vitest";

import {
  bindCalculatorKeypad,
  type CalculatorButtonTarget
} from "../src/main";

/** Event listener registry used by the fake calculator button. */
type ListenerMap = {
  readonly pointerdown: Array<(event: Event) => void>;
  readonly click: Array<(event: Event) => void>;
};

/** Test double for a DOM keypad button. */
class FakeButton implements CalculatorButtonTarget {
  readonly dataset: DOMStringMap;
  readonly listeners: ListenerMap = {
    pointerdown: [],
    click: []
  };

  /** Creates a fake button with one calculator key. */
  constructor(key: string) {
    this.dataset = { key } as DOMStringMap;
  }

  /** Registers a fake DOM event listener. */
  addEventListener(
    type: "pointerdown" | "click",
    listener: (event: Event) => void
  ): void {
    this.listeners[type].push(listener);
  }

  /** Dispatches all listeners for one fake DOM event type. */
  dispatch(type: "pointerdown" | "click"): void {
    const event: Event = new Event(type, { cancelable: true });
    for (const listener of this.listeners[type]) {
      listener(event);
    }
  }
}

describe("bindCalculatorKeypad", () => {
  test("activates a key on pointerdown so WebView click delays cannot block input", () => {
    const button: FakeButton = new FakeButton("7");
    const activatedKeys: string[] = [];

    bindCalculatorKeypad([button], (key): void => {
      activatedKeys.push(key);
    });

    button.dispatch("pointerdown");

    expect(activatedKeys).toEqual(["7"]);
  });

  test("deduplicates the click that follows a handled pointerdown", () => {
    const button: FakeButton = new FakeButton("+");
    const activatedKeys: string[] = [];

    bindCalculatorKeypad([button], (key): void => {
      activatedKeys.push(key);
    });

    button.dispatch("pointerdown");
    button.dispatch("click");

    expect(activatedKeys).toEqual(["+"]);
  });

  test("keeps click fallback for keyboard and browser activation paths", () => {
    const button: FakeButton = new FakeButton("=");
    const activatedKeys: string[] = [];

    bindCalculatorKeypad([button], (key): void => {
      activatedKeys.push(key);
    });

    button.dispatch("click");

    expect(activatedKeys).toEqual(["="]);
  });

  test("ignores unknown keypad data keys", () => {
    const button: FakeButton = new FakeButton("unknown");
    const activatedKeys: string[] = [];

    bindCalculatorKeypad([button], (key): void => {
      activatedKeys.push(key);
    });

    button.dispatch("pointerdown");
    button.dispatch("click");

    expect(activatedKeys).toEqual([]);
  });
});
