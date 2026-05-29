## Context
The extension host can discover packages, persist enablement, and adapt enabled
panel declarations into workbench contribution descriptors. The workbench still
renders the selected auxiliary panel with the first-party inspector placeholder,
so extension descriptors never reach `HtmlExtensionWidgetHost` in production.

## Goals
- Render enabled extension HTML panel descriptors through the existing extension
  widget layer.
- Keep WebView and JavaScript bridge details inside extension widget modules.
- Provide enough bridge host behavior for first-stage widgets to use snapshots,
  diagnostics, public events, and permitted host commands.
- Preserve the current first-party inspector and runtime panels.

## Non-Goals
- Do not introduce full user-driven docking or tab persistence in this change.
- Do not add background extension runtimes.
- Do not allow arbitrary local filesystem or process access from extension
  JavaScript.

## Design
Add a small extension panel rendering boundary under `lib/extensions/widgets/`.
The workbench passes a selected `WorkbenchPanelContributionDescriptor`,
`ExtensionHostController`, and a narrow workspace bridge context into that
boundary. The extension widget layer then:

1. Checks descriptor metadata for `extensionId` and `html`.
2. Finds the enabled `ExtensionPackageManifest` from host state.
3. Finds the matching `ExtensionPanelContribution`.
4. Creates or replaces the active widget session for that extension/panel.
5. Creates an `ExtensionBridge` with:
   - enablement checker from `ExtensionHostController`
   - command executor backed by workbench command routing
   - snapshot reader backed by the current editor/session snapshot
   - public event stream from the editor event runtime when available
   - diagnostic sink that records redacted extension diagnostics
6. Delegates rendering to `ExtensionWidgetResolver` with
   `HtmlExtensionWidgetHost`.

The workbench owns placement and decides which descriptor is selected. The
extension widget layer owns session identity, bridge creation, HTML asset
loading, and concrete WebView rendering.

## Extension Root And Local State Policy
The first-stage extension host remains project-local, but project-local root
resolution must be explicit and sandbox-compatible:

- Development may pass an explicit project root into the host.
- Automatic root discovery must require strong project markers such as
  `pubspec.yaml`, `lib/`, and `extensions/` together; an ancestor that only
  contains `extensions/` is not enough to become the trusted root.
- Inaccessible roots must produce redacted diagnostics instead of crashing.
- The macOS app sandbox must remain representative for Profile and Release
  behavior. Disabling sandboxing is not a product requirement for extension
  rendering.

Extension enablement is local runtime state. The persistence location must be
app-owned or explicitly ignored by source control, and it must not store
extension HTML, document payloads, bridge messages, credentials, or unrelated
absolute filesystem paths.

## Trade-Offs
- Rendering extension panels inside the existing fixed pane layout solves the
  immediate visibility issue with minimal layout churn.
- A later docking proposal can replace the fixed selection surface while
  reusing the same extension panel rendering boundary.
- Replacing an existing session when the same extension panel is rebuilt keeps
  session ownership simple but requires focused tests for duplicate disposal.
