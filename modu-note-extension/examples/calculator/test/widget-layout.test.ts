import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";

import { describe, expect, test } from "vitest";

/** Absolute path to the calculator widget HTML fixture. */
const widgetHtmlPath: string = fileURLToPath(
  new URL("../widget/index.html", import.meta.url)
);

/** Calculator widget HTML used for static layout regression checks. */
const widgetHtml: string = readFileSync(widgetHtmlPath, "utf8");

describe("calculator widget layout", () => {
  test("fits the keypad inside short extension panel viewports", () => {
    expect(widgetHtml).toContain("height: 100vh;");
    expect(widgetHtml).toContain(
      "grid-template-rows: minmax(56px, auto) minmax(0, 1fr);"
    );
    expect(widgetHtml).toContain(
      "grid-template-rows: repeat(5, minmax(0, 1fr));"
    );
    expect(widgetHtml).toContain("min-height: 0;");
    expect(widgetHtml).not.toContain("min-height: 48px;");
  });
});
