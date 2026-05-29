## ADDED Requirements
### Requirement: Click-to-enable disabled extensions
The extension host SHALL let users re-enable a disabled discovered extension
from the inspector extension list without reintroducing toggle controls.

#### Scenario: Click a disabled extension row
- **WHEN** the inspector extension list shows a disabled discovered extension
- **THEN** clicking that disabled extension row SHALL request enablement for the
  extension through the host controller
- **AND** the click SHALL NOT select or render an extension widget panel in the
  same interaction
- **AND** no widget session SHALL be created until an enabled panel row is
  selected after the contribution catalog refreshes

#### Scenario: Enablement is pending
- **WHEN** a disabled extension row has already requested enablement and the
  enablement update has not completed
- **THEN** the extension list SHALL prevent duplicate enablement requests for
  that extension
- **AND** the row SHALL remain unavailable for widget selection until the
  refreshed contribution catalog marks it enabled
- **AND** no widget session SHALL be created while enablement is pending

#### Scenario: Enablement cannot be persisted
- **WHEN** clicking a disabled extension row cannot persist the enabled state
- **THEN** the extension SHALL remain disabled in the inspector list
- **AND** the host SHALL show or record a diagnostic for the enablement failure
- **AND** no widget session SHALL be created by the failed enablement attempt

#### Scenario: Refresh enabled contributions
- **WHEN** a disabled extension is enabled from the inspector list
- **THEN** the extension host SHALL refresh enablement state
- **AND** enabled extension panel contributions SHALL become eligible for the
  existing inspector panel selector
- **AND** extension diagnostics and unrelated installed extensions SHALL remain
  visible

### Requirement: webview_all extension HTML renderer
The extension widget layer SHALL render selected extension HTML panels through a
single `webview_all` based embedded renderer instead of custom native extension
windows or direct `webview_flutter` adapters.

#### Scenario: Render selected HTML in the inspector panel
- **WHEN** the user selects an enabled extension HTML panel from the inspector
  list
- **THEN** the extension widget layer SHALL prepare the HTML document with the
  ModuNote bridge bootstrap and content-security policy
- **AND** it SHALL render that prepared HTML through the `webview_all` adapter in
  the fixed auxiliary panel
- **AND** it SHALL NOT show an "extension windows unavailable" state when the
  platform can host the `webview_all` renderer

#### Scenario: Verify bridge-critical renderer operations before removal
- **WHEN** the implementation replaces existing renderers with `webview_all`
- **THEN** it SHALL first verify that the adapter can load prepared HTML with the
  widget base URI
- **AND** it SHALL verify JavaScript-to-host bridge message delivery
- **AND** it SHALL verify host-to-JavaScript command delivery for bridge
  responses and host events
- **AND** it SHALL verify navigation outside local widget scope can be blocked
  or rejected
- **AND** it SHALL verify renderer initialization and page-load failures can be
  surfaced as extension diagnostics
- **AND** the implementation SHALL NOT remove the existing renderer paths if
  those operations cannot be supported on the target desktop runtime

#### Scenario: Remove native extension window path
- **WHEN** extension HTML panels are rendered
- **THEN** the host SHALL NOT depend on a custom `modu_note/extension_window`
  method channel
- **AND** it SHALL NOT open a separate native WKWebView extension window for the
  selected panel
- **AND** the selected panel SHALL remain inside the fixed workbench auxiliary
  slot unless a later proposal reintroduces separate windows

#### Scenario: Keep bridge and lifecycle boundaries
- **WHEN** the renderer changes to `webview_all`
- **THEN** widget session creation, bridge request handling, capability checks,
  diagnostics, and disposal SHALL remain owned by the extension widget layer
- **AND** workbench widgets, contribution descriptors, editor core, and
  workspace bloc state SHALL NOT expose WebView controller objects or renderer
  implementation details

#### Scenario: Fail gracefully when the renderer cannot initialize
- **WHEN** `webview_all` cannot initialize on the current platform or runtime
- **THEN** the selected extension panel SHALL show or record a diagnostic that
  identifies renderer initialization failure
- **AND** the editor canvas, inspector return action, and note controls SHALL
  remain usable
