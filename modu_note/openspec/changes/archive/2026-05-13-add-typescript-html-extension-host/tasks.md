## 1. Package Model
- [x] 1.1 Define typed Dart models for npm `package.json` extension metadata,
      including `moduNote.id`, `displayName`, `engines`, `activationEvents`,
      `contributes`, and `capabilities`.
- [x] 1.2 Add manifest parsing and validation tests for valid packages,
      missing ModuNote metadata, duplicate contribution identifiers,
      unsupported activation events, invalid capability strings, and missing
      HTML assets.
- [x] 1.3 Add path normalization tests that prevent extension asset paths from
      escaping the extension package root.
- [x] 1.4 Add identifier validation tests proving mixed-case extension ids,
      contribution ids, command ids, and command capability targets are rejected
      under the existing stable identifier rules.

## 2. Extension Discovery and Lifecycle
- [x] 2.1 Add a local extension discovery service for prebuilt side-loaded
      extension package directories under the project-local `extensions/`
      directory.
- [x] 2.2 Add lifecycle state models for discovered, active, rejected, and
      failed extensions with redacted diagnostics.
- [x] 2.3 Add tests proving one invalid extension does not block valid
      extension registration.
- [x] 2.4 Add tests proving user-data, global, remote, and path-escaped
      extension roots are not scanned in the first milestone.

## 3. Contribution Integration
- [x] 3.1 Adapt manifest-declared panels and commands into existing workbench
      contribution descriptors without exposing extension runtime internals.
- [x] 3.2 Add deterministic ordering rules for first-party and extension
      contributions.
- [x] 3.3 Add tests for extension panel selection in right-panel and
      bottom-panel placement.
- [x] 3.4 Add command-handler validation for `host`, `widget`, and reserved
      `background` command declarations.

## 4. HTML Widget Host
- [x] 4.1 Add a dedicated `lib/extensions/widgets/` layer for extension widget
      sessions, widget host interfaces, and concrete HTML rendering adapters.
- [x] 4.2 Add a concrete HTML widget host behind a package-agnostic interface.
- [x] 4.3 Load extension HTML assets only from validated package paths.
- [x] 4.4 Inject the minimal ModuNote bridge into the widget context from the
      extension widget layer.
- [x] 4.5 Add a workbench-facing resolver or factory that turns a selected
      extension panel contribution into a Flutter widget without exposing
      WebView or bridge internals to workbench workspace widgets.
- [x] 4.6 Add widget tests or adapter tests for ready, load failure, and bridge
      initialization states.

## 5. Bridge and Permissions
- [x] 5.1 Define typed bridge request, response, event, and error envelopes.
- [x] 5.2 Implement `command.execute` routing through the workbench/session
      command path with capability checks.
- [x] 5.3 Implement public event subscription and unsubscription with
      capability checks.
- [x] 5.4 Implement diagnostic logging from extension widgets with extension id
      attribution and redaction.
- [x] 5.5 Implement capability-gated `state.getSnapshot` for the approved
      first-stage editor/workspace fields.
- [x] 5.6 Add tests proving unauthorized command, event, and state requests are rejected
      without mutating editor state.
- [x] 5.7 Add tests proving widget-owned commands dispatch to an active widget
      session and fail with a structured error when no widget session is active.

## 6. TypeScript Authoring Surface
- [x] 6.1 Add a local `@modunote/extension-api` TypeScript declaration package
      or template containing the supported widget bridge API.
- [x] 6.2 Add a sample npm/TypeScript extension package that builds to static
      HTML widget assets.
- [x] 6.3 Add sample extension tests for command execution, event subscription,
      and diagnostics using a mocked bridge.

## 7. Architecture and Validation
- [x] 7.1 Add architecture tests that keep extension host code out of
      `editor_core/` and keep concrete HTML/WebView dependencies inside the
      extension widget adapter boundary.
- [x] 7.2 Add architecture tests proving workbench workspace widgets depend on
      extension widget host interfaces or resolvers rather than concrete
      HTML/WebView adapters.
- [x] 7.3 Run focused extension, contribution, event runtime, workspace widget,
      and architecture tests.
- [x] 7.4 Run `openspec validate add-typescript-html-extension-host --strict`.
