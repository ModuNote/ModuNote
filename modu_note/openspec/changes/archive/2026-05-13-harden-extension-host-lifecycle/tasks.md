## 1. Host State And Discovery Wiring
- [x] 1.1 Define typed extension host state for discovered packages,
      diagnostics, enablement, contribution eligibility, and active session
      summaries.
- [x] 1.2 Add an `ExtensionHostController` or equivalent service with explicit
      methods for refresh, enable, disable, dispose, and state observation.
- [x] 1.3 Add an `ExtensionEnablementStore` interface and a narrow durable
      local implementation that persists enabled or disabled extension ids
      across host refresh and app restart.
- [x] 1.4 Wire real app and library workspace entry points to host-owned
      discovery state so the manager panel no longer defaults to an empty
      result in production paths.
- [x] 1.5 Add tests proving project-local extensions appear in the manager from
      real workspace bootstrap paths.
- [x] 1.6 Add tests proving enablement survives discovery refresh and controller
      recreation.

## 2. Authoritative Enablement
- [x] 2.1 Replace manager-panel local toggle state with host-controller
      enable/disable actions.
- [x] 2.2 Gate extension contribution adaptation and registration so disabled
      extensions do not add panels or commands to the workbench catalog.
- [x] 2.3 Dispose active widget sessions when their owning extension is
      disabled or the workbench scope is disposed.
- [x] 2.4 Reject bridge and command dispatch requests for disabled extensions
      with structured errors and redacted diagnostics.
- [x] 2.5 Add tests for toggling off an extension, contribution removal or
      exclusion, session disposal, and disabled-command rejection.
- [x] 2.6 Add tests proving a disabled extension is not silently re-enabled by a
      discovery refresh or app/workspace restart.

## 3. WebView Content Policy
- [x] 3.1 Inject a default-deny content policy into extension HTML before
      extension-authored scripts execute.
- [x] 3.2 Permit only package-local scripts/styles/images and explicitly
      supported data URLs needed by first-stage widgets.
- [x] 3.3 Enforce the default policy as:
      `default-src 'none'; script-src 'self' 'unsafe-inline'; style-src 'self'
      'unsafe-inline'; img-src 'self' data:; connect-src 'none'; frame-src
      'none'; object-src 'none'; base-uri 'none'; form-action 'none'`.
- [x] 3.4 Block remote scripts, frames, navigation, CSS imports, and
      fetch/XHR/WebSocket network access by default.
- [x] 3.5 Add unit or widget tests for policy injection ordering, package-root
      containment, `data:` image allowance, and remote resource denial behavior.

## 4. Bridge Message Hardening
- [x] 4.1 Wrap WebView JavaScript message decoding and shape validation in a
      fail-closed parser.
- [x] 4.2 Return structured failures for malformed JSON, non-object messages,
      missing request ids, missing extension ids, wrong extension ids,
      unsupported message types, and non-map payloads.
- [x] 4.3 Record redacted diagnostics for malformed bridge traffic without
      exposing local paths, document payloads, or raw event identifiers.
- [x] 4.4 Add focused tests for malformed bridge messages and unsupported
      bridge requests through the JavaScript-channel boundary.

## 5. Architecture And Validation
- [x] 5.1 Keep concrete WebView imports confined to extension widget adapter
      files.
- [x] 5.2 Keep workbench workspace widgets dependent on host/controller
      interfaces rather than WebView controllers or bridge internals.
- [x] 5.3 Run focused extension host, extension widget, manager panel,
      workbench contribution, architecture, and workspace widget tests.
- [x] 5.4 Run `flutter analyze`.
- [x] 5.5 Run `openspec validate harden-extension-host-lifecycle --strict`.
