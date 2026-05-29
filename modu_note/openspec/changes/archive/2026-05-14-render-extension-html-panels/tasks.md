## 1. Extension Panel Rendering
- [x] 1.1 Add an extension widget-layer renderer that accepts a workbench panel
      descriptor and host context without exposing WebView types to workspace
      widgets.
- [x] 1.2 Resolve descriptor metadata to an enabled extension package and panel
      contribution.
- [x] 1.3 Create and dispose widget sessions and bridges when an extension panel
      is mounted, replaced, disabled, or unmounted.
- [x] 1.4 Delegate validated HTML rendering to `HtmlExtensionWidgetHost`.

## 2. Bridge Host Context
- [x] 2.1 Provide a bridge command executor for supported public host commands.
- [x] 2.2 Provide a snapshot reader for approved workspace snapshot fields.
- [x] 2.3 Connect public editor event delivery when an event stream is
      available.
- [x] 2.4 Record redacted diagnostics from rendered widgets.

## 3. Workbench Integration
- [x] 3.1 Detect extension panel descriptors in the selected auxiliary or
      bottom panel slot.
- [x] 3.2 Render first-party panels through their existing paths and extension
      panels through the extension widget layer.
- [x] 3.3 Preserve first-party inspector visibility when no extension panel is
      selected.
- [x] 3.4 Keep compact layout behavior unchanged.

## 4. Validation
- [x] 4.1 Add widget tests proving a discovered enabled extension panel renders
      through the HTML widget host.
- [x] 4.2 Add tests proving disabled or unresolved extension panels do not
      create live widget sessions.
- [x] 4.3 Add bridge tests for snapshot reads, diagnostics, and permitted host
      command execution from rendered panels.
- [x] 4.4 Add extension host tests proving default root resolution rejects
      `extensions/`-only ancestor directories and reports inaccessible roots as
      diagnostics.
- [x] 4.5 Add validation for local enablement state so generated runtime files
      are app-owned or source-control-ignored.
- [x] 4.6 Verify macOS Profile and Release behavior does not depend on disabling
      the app sandbox.
- [x] 4.7 Run focused extension host, extension widget, workspace contribution,
      workspace widget, and architecture tests.
- [x] 4.8 Run `flutter analyze`.
- [x] 4.9 Run `openspec validate render-extension-html-panels --strict`.
