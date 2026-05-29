## Context
The existing layout adapter uses a fixed wide-pane arrangement and intentionally
defers free-form docking. That is enough for the first extension panel render,
but it does not support multiple open extension panels, tabbed panel stacks, or
user-arranged workbench surfaces.

This change depends on `render-extension-html-panels`. The docking adapter owns
placement, tabbing, and close behavior only; extension HTML rendering, widget
session identity, bridge injection, and content policy remain owned by the
extension widget layer from that earlier change.

The `docking` package is a Flutter layout package for split and tabbed docking
areas. It should remain a concrete adapter dependency rather than leaking into
contribution descriptors, editor core, or workspace bloc state.

## Goals
- Add a docking-backed layout adapter that can host first-party and extension
  panels as dockable content.
- Keep `docking` imports confined to concrete adapter files.
- Keep panel contribution descriptors stable and layout-engine-agnostic.
- Provide deterministic default placement for controls, editor, right panels,
  and bottom panels.
- Allow multiple extension panels to be opened as dock tabs.

## Non-Goals
- Do not persist user-customized dock layouts in this change unless explicitly
  requested later.
- Do not let extensions directly mutate the dock tree.
- Do not expose `docking` controller objects in contribution descriptors,
  `WorkspaceState`, or editor core.

## Design
Create a new adapter boundary such as `lib/workbench/layout/docking_*.dart`.
Public layout contracts continue to use app-owned descriptors and widget
builders. The concrete adapter translates those contracts into `docking`
objects internally.

The workbench should own a simple open-panel model:
- first-party controls/editor regions are always present
- eligible right-panel contributions can open in a right dock area
- eligible bottom-panel contributions can open in a bottom dock area
- multiple extension panels can share a tabbed dock area
- disabled extension panels are removed from the open-panel model

The extension panel rendering boundary from `render-extension-html-panels` is
used as dock item content for extension panels. Docking is responsible only for
placement, tabbing, split regions, and close/selection UI.

The first implementation keeps `docking` drag/drop rearrangement disabled. The
package implements drop detection by placing anchor widgets over dock content
while dragging is enabled, and those anchors can interfere with ordinary note
controls. Tabbed docking and close behavior remain enabled; drag rearrangement
can be reconsidered later behind tests that prove docked buttons, canvas input,
and extension widgets still receive pointer events.

HTML extension widgets use a native-window renderer by default on desktop. The
docked panel remains Flutter-owned status and launch UI, while the extension
HTML document is loaded in a host-owned native window. On macOS this is a
separate `NSWindow` containing `WKWebView` with a narrow platform channel for
open, close, host-event delivery, and JavaScript bridge responses. This avoids
embedding a native WebView surface inside the docking tree, which can continue
to intercept workbench hit testing outside Flutter's widget hit-test model.

The existing embedded WebView renderer remains available as an explicit adapter,
but it is no longer the default path for docked extension panels. Renderers that
embed platform views continue to opt into the pointer interaction gate; the
native-window renderer does not need that gate because the docked panel contains
only ordinary Flutter controls.

## Dependency Boundary
`docking` imports should be allowed only in concrete docking adapter files and
focused adapter tests. Architecture tests should enforce that `editor_core`,
`contributions`, extension host models, workspace bloc state, and ordinary
workspace widgets do not expose `docking` types.

The implementation should not create a second HTML panel renderer for docked
items. Dock item content for extension panels must call through the existing
extension widget-layer renderer so WebView dependencies, bridge lifecycle, and
capability checks stay in one place.

Native extension windows remain owned by the extension widget layer rather than
the docking adapter. Docking never sees `WKWebView`, method channels, bridge
controllers, or native window ids; it only hosts the extension panel widget that
can open or close the native window as part of the widget session lifecycle.

Because extension HTML now opens out-of-band, installed right-panel extensions
should not displace the first-party inspector on initial workspace load. The
inspector remains the default selected right panel; extension panel sessions are
created only after the user selects an extension panel or launch surface. This
keeps installed extensions from changing pointer behavior for ordinary note
controls before the user intentionally opens an extension UI.
