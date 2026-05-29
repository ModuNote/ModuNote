# ModuNote Extension Template

`modu-note-extension` is a starter workspace for building ModuNote HTML panel extensions. It follows the same basic loop as editor extensions: install dependencies once, build the widget, run tests, and package a `.mnext` archive for in-app import.

## Quick Start

```bash
npm install
npm run build
npm test
npm run package:template
```

The package command writes:

```text
template/build/modunote-extension-template.mnext
```

Import that `.mnext` file from the ModuNote extension manager.

## Workspace Layout

```text
modu-note-extension/
  package.json
  tsconfig.base.json
  template/
    package.json
    tsconfig.json
    widget/index.html
    src/main.ts
    src/panel.ts
    test/panel.test.ts
    scripts/copy-widget-assets.mjs
    scripts/stage-package.mjs
  examples/
    calculator/
      package.json
      widget/index.html
      src/calculator.ts
      src/main.ts
      test/calculator.test.ts
      test/keypad.test.ts
    clock/
      package.json
      widget/index.html
      src/clock.ts
      src/main.ts
      test/clock.test.ts
    a-gemini-screenshot-assistant/
    pomodoro-timer/
    command-timeline-recorder/
```

The root uses npm workspaces so the common commands work from `modu-note-extension/`. The `template/` package is a complete extension that can be copied and renamed for a new extension. `examples/calculator/` is a small reference extension for validating widget layout and button input inside the ModuNote panel host. `examples/clock/` is a minimal timer-driven widget for checking whether JavaScript executes and updates the DOM inside the host. `examples/a-gemini-screenshot-assistant/`, `examples/pomodoro-timer/`, and `examples/command-timeline-recorder/` are maintained examples.

## Development Commands

| Command | Purpose |
| --- | --- |
| `npm install` | Installs TypeScript, Vitest, and the local ModuNote extension API types. |
| `npm run build` | Compiles `template/src/*.ts` into `template/dist/widget` and copies `widget/index.html`. |
| `npm test` | Runs the template unit tests. |
| `npm run build:calculator` | Compiles the calculator example into `examples/calculator/dist/widget`. |
| `npm run test:calculator` | Runs calculator logic and keypad activation tests. |
| `npm run build:clock` | Compiles the clock diagnostic example into `examples/clock/dist/widget`. |
| `npm run test:clock` | Runs clock formatting, rendering, and interval tick tests. |
| `npm run build:gemini` | Compiles the Gemini screenshot assistant example. |
| `npm run test:gemini` | Runs Gemini assistant behavior and button activation tests. |
| `npm run build:pomodoro` | Compiles the Pomodoro timer example. |
| `npm run test:pomodoro` | Runs Pomodoro timer behavior and button activation tests. |
| `npm run build:command` | Compiles the command macro pad example. |
| `npm run test:command` | Runs command macro behavior and button activation tests. |
| `npm run check` | Type-checks scripts, builds, tests, stages, and validates the `.mnext` package. |
| `npm run package:template` | Stages only distributable files and creates a `.mnext` archive. |
| `npm run package:calculator` | Creates `examples/calculator/build/modunote-calculator-example.mnext`. |
| `npm run package:clock` | Creates `examples/clock/build/modunote-clock-example.mnext`. |
| `npm run package:gemini` | Creates `examples/a-gemini-screenshot-assistant/build/modunote-gemini-screenshot-assistant.mnext`. |
| `npm run package:pomodoro` | Creates `examples/pomodoro-timer/build/modunote-pomodoro-timer.mnext`. |
| `npm run package:command` | Creates `examples/command-timeline-recorder/build/modunote-command-timeline-recorder.mnext`. |

## Template Behavior

The starter extension contributes one right-side HTML panel and one widget-owned refresh command. The panel demonstrates the core bridge calls that extension authors usually need first:

- read the current workspace snapshot with `moduNote.state.getSnapshot`
- execute editor history commands with `moduNote.commands.execute`
- receive a widget-owned command through `moduNote.hostCommands.onInvoke`

The distributable archive intentionally contains only `package.json` and `dist/widget/*`. Source files, tests, and `node_modules` stay out of the `.mnext` package.

## Manifest Fields

ModuNote reads extension metadata from the `moduNote` field in `template/package.json`.

```json
{
  "moduNote": {
    "id": "modunote.extension-template",
    "displayName": "Extension Template",
    "engines": {
      "moduNote": "^0.1.0"
    },
    "activationEvents": ["onWorkbenchReady"],
    "contributes": {
      "panels": [
        {
          "id": "modunote.extension-template.panel",
          "title": "Extension Template",
          "placement": "rightPanel",
          "html": "dist/widget/index.html"
        }
      ]
    },
    "capabilities": ["state:read:workspace.snapshot"]
  }
}
```

Current host constraints:

- `engines.moduNote` must be `0.1.0` or `^0.1.0`.
- `activationEvents` currently supports `onWorkbenchReady`.
- stable ids use lowercase words separated by `.`, `_`, or `-`.
- panel placement supports `leftPanel`, `rightPanel`, and `bottomPanel`.
- every declared panel `html` path must exist in the packaged archive.

## Capabilities

Declare only the bridge permissions your extension uses.

| Capability | Allows |
| --- | --- |
| `state:read:workspace.snapshot` | Read filtered workspace metadata such as document id, page id, active tool, revision, undo, and redo state. |
| `events:read:stroke.committed` | Subscribe to public committed stroke events. |
| `commands:execute:editor.history.undo` | Request editor undo. |
| `commands:execute:editor.history.redo` | Request editor redo. |
| `capture:request:editor.region` | Request an editor region screenshot. |
| `clipboard:write:image` | Ask the host to prepare a captured image for clipboard handoff. |
| `external:open:gemini.web` | Ask the host to open the approved Gemini web target. |

The host validates every bridge request against the manifest at runtime.

## Packaging Flow

`npm run package:template` performs three steps:

1. Build TypeScript and copy static HTML into `template/dist/widget`.
2. Stage a clean package in `template/build/package`.
3. Call ModuNote's archive tool:

```bash
cd ../modu_note
dart run tool/package_extension_archive.dart \
  ../modu-note-extension/template/build/package \
  ../modu-note-extension/template/build/modunote-extension-template.mnext
```

The archive tool validates that the manifest is readable, the version is strict SemVer, and declared widget HTML assets exist.

## Existing Examples

The local examples live in:

- `examples/calculator`
- `examples/clock`
- `examples/a-gemini-screenshot-assistant`
- `examples/pomodoro-timer`
- `examples/command-timeline-recorder`

The calculator example renders a numeric display at the top and a four-column keypad below it. Its tests cover pure calculator behavior and pointer-first keypad activation so it can be used to diagnose whether a host resize layer or WebView click delivery is blocking widget input.

The clock example renders the current time and a visible tick counter once per second. If this widget stays on `Waiting for JavaScript` or `Tick 0` after import, the failure is before widget JavaScript execution rather than button click delivery.

Use the Gemini screenshot assistant and command examples when you need screenshots, clipboard handoff, command execution, external URL handoff, or widget-owned command examples. Use the Pomodoro timer example when you need a self-contained countdown widget with no host capabilities.
