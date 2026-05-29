## ADDED Requirements
### Requirement: Concrete rendering dependency containment
The system SHALL keep concrete rendering and platform-view dependencies out of
editor core, contribution contracts, workspace bloc state, and ordinary
workbench workspace widgets.

#### Scenario: Confine WebView dependencies to extension widget adapters
- **WHEN** extension HTML rendering uses `webview_all`
- **THEN** direct `webview_all` imports SHALL remain confined to extension widget
  adapter implementation files and their focused tests
- **AND** direct `webview_flutter` imports SHALL be removed unless a later
  approved proposal reintroduces that adapter
- **AND** editor core, contribution descriptors, workspace bloc state, and
  ordinary workbench workspace widgets SHALL NOT import or expose WebView
  controller types

#### Scenario: Remove custom native extension window dependency
- **WHEN** the `webview_all` renderer is active
- **THEN** the macOS runner SHALL NOT expose the custom
  `modu_note/extension_window` platform channel
- **AND** native image clipboard handoff and unrelated platform channels SHALL
  remain intact
