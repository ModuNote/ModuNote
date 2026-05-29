## 0. Prerequisite
- [x] 0.1 Apply or merge `render-extension-html-panels` first, including its
      extension widget-layer renderer and sandbox-compatible extension root
      policy.
- [x] 0.2 Confirm `openspec validate render-extension-html-panels --strict`
      passes before changing docking behavior.

## 1. Dependency And Boundary
- [x] 1.1 Add the `docking` package dependency and update lockfiles.
- [x] 1.2 Add architecture tests that confine direct `docking` imports to
      concrete docking adapter files and focused docking adapter tests.
- [x] 1.3 Keep existing panes adapter tests passing during the transition.

## 2. Docking Adapter
- [x] 2.1 Define a docking-backed workbench layout adapter behind existing
      layout contracts.
- [x] 2.2 Map editor, controls, right-panel, and bottom-panel regions into a
      deterministic default dock arrangement.
- [x] 2.3 Add tab support for multiple eligible panel contributions in the same
      dock area.
- [x] 2.4 Preserve compact viewport fallback without requiring dock surfaces.
- [x] 2.5 Keep package drag/drop overlays disabled until docking rearrangement
      can be implemented without blocking docked content hit testing.

## 3. Panel Open State
- [x] 3.1 Add workbench-owned open/selected panel state outside contribution
      descriptors.
- [x] 3.2 Open enabled extension panel contributions as dock items.
- [x] 3.3 Close or remove dock items when the owning extension is disabled,
      removed, or rejected.
- [x] 3.4 Preserve first-party runtime and inspector panel availability.

## 4. Extension Panel Content
- [x] 4.1 Reuse the extension widget-layer panel renderer as dock item content.
- [x] 4.2 Ensure disabled extension panels do not render or keep live widget
      sessions.
- [x] 4.3 Add tests for multiple extension panels sharing a tabbed dock area.
- [x] 4.4 Add a regression test proving docked extension panels do not create a
      second WebView/bridge lifecycle outside the extension widget layer.

## 5. Validation
- [x] 5.1 Add focused docking adapter widget tests for default placement, tab
      selection, close behavior, and closed-panel state.
- [x] 5.1.1 Keep compact fallback covered at the workspace layout-selection
      boundary because compact mode bypasses the docking adapter.
- [x] 5.1.2 Add regression coverage that docked controls content remains
      clickable when hosted by the docking adapter.
- [x] 5.2 Add extension lifecycle tests for disabling an extension with an open
      dock item.
- [x] 5.3 Run layout, contribution, extension widget, workspace widget, and
      architecture tests.
- [x] 5.4 Run `flutter analyze`.
- [x] 5.5 Run `openspec validate add-docking-workbench-layout --strict`.

## 6. HTML Widget Pointer Gate
- [x] 6.1 Add a host-owned pointer interaction gate for HTML widget panels that
      keeps the extension session available while pointer input is locked.
- [x] 6.2 Add user-visible activate/release controls and outside-click release
      behavior for widget pointer input.
- [x] 6.3 Add widget tests proving locked panels unmount their concrete renderer
      while blocking pointer delivery and active panels release input when the
      user clicks surrounding note controls.
- [x] 6.5 Unmount locked platform-view renderers so native WebView surfaces do
      not intercept surrounding note controls.
- [x] 6.4 Re-run focused HTML widget, workspace, analysis, and OpenSpec
      validation.

## 7. Native Extension Window Rendering
- [x] 7.1 Add a native-window HTML renderer as the default extension widget
      renderer so docked panels do not mount embedded desktop WebView surfaces.
- [x] 7.2 Add a macOS platform channel that opens, updates, closes, and routes
      bridge messages for isolated WKWebView extension windows.
- [x] 7.3 Keep the embedded WebView renderer available as an explicit adapter for
      tests or future platform-specific fallback work.
- [x] 7.4 Update the JavaScript bridge bootstrap to support both Flutter
      JavaScript channels and WKWebView script message handlers.
- [x] 7.5 Add widget tests proving the default renderer opens a separate native
      window and does not require pointer activation inside the docked panel.
- [x] 7.6 Re-run focused HTML widget tests, Flutter analysis, and OpenSpec
      validation.
- [x] 7.7 Keep first-party inspector selected by default when extension panels
      are installed so inactive widget panels do not affect workspace controls.
- [x] 7.8 Remove internal extension paths, session ids, and host diagnostic
      labels from user-facing docked widget panels.
