import {
  CalculatorEngine,
  type CalculatorKey,
  type CalculatorState
} from "./calculator.js";

/** DOM element set required by the calculator widget. */
type CalculatorDom = {
  readonly display: HTMLElement;
  readonly status: HTMLElement;
  readonly buttons: readonly HTMLButtonElement[];
};

/** Function invoked when a calculator button is activated. */
export type CalculatorActivationHandler = (key: CalculatorKey) => void;

/** Minimal event target contract used by calculator button binding tests. */
export type CalculatorButtonTarget = {
  readonly dataset: DOMStringMap;
  addEventListener(
    type: "pointerdown" | "click",
    listener: (event: Event) => void
  ): void;
};

/** Starts the calculator widget after the document is ready. */
function bootstrapCalculator(): void {
  const dom: CalculatorDom | null = readDom();
  if (dom === null) {
    return;
  }
  const calculator: CalculatorEngine = new CalculatorEngine();
  const render = (state: CalculatorState): void => {
    dom.display.textContent = state.displayValue;
    dom.status.textContent = formatStatus(state);
  };

  bindCalculatorKeypad(dom.buttons, (key: CalculatorKey): void => {
    render(calculator.pressKey(key));
  });
  render(calculator.getState());
}

/**
 * Binds keypad buttons with pointer-first activation and click fallback.
 *
 * Some embedded WebView layers can delay or suppress click delivery while resize
 * handles compete for gestures. Handling pointerdown first keeps the calculator
 * useful in that host while the click path keeps keyboard and browser fallback
 * behavior intact.
 */
export function bindCalculatorKeypad(
  buttons: readonly CalculatorButtonTarget[],
  onActivate: CalculatorActivationHandler
): void {
  for (const button of buttons) {
    let pointerHandled: boolean = false;
    const key: CalculatorKey | null = readCalculatorKey(button);
    if (key === null) {
      continue;
    }
    button.addEventListener("pointerdown", (event: Event): void => {
      pointerHandled = true;
      event.preventDefault();
      onActivate(key);
    });
    button.addEventListener("click", (): void => {
      if (pointerHandled) {
        pointerHandled = false;
        return;
      }
      onActivate(key);
    });
  }
}

/** Reads and validates required DOM nodes. */
function readDom(): CalculatorDom | null {
  const display: HTMLElement | null = document.querySelector<HTMLElement>("#display");
  const status: HTMLElement | null = document.querySelector<HTMLElement>("#status");
  const buttons: HTMLButtonElement[] = Array.from(
    document.querySelectorAll<HTMLButtonElement>("[data-key]")
  );
  if (display === null || status === null || buttons.length === 0) {
    return null;
  }
  return {
    display,
    status,
    buttons
  };
}

/** Reads a typed calculator key from a keypad button. */
function readCalculatorKey(button: CalculatorButtonTarget): CalculatorKey | null {
  const key: string | undefined = button.dataset.key;
  if (
    key === "0" ||
    key === "1" ||
    key === "2" ||
    key === "3" ||
    key === "4" ||
    key === "5" ||
    key === "6" ||
    key === "7" ||
    key === "8" ||
    key === "9" ||
    key === "." ||
    key === "+" ||
    key === "-" ||
    key === "*" ||
    key === "/" ||
    key === "=" ||
    key === "clear" ||
    key === "backspace" ||
    key === "sign" ||
    key === "percent"
  ) {
    return key;
  }
  return null;
}

/** Formats calculator status text for the display footer. */
function formatStatus(state: CalculatorState): string {
  if (state.errorMessage !== null) {
    return state.errorMessage;
  }
  if (state.pendingOperation === null) {
    return "Ready";
  }
  const operationText: string =
    state.pendingOperation === "add"
      ? "+"
      : state.pendingOperation === "subtract"
        ? "-"
        : state.pendingOperation === "multiply"
          ? "*"
          : "/";
  return `${state.storedValue ?? 0} ${operationText}`;
}

if (typeof document !== "undefined") {
  bootstrapCalculator();
}
