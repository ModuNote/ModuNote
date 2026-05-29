/** Digit keys supported by the calculator engine. */
export type CalculatorDigit = "0" | "1" | "2" | "3" | "4" | "5" | "6" | "7" | "8" | "9";

/** Arithmetic operations supported by the calculator engine. */
export type CalculatorOperation = "add" | "subtract" | "multiply" | "divide";

/** Calculator button identifiers emitted by the HTML keypad. */
export type CalculatorKey =
  | CalculatorDigit
  | "."
  | "+"
  | "-"
  | "*"
  | "/"
  | "="
  | "clear"
  | "backspace"
  | "sign"
  | "percent";

/** Render-friendly calculator state. */
export type CalculatorState = {
  readonly displayValue: string;
  readonly storedValue: number | null;
  readonly pendingOperation: CalculatorOperation | null;
  readonly errorMessage: string | null;
};

/** Internal mutable state for chained calculator input. */
type CalculatorMemory = {
  currentInput: string;
  storedValue: number | null;
  pendingOperation: CalculatorOperation | null;
  shouldReplaceInput: boolean;
  errorMessage: string | null;
};

/** Maps a keypad operator symbol to an arithmetic operation. */
const operationBySymbol: Readonly<Record<"+" | "-" | "*" | "/", CalculatorOperation>> = {
  "+": "add",
  "-": "subtract",
  "*": "multiply",
  "/": "divide"
};

/** Performs calculator arithmetic without depending on browser APIs. */
export class CalculatorEngine {
  private memory: CalculatorMemory = {
    currentInput: "0",
    storedValue: null,
    pendingOperation: null,
    shouldReplaceInput: false,
    errorMessage: null
  };

  /** Applies one keypad key and returns the updated calculator state. */
  pressKey(key: CalculatorKey): CalculatorState {
    if (isDigit(key)) {
      return this.pressDigit(key);
    }
    if (key === ".") {
      return this.pressDecimal();
    }
    if (key === "+" || key === "-" || key === "*" || key === "/") {
      return this.pressOperation(operationBySymbol[key]);
    }
    if (key === "=") {
      return this.pressEquals();
    }
    if (key === "clear") {
      return this.clear();
    }
    if (key === "backspace") {
      return this.backspace();
    }
    if (key === "sign") {
      return this.toggleSign();
    }
    return this.percent();
  }

  /** Returns a copy of the current calculator state. */
  getState(): CalculatorState {
    return {
      displayValue: this.memory.errorMessage ?? this.memory.currentInput,
      storedValue: this.memory.storedValue,
      pendingOperation: this.memory.pendingOperation,
      errorMessage: this.memory.errorMessage
    };
  }

  /** Appends a numeric digit to the current input. */
  private pressDigit(digit: CalculatorDigit): CalculatorState {
    this.resetErrorIfNeeded();
    if (this.memory.shouldReplaceInput) {
      this.memory.currentInput = digit;
      this.memory.shouldReplaceInput = false;
      return this.getState();
    }
    if (this.memory.currentInput === "0") {
      this.memory.currentInput = digit;
      return this.getState();
    }
    if (this.memory.currentInput === "-0") {
      this.memory.currentInput = `-${digit}`;
      return this.getState();
    }
    this.memory.currentInput = `${this.memory.currentInput}${digit}`;
    return this.getState();
  }

  /** Adds a decimal separator when the current input does not already contain one. */
  private pressDecimal(): CalculatorState {
    this.resetErrorIfNeeded();
    if (this.memory.shouldReplaceInput) {
      this.memory.currentInput = "0.";
      this.memory.shouldReplaceInput = false;
      return this.getState();
    }
    if (!this.memory.currentInput.includes(".")) {
      this.memory.currentInput = `${this.memory.currentInput}.`;
    }
    return this.getState();
  }

