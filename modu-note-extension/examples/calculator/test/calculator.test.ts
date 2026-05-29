import { describe, expect, test } from "vitest";

import { CalculatorEngine, type CalculatorKey } from "../src/calculator";

/** Presses a sequence of calculator keys and returns the final display value. */
function pressKeys(keys: readonly CalculatorKey[]): string {
  const calculator: CalculatorEngine = new CalculatorEngine();
  for (const key of keys) {
    calculator.pressKey(key);
  }
  return calculator.getState().displayValue;
}

describe("CalculatorEngine", () => {
  test("builds multi-digit input and decimal values", () => {
    expect(pressKeys(["1", "2", ".", "3"])).toBe("12.3");
  });

  test("evaluates chained arithmetic in keypad order", () => {
    expect(pressKeys(["1", "2", "+", "7", "*", "3", "="])).toBe("57");
  });

  test("replaces a pending operation before the next operand is entered", () => {
    expect(pressKeys(["8", "/", "+", "2", "="])).toBe("10");
  });

  test("supports sign, percent, and backspace editing", () => {
    expect(pressKeys(["5", "0", "percent"])).toBe("0.5");
    expect(pressKeys(["9", "sign"])).toBe("-9");
    expect(pressKeys(["1", "2", "backspace"])).toBe("1");
  });

  test("reports division by zero as a recoverable error", () => {
    const calculator: CalculatorEngine = new CalculatorEngine();

    calculator.pressKey("8");
    calculator.pressKey("/");
    calculator.pressKey("0");
    const errorState = calculator.pressKey("=");

    expect(errorState).toMatchObject({
      displayValue: "Cannot divide by zero",
      errorMessage: "Cannot divide by zero"
    });

    calculator.pressKey("4");
    expect(calculator.getState().displayValue).toBe("4");
  });
});
