## Context
The current app has two layout directions in the codebase:

- the archived first-stage fixed panes adapter based on `PanesWorkbenchLayoutHost`
- the newer docking-backed adapter based on the `docking` package

The docking adapter adds tabbed panel placement and close state, but it also
introduces a concrete layout engine into a critical path that hosts extension
widgets. Because extension widget sessions publish host state and the workspace
rebuilds around that state, any layout engine that replaces selected panel
widgets during rebuilds can create repeated widget sessions. That is the likely
source of the continuously increasing session id suffix observed in the UI.

## Decision
Remove the docking-backed adapter completely and restore the fixed panes layout
as the only wide workbench layout path.

The fixed layout should be intentionally simple:

- controls pane on the left
- editor canvas as the primary region
- one selected auxiliary panel on the right
- optional bottom panel below the editor area
- compact viewport fallback remains stacked and editor-first

The workbench may continue to use contribution descriptors to select which
first-party or extension panel is rendered in the fixed right/bottom slots.
However, it should not maintain docking open/selected state, docking tabs, or
closeable dock item state in this change.

This change supersedes the active `add-docking-workbench-layout` proposal. That
proposal introduced the `docking` dependency, docking adapter, tabbed panel
state, and closeable dock item behavior that are being removed here, so it must
not remain active when this change is applied.

## Scope
In scope:

- remove `lib/workbench/layout/docking_workbench_layout_host.dart`
- remove `test/workbench/layout/docking_workbench_layout_host_test.dart`
- remove direct `docking` imports and dependency metadata from manifests and
  lockfiles
- simplify `workbench_layout_host.dart` back to fixed-pane selection helpers
  needed by `PanesWorkbenchLayoutHost`
- remove or rename internal dock-specific APIs such as
  `WorkbenchDockPanelState`, `WorkbenchDockPanelArea`,
  `dockablePanelDescriptorsForArea`, and `openDockPanelDescriptorsForArea`
- update `BlankNoteWorkspaceScreen` to use the fixed panes host
- adjust tests that expected docking tabs, dock close behavior, or docking
  dependency boundaries
- keep extension widget/native-window code intact

Out of scope:

- redesign extension widget UI beyond removing docking dependencies
- reintroduce tabbed panels through a custom implementation
- persist layout state
- change extension manifest contribution contracts
- change command/capture/native-window bridge capabilities

## Risks And Mitigations
- **Risk:** `add-docking-workbench-layout` remains active and conflicts with this
  removal proposal. Mitigation: archive, abandon, or supersede the docking
  proposal before applying this change.
- **Risk:** removing dock tabs makes multiple right-panel extensions less
  discoverable. Mitigation: keep deterministic selection and extension manager
  visibility; add a future proposal for a lightweight fixed panel switcher if
  needed.
- **Risk:** stale tests/spec deltas still reference docking. Mitigation: search
  for `docking`, `DockingWorkbenchLayoutHost`, `WorkbenchDockPanelState`,
  `WorkbenchDockPanelArea`, `dockablePanel`, `openDockPanel`, and `dock`
  terminology during implementation and update or remove references.
- **Risk:** accidentally removing the extension widget layer while removing the
  docking wrapper. Mitigation: keep `ExtensionPanelRenderer`,
  `HtmlExtensionWidgetHost`, and native-window rendering tests in the validation
  suite.