  /** Stores or resolves a pending operation, then prepares for the next operand. */
  private pressOperation(operation: CalculatorOperation): CalculatorState {
    this.resetErrorIfNeeded();
    if (
      this.memory.shouldReplaceInput &&
      this.memory.storedValue !== null &&
      this.memory.pendingOperation !== null
    ) {
      this.memory.pendingOperation = operation;
      return this.getState();
    }
    const currentValue: number = Number(this.memory.currentInput);
    if (this.memory.storedValue !== null && this.memory.pendingOperation !== null) {
      const computedValue: number | null = calculate(
        this.memory.storedValue,
        currentValue,
        this.memory.pendingOperation
      );
      if (computedValue === null) {
        return this.fail("Cannot divide by zero");
      }
      this.memory.storedValue = computedValue;
      this.memory.currentInput = formatNumber(computedValue);
    } else {
      this.memory.storedValue = currentValue;
    }
    this.memory.pendingOperation = operation;
    this.memory.shouldReplaceInput = true;
    return this.getState();
  }

  /** Resolves the pending operation using the currently displayed input. */
  private pressEquals(): CalculatorState {
    this.resetErrorIfNeeded();
    if (this.memory.storedValue === null || this.memory.pendingOperation === null) {
      return this.getState();
    }
    const currentValue: number = Number(this.memory.currentInput);
    const computedValue: number | null = calculate(
      this.memory.storedValue,
      currentValue,
      this.memory.pendingOperation
    );
    if (computedValue === null) {
      return this.fail("Cannot divide by zero");
    }
    this.memory.currentInput = formatNumber(computedValue);
    this.memory.storedValue = null;
    this.memory.pendingOperation = null;
    this.memory.shouldReplaceInput = true;
    return this.getState();
  }

  /** Clears all calculator memory. */
  private clear(): CalculatorState {
    this.memory = {
      currentInput: "0",
      storedValue: null,
      pendingOperation: null,
      shouldReplaceInput: false,
      errorMessage: null
    };
    return this.getState();
  }

  /** Removes the last input character while preserving a valid display value. */
  private backspace(): CalculatorState {
    this.resetErrorIfNeeded();
    if (this.memory.shouldReplaceInput) {
      return this.clear();
    }
    if (this.memory.currentInput.length <= 1 || this.memory.currentInput === "-0") {
      this.memory.currentInput = "0";
      return this.getState();
    }
    this.memory.currentInput = this.memory.currentInput.slice(0, -1);
    if (this.memory.currentInput === "-") {
      this.memory.currentInput = "0";
    }
    return this.getState();
  }

  /** Toggles the sign of the current input. */
  private toggleSign(): CalculatorState {
    this.resetErrorIfNeeded();
    if (this.memory.currentInput === "0") {
      return this.getState();
    }
    this.memory.currentInput = this.memory.currentInput.startsWith("-")
      ? this.memory.currentInput.slice(1)
      : `-${this.memory.currentInput}`;
    return this.getState();
  }

  /** Converts the current input to a percentage value. */
  private percent(): CalculatorState {
    this.resetErrorIfNeeded();
    const currentValue: number = Number(this.memory.currentInput) / 100;
    this.memory.currentInput = formatNumber(currentValue);
    return this.getState();
  }

  /** Places the calculator in a recoverable error state. */
  private fail(message: string): CalculatorState {
    this.memory.currentInput = "0";
    this.memory.storedValue = null;
    this.memory.pendingOperation = null;
    this.memory.shouldReplaceInput = true;
    this.memory.errorMessage = message;
    return this.getState();
  }

  /** Clears a previous error before accepting new input. */
  private resetErrorIfNeeded(): void {
    if (this.memory.errorMessage !== null) {
      this.memory.errorMessage = null;
      this.memory.currentInput = "0";
      this.memory.shouldReplaceInput = true;
    }
  }
}

/** Calculates one binary operation, returning null for invalid arithmetic. */
function calculate(
  leftValue: number,
  rightValue: number,
  operation: CalculatorOperation
): number | null {
  if (operation === "add") {
    return leftValue + rightValue;
  }
  if (operation === "subtract") {
    return leftValue - rightValue;
  }
  if (operation === "multiply") {
    return leftValue * rightValue;
  }
  if (rightValue === 0) {
    return null;
  }
  return leftValue / rightValue;
}

/** Formats numbers for a compact calculator display. */
function formatNumber(value: number): string {
  if (!Number.isFinite(value)) {
    return "0";
  }
  return Number.parseFloat(value.toPrecision(12)).toString();
}

/** Returns true when a calculator key is a decimal digit. */
function isDigit(key: CalculatorKey): key is CalculatorDigit {
  return /^[0-9]$/.test(key);
}
