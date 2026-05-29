## Context
ModuNote's current architecture already separates editor truth from shell
surfaces:

- `editor_core/` owns handwriting state, commands, and public editor events.
- `workbench-contribution-layer` owns stable panel, command, and toolbar
  contribution descriptors.
- `editor-event-runtime` exposes public event streams suitable for future
  extension observers.
- `json-rpc-script-runtime` provides trusted local Python and JavaScript
  execution for the runtime console, but it is not an extension host.

The requested extension model should feel familiar to VS Code users while
remaining smaller and safer for the current semester scope. The first milestone
therefore focuses on local, prebuilt TypeScript packages that contribute HTML
widgets and call a narrow ModuNote bridge.

## Goals
- Support a VS Code-inspired extension package shape using npm
  `package.json`.
- Let extension authors write widget code in TypeScript and build to static
  HTML/JavaScript assets.
- Let extension widgets invoke approved public ModuNote commands such as
  history, tool, page, or future document actions.
- Let extension widgets subscribe to public editor events without receiving raw
  pointer samples or internal signals.
- Reuse the existing workbench contribution, layout, and command boundaries.
- Keep invalid or failed extensions isolated from the editor session.

## Non-Goals
- Full VS Code API compatibility.
- Marketplace installation, extension signing, or dependency resolution inside
  ModuNote.
- Arbitrary Node.js background extension execution in the first implementation
  milestone.
- Direct extension access to private Dart objects, controller methods, process
  handles, raw input traces, or unrestricted filesystem/network APIs.

## Decisions

### Package Format
Use npm `package.json` as the extension package manifest, with ModuNote-specific
metadata under a `moduNote` key. This is close enough to VS Code's model for
extension authors while keeping the host parser focused on ModuNote fields.

Example package shape:

```json
{
  "name": "modunote-lecture-timer",
  "version": "0.1.0",
  "type": "module",
  "scripts": {
    "build": "tsc -p tsconfig.json",
    "test": "vitest run"
  },
  "moduNote": {
    "id": "modunote.lecture-timer",
    "displayName": "Lecture Timer",
    "engines": {
      "moduNote": "^0.1.0"
    },
    "activationEvents": ["onWorkbenchReady"],
    "contributes": {
      "panels": [
        {
          "id": "modunote.lecture-timer.panel",
          "title": "Lecture Timer",
          "placement": "rightPanel",
          "html": "dist/widget/index.html"
        }
      ],
      "commands": [
        {
          "command": "lecture-timer.start",
          "title": "Start Timer",
          "handler": "widget"
        }
      ]
    },
    "capabilities": [
      "commands:execute:editor.history.undo",
      "commands:execute:editor.history.redo",
      "events:read:stroke.committed",
      "state:read:workspace.snapshot"
    ]
  },
  "devDependencies": {
    "@modunote/extension-api": "workspace:*",
    "typescript": "^5.0.0"
  }
}
```

The app loads prebuilt assets only. It does not run `npm install` or `npm run
build` during normal extension loading.

For the first milestone, the extension host scans only the project-local
`extensions/` directory under the active ModuNote project root. User-data
extension directories, remote package locations, and per-platform global
extension folders require a later proposal.

### TypeScript API
Provide a small typed authoring package, `@modunote/extension-api`, that
describes the browser-visible bridge:

```ts
await moduNote.commands.execute("editor.history.undo");

const disposable = moduNote.events.subscribe("stroke.committed", (event) => {
  console.log(event.payload);
});

const snapshot = await moduNote.state.getSnapshot({
  fields: ["activeTool", "documentId", "pageId", "documentRevision"]
});

moduNote.diagnostics.log("Timer started");
```

The API package is an authoring contract. The Flutter host remains the source
of truth for command routing and capability checks.

### HTML Widget Isolation
Render extension panel HTML through a dedicated host widget that loads files
from the extension package root. The implementation may use a WebView package
or a platform-specific HTML view adapter, but the public extension contract must
stay independent of the concrete rendering package.

The HTML context receives only the ModuNote bridge. It must not receive Dart
controller instances, runtime process handles, or direct file handles.

