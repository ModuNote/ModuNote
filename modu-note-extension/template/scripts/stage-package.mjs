// @ts-check

import { cp, mkdir, readFile, rm, writeFile } from "node:fs/promises";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";

/**
 * @typedef {object} TemplatePackageJson
 * @property {string} name
 * @property {string} version
 * @property {string} type
 * @property {Record<string, unknown>} moduNote
 */

/**
 * @typedef {object} DistributionPackageJson
 * @property {string} name
 * @property {string} version
 * @property {string} type
 * @property {Record<string, unknown>} moduNote
 */

const scriptDirectory = dirname(fileURLToPath(import.meta.url));
const templateRoot = resolve(scriptDirectory, "..");
const packageSource = resolve(templateRoot, "package.json");
const widgetBuildSource = resolve(templateRoot, "dist", "widget");
const packageBuildRoot = resolve(templateRoot, "build", "package");
const packageBuildWidgetRoot = resolve(packageBuildRoot, "dist", "widget");

/**
 * Creates a distributable package manifest without development-only metadata.
 *
 * @returns {Promise<DistributionPackageJson>} Sanitized package metadata.
 */
async function createDistributionManifest() {
  const packageJson = /** @type {TemplatePackageJson} */ (
    JSON.parse(await readFile(packageSource, "utf8"))
  );
  return {
    name: packageJson.name,
    version: packageJson.version,
    type: packageJson.type,
    moduNote: packageJson.moduNote
  };
}

/**
 * Stages the built extension files used by `.mnext` archive packaging.
 *
 * @returns {Promise<void>} Resolves after the staging directory is ready.
 */
async function stagePackage() {
  await rm(packageBuildRoot, { recursive: true, force: true });
  await mkdir(packageBuildRoot, { recursive: true });
  await writeFile(
    resolve(packageBuildRoot, "package.json"),
    `${JSON.stringify(await createDistributionManifest(), null, 2)}\n`
  );
  await cp(widgetBuildSource, packageBuildWidgetRoot, { recursive: true });
}

await stagePackage();
