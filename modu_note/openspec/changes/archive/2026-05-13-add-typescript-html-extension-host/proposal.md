# Change: Add TypeScript HTML extension host

## Why
ModuNote already has workbench contribution, editor event runtime, and
JSON-RPC script runtime boundaries, but there is no approved extension package
format or host-owned bridge that lets user-provided HTML widgets safely control
public app commands.

This change defines the first VS Code-inspired extension milestone: local
npm/TypeScript extension packages that contribute HTML widget panels and access
ModuNote through a capability-gated bridge.

## What Changes
- Add a local extension package format based on npm `package.json` with a
  `moduNote` manifest section for identity, activation events, contributions,
  and capabilities.
- Add a TypeScript authoring model with a typed `@modunote/extension-api`
  surface for widget code and extension tests.
- Add project-local `extensions/` side-load discovery for prebuilt extension
  packages without adding a marketplace, remote install flow, or in-app
  `npm install`.
- Add HTML widget panel support so extension packages can render isolated HTML
  surfaces in existing workbench panel slots.
- Add a dedicated extension widget layer that owns extension widget sessions,
  HTML rendering adapters, and bridge injection separately from ordinary
  workbench workspace widgets.
- Add a host-owned extension bridge for command execution, public event
  subscription, lightweight state snapshots, and diagnostics.
- Require extension-contributed commands to declare whether they are handled by
  the host, an active widget session, or a reserved future background runtime.
- Add capability checks so JavaScript can request public system commands only
  when the extension manifest explicitly allows those commands.
- Add a small read-only `state.getSnapshot` bridge surface for approved editor
  and workspace state fields.
- Keep editor mutation authority, event publication, layout ownership, and
  runtime process ownership inside the Flutter host.

## Non-Goals
- No public extension marketplace, signing service, remote extension download,
  or automatic npm dependency installation.
- No full VS Code extension API compatibility.
- No direct access from extension JavaScript to Dart objects, controller
  internals, raw pointer streams, process execution, or unrestricted
  filesystem/network APIs.
- No whole-document dump, raw stroke payload read, or private controller state
  read through the first-stage state snapshot API.
- No free-form docking, persisted custom extension layouts, or detachable
  widget windows.

## Impact
- Affected specs:
  - `extension-host`
  - `workbench-contribution-layer`
  - `editor-event-runtime`
  - `json-rpc-script-runtime`
- Affected code:
  - `lib/extensions/` for package manifest, loader, bridge, and diagnostics
  - `lib/extensions/widgets/` for extension widget sessions and HTML rendering
    adapters
  - `lib/contributions/` for extension-provided contribution adaptation
  - `lib/workbench/workspace/widgets/` only for resolving extension panels into
    host-provided Flutter widgets, not for owning HTML/WebView internals
  - `lib/workbench/workspace/` for command routing from extension bridge calls
  - `runtime_hosts/` only if a later implementation phase enables background
    extension execution through the existing JSON-RPC boundary
  - `test/extensions/`, `test/workbench/`, and architecture tests
