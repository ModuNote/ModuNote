## ADDED Requirements
### Requirement: Docked extension panel lifecycle
The extension host SHALL coordinate enabled extension widget sessions with
docked panel item lifecycle without allowing extensions to own concrete dock
layout state.

#### Scenario: Open a docked extension panel
- **WHEN** the workbench opens an enabled extension panel contribution as a
  docked item
- **THEN** the extension widget layer SHALL create the widget session and bridge
  for that docked panel content
- **AND** the dock item SHALL reference host-owned panel identity rather than
  concrete WebView or bridge controller objects
- **AND** the extension SHALL NOT receive direct access to the dock tree

#### Scenario: Keep first-party inspector selected by default
- **WHEN** enabled extension panel contributions are available in the right dock
  area
- **THEN** the workbench SHALL keep the first-party inspector selected by
  default
- **AND** extension panel sessions SHALL NOT be created until the user selects
  the corresponding extension panel or launch surface
- **AND** installed but inactive extension panels SHALL NOT block pointer input
  to surrounding workspace controls

#### Scenario: Disable an extension with docked panels
- **WHEN** an extension is disabled while one or more of its panels are open as
  docked items
- **THEN** the workbench SHALL remove those dock items from the open-panel model
- **AND** the extension host SHALL dispose the corresponding widget sessions and
  bridge subscriptions exactly once
- **AND** stale messages from removed docked panels SHALL be rejected without
  affecting other docked panels or the editor session

### Requirement: HTML widget pointer interaction gate
The extension widget layer SHALL keep loaded HTML widget panels mounted while
allowing the host UI to lock or unlock pointer delivery to the concrete HTML
renderer.

#### Scenario: Keep widget session while pointer input is locked
- **WHEN** an enabled HTML widget panel finishes loading in a docked workbench
  panel
- **THEN** the host SHALL keep the extension widget session and bridge context
  available while pointer input is locked
- **AND** native platform-view renderers SHALL NOT remain mounted while locked
  when doing so would let the native view intercept surrounding note controls
- **AND** extension-owned JavaScript timers and DOM state MAY pause or be rebuilt
  when the concrete renderer is unmounted for pointer isolation
- **AND** pointer input SHALL NOT be delivered to the concrete HTML renderer or
  its native platform view until the user explicitly activates widget
  interaction

#### Scenario: Activate and release widget pointer input
- **WHEN** the user activates pointer interaction for a loaded HTML widget panel
- **THEN** pointer input MAY be delivered to the concrete HTML renderer for that
  panel
- **AND** the host SHALL release widget pointer input when the user clicks
  outside the active widget panel so surrounding note controls remain clickable
- **AND** the host SHALL provide a visible fallback control that releases widget
  pointer input without disposing the widget session or bridge
- **AND** closing the dock item, disabling the extension, or replacing the panel
  SHALL still dispose the corresponding widget session through the normal
  extension widget lifecycle

### Requirement: Native-window HTML widget rendering
The extension widget layer SHALL render desktop HTML extension widgets in an
isolated native window by default so docked panels do not embed native WebView
surfaces over the note workbench.

#### Scenario: Open HTML widget in a native window
- **WHEN** an enabled HTML widget panel is ready in a docked workbench panel
- **THEN** the docked panel SHALL show host-owned status and launch controls
  instead of mounting an embedded WebView or other native platform view
- **AND** the docked panel SHALL NOT expose internal package paths, session ids,
  bridge ids, or host diagnostic labels in the user-facing widget UI
- **AND** selecting the launch control SHALL open the extension HTML document in
  a separate native window owned by the host process
- **AND** the native window SHALL receive the same bridge bootstrap, extension
  session identity, and capability checks as the extension widget layer
- **AND** closing the dock item or disabling the extension SHALL close or detach
  the corresponding native window so stale bridge messages cannot control the
  editor

#### Scenario: Route native-window bridge messages
- **WHEN** JavaScript running in the native extension window sends a ModuNote
  bridge message
- **THEN** the host SHALL validate the window id, extension id, request id,
  message type, payload shape, and extension capabilities before executing the
  request
- **AND** malformed, stale, or wrong-extension messages SHALL be rejected with a
  bridge diagnostic and SHALL NOT affect other widget sessions
- **AND** host events SHALL be delivered only to the native window associated
  with the matching live extension widget session

#### Scenario: Unsupported desktop platform
- **WHEN** the current desktop platform does not provide a native extension
  window adapter
- **THEN** the docked panel SHALL report the adapter as unavailable without
  mounting an embedded WebView
- **AND** the rest of the note workbench SHALL remain clickable and usable
