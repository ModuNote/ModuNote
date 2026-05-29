// @ts-check

import { copyFile, mkdir } from "node:fs/promises";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const scriptDirectory = dirname(fileURLToPath(import.meta.url));
const clockRoot = resolve(scriptDirectory, "..");
const widgetSource = resolve(clockRoot, "widget", "index.html");
const widgetDestination = resolve(clockRoot, "dist", "widget", "index.html");

/**
 * Copies static clock widget assets into the TypeScript output directory.
 *
 * @returns {Promise<void>} Resolves after assets are copied.
 */
async function copyWidgetAssets() {
  await mkdir(dirname(widgetDestination), { recursive: true });
  await copyFile(widgetSource, widgetDestination);
}

await copyWidgetAssets();