### Extension Widget Layer
Keep extension widget hosting in a dedicated layer under `lib/extensions/widgets/`.
This layer owns:

- extension widget session identity and disposal
- validated HTML asset resolution for widget panels
- bridge injection into the HTML context
- concrete HTML/WebView adapter implementation
- widget-level load, ready, failure, and stale-message diagnostics

Workbench widgets consume this layer through a resolver or factory that returns
a Flutter `Widget` for a selected extension panel contribution. Workbench
workspace widgets must not import concrete WebView packages, hold extension
widget sessions, or inject bridge JavaScript directly.

Target structure:

```text
lib/extensions/
  manifest/
  host/
  bridge/
  widgets/
    extension_widget_host.dart
    html_extension_widget_host.dart
    extension_widget_session.dart
```

### Bridge Protocol
Use a structured request/response envelope between widget JavaScript and the
Flutter host:

```json
{
  "requestId": "req-1",
  "extensionId": "modunote.lecture-timer",
  "type": "command.execute",
  "payload": {
    "commandId": "editor.history.undo",
    "arguments": {}
  }
}
```

The host validates:

1. The extension is active.
2. The message type is supported.
3. The requested command, event, or state field is declared in `capabilities`.
4. State snapshot fields are part of the host allowlist for this milestone.
5. The command maps to a public workbench command route when the request targets
   a host-owned command.

Rejected calls return a structured bridge error and must not mutate editor
state.

### Identifier Rules
Extension identifiers, contribution identifiers, command identifiers, and
capability command targets follow the existing workbench stable identifier
pattern: lowercase segments separated by `.`, `_`, or `-`. For example,
`lecture-timer.start` is valid, while `lectureTimer.start` is rejected.

### Command Access
JavaScript can request public commands, but it cannot call private Dart methods.
The bridge maps approved `command.execute` messages into the existing
workbench/session command path. This preserves controller-owned editor truth and
keeps future command palette, toolbar, and extension calls on the same route.

Extension-contributed commands declare a handler owner:

- `host`: the command id must map to an existing public host command and is
  executed through the workbench/session command path.
- `widget`: the host dispatches the command invocation to the owning active HTML
  widget session. If no widget session is active, execution fails with a
  structured error.
- `background`: reserved for a future extension runtime proposal and rejected in
  this milestone.

This keeps v1 usable for widget-driven commands without implying arbitrary
background Node.js execution.

### Event Access
Extension widgets subscribe only to public editor events from
`editor-event-runtime`. Raw traces and internal signals remain unavailable by
default because they are high-volume and can expose private input details.

### State Snapshot Access
The first-stage state bridge supports a small read-only `state.getSnapshot`
surface for fields that are already suitable for shell-level observation:

```ts
type ModuNoteSnapshot = {
  documentId?: string;
  pageId?: string;
  documentRevision?: number;
  activeTool?: "pen" | "highlighter" | "eraser" | "selection";
  canUndo?: boolean;
  canRedo?: boolean;
};
```

The bridge filters requested fields by capability and must not expose raw
strokes, raw pointer samples, private controller objects, local filesystem
paths, or a whole-document payload.

### Runtime Relationship
The existing JSON-RPC script runtime remains the runtime console execution path,
not the extension host. This change may reserve a later phase for background
extension execution, but the first implementation should prove the package,
HTML panel, command bridge, and public event subscription paths first.

## Risks
- **WebView dependency leakage:** Keep concrete WebView imports inside an
  extension widget adapter folder and guard this with architecture tests.
- **Overbroad command exposure:** Require explicit capability declarations and
  route only public commands.
- **Ambiguous extension command ownership:** Require every contributed command
  to declare `host`, `widget`, or reserved `background` handling.
- **Snapshot data creep:** Keep snapshot fields allowlisted and capability-gated
  instead of exposing document or controller objects.
- **Extension package drift:** Validate package manifests and reject unsupported
  engine ranges or missing built assets before registration.
- **Scope creep toward marketplace behavior:** Keep side-load local and require
  a later proposal for signing, remote install, or package discovery.

## Open Questions
- Should a disabled/failed extension list be visible in the first UI milestone,
  or is diagnostic logging enough until an extension manager screen exists?
