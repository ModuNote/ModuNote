# workbench-layout-adapter Specification

## Purpose
Define the workbench-owned layout boundary used to render IDE-like panes while
keeping concrete split-view engines out of editor core, contribution contracts,
and workspace bloc state.
## Requirements
### Requirement: Workbench-owned panes layout adapter
The system SHALL provide a workbench-owned layout adapter that can render
pane-based workspaces while containing concrete layout-engine details inside
the workbench layout boundary. The dedicated document-first note editor shell
MAY render outside the panes adapter when it preserves editor command behavior
and keeps concrete layout dependencies contained.

#### Scenario: Render a pane workspace through the layout adapter
- **WHEN** a pane-based workspace is ready on a wide viewport
- **THEN** the workbench SHALL render the editor canvas and eligible auxiliary
  panel contributions through a workbench-owned layout host
- **AND** the main editor canvas SHALL remain available as the primary region
- **AND** the layout host SHALL NOT require contribution descriptors to expose
  layout-engine-specific types

#### Scenario: Render the document-first note shell outside the panes adapter
- **WHEN** a library note is opened in the dedicated note editor shell
- **THEN** the editor MAY bypass `PanesWorkbenchLayoutHost` as its default
  layout mechanism
- **AND** it SHALL keep concrete panes imports out of the editor shell and
  outside the approved layout adapter boundary
- **AND** pane-based workspace callers SHALL depend on a fixed layout facade
  instead of importing the concrete panes-backed host directly
- **AND** eligible inspector, extension, or runtime contributions SHALL remain
  reachable through explicit on-demand surfaces instead of default visible
  panes
- **AND** the editor canvas SHALL remain bound directly to the active
  `InkEditorController`

#### Scenario: Keep the existing editor path intact
- **WHEN** the user draws or previews handwriting inside either the pane layout
  or the document-first note shell
- **THEN** `InkCanvas` SHALL continue to bind to the active
  `InkEditorController`
- **AND** raw pointer samples, active stroke buffers, and preview geometry
  SHALL NOT be routed through the layout adapter, document-first shell, or
  `WorkspaceBloc`

### Requirement: Panes dependency containment
The system SHALL use the `panes` package only as a concrete workbench layout
implementation detail and SHALL prevent it from becoming a cross-layer
contract.

#### Scenario: Import panes only from concrete adapter implementation files
- **WHEN** the project adds the `panes` dependency
- **THEN** direct `panes` imports SHALL be confined to concrete adapter files
  matching `lib/workbench/layout/panes_*.dart`
- **AND** public layout contract files under `lib/workbench/layout/` SHALL NOT
  expose `panes` types
- **AND** focused tests MAY import `panes` only when testing the panes adapter
  or boundary enforcement
- **AND** generated dependency files such as lockfiles MAY reference the package
  as dependency metadata
- **AND** `contributions/`, `editor_core/`, `app/`, workspace bloc state, and
  public contribution descriptors SHALL NOT import or expose `panes` types
- **AND** architecture tests or analyzer rules SHALL detect forbidden imports

#### Scenario: Replace the layout engine later
- **WHEN** maintainers need to replace `panes` with another split-view or
  docking implementation
- **THEN** the workbench SHALL localize that replacement to the layout adapter
  boundary
- **AND** contribution descriptors, editor core, and workspace command routing
  SHALL remain unchanged unless a later approved proposal broadens the
  contract

### Requirement: Fixed first-stage pane arrangement
The system SHALL use deterministic workbench arrangements as active workspace
layouts and SHALL NOT depend on a concrete docking package for normal workspace
rendering. Pane-based workspaces MAY retain fixed side-panel arrangements, while
the default note editor route SHALL use a separate document-first
floating-toolbar shell with secondary contribution panels available only when
requested.

#### Scenario: Render the note editor as a document-first workspace
- **WHEN** a library note is opened on a wide viewport
- **THEN** the workbench SHALL render a warm cream document workbench with the
  active note page centered as the primary visual object
- **AND** selected tools, primary document actions, and focused input states
  SHALL use the coral action accent rather than dark default chrome
- **AND** primary tool, history, and contextual drawing controls SHALL be
  reachable from compact floating toolbar chrome rather than an always-visible
  side controls pane
- **AND** inspector, extension, and runtime panels SHALL NOT occupy default
  visible columns beside the note page
- **AND** the note editor SHALL NOT use the fixed side-pane arrangement as its
  default shell
- **AND** the editor canvas SHALL remain bound directly to the active
  `InkEditorController`
- **AND** the layout SHALL preserve existing editor command behavior

#### Scenario: Preserve pane-based fixed arrangements
- **WHEN** a pane-based workspace explicitly uses the fixed arrangement
- **THEN** the workbench layout host MAY place interactive controls, primary
  editor region, selected auxiliary panel region, and bottom-panel region in a
  deterministic fixed arrangement
- **AND** the fixed arrangement SHALL remain visibly distinct from the
  document-first note editor shell
- **AND** the layout host SHALL preserve existing editor command behavior

#### Scenario: Reveal secondary panels from the note editor
- **WHEN** eligible panel contributions exist for inspector, extension, or
  runtime workflows
- **THEN** the note editor SHALL expose compact icon actions to reveal those
  panels through an overlay, drawer, sheet, or collapsible region
- **AND** the selected auxiliary panel MAY be a first-party panel or an enabled
  extension HTML panel resolved through the extension widget layer
- **AND** the revealed panel SHALL be visibly distinct from the editor canvas
- **AND** closing or hiding the panel SHALL return focus to the document-first
  editor layout without losing editor state

#### Scenario: Render without eligible panels
- **WHEN** no eligible panel contribution is available
- **THEN** the layout host SHALL keep the editor canvas usable
- **AND** it SHALL NOT fail startup or require a placeholder generated by the
  layout engine itself

#### Scenario: Defer docking
- **WHEN** the workbench renders first-party or extension panels
- **THEN** it SHALL NOT expose user-driven drag-to-rearrange docking, tabbed
  dock areas, detachable panels, persisted custom layouts, or
  extension-provided layout control
- **AND** the app SHALL NOT import or initialize the `docking` package for the
  workbench layout
- **AND** the workbench layout APIs SHALL NOT expose dock-specific state or
  helper names for open dock panels, dock areas, tab selection, or closeable dock
  items
- **AND** those behaviors SHALL require a later proposal before becoming
  product behavior

#### Scenario: Remove internal docking model
- **WHEN** deterministic workbench layouts are active
- **THEN** the workbench SHALL NOT retain internal model types whose purpose is
  to represent docking package concepts such as dock areas, dock item close
  state, or dock tab selection
- **AND** helper APIs SHALL use fixed or document-first layout terminology
  rather than `dock`, `docking`, or `dockable` terminology
- **AND** tests SHALL fail if removed dock-specific state helpers are still
  referenced by active workbench code

### Requirement: Responsive pane fallback
The system SHALL keep the editor workspace usable on compact viewports even
when wide editor chrome and auxiliary panels cannot fit cleanly.

#### Scenario: Open the workspace on a compact viewport
- **WHEN** the workspace is shown below the first-stage compact breakpoint
- **THEN** the workbench SHALL preserve a document-first editor shell with the
  active note page as the primary surface
- **AND** primary handwriting controls SHALL remain reachable through compact
  toolbar controls that wrap, scroll, or group without overlapping the page
- **AND** intermediate widths that can fit the title, primary toolbar, and
  panel actions on one row SHALL keep the primary toolbar aligned with the
  inspector/runtime action row instead of dropping the toolbar below it
- **AND** the fit calculation SHALL account for all secondary panel actions
  exposed by the document shell, including collaboration
- **AND** intermediate widths that cannot fit the title, toolbar, and panel
  actions on one row SHALL use the compact chrome arrangement instead of
  allowing those controls to overlap
- **AND** auxiliary panel contributions SHALL be hidden by default rather than
  moved into always-visible bottom panels, drawers, or sheets
- **AND** the back action and core editor controls needed for handwriting SHALL
  remain reachable

### Requirement: Layout adapter validation
The system SHALL verify deterministic workbench layouts with focused tests that
cover document-first note rendering, secondary panel reveal behavior, compact
fallback, extension panel rendering, and dependency boundaries.

#### Scenario: Run layout adapter tests
- **WHEN** the targeted layout test suite runs
- **THEN** it SHALL verify that a library-opened note renders the centered page,
  floating toolbar, hidden-by-default panels, and warm cream document workbench
  on wide viewports
- **AND** it SHALL verify that secondary inspector, runtime, and extension panel
  affordances can reveal and hide their panels without losing editor state
- **AND** it SHALL verify that compact fallback remains usable with primary
  handwriting controls reachable
- **AND** it SHALL verify that the document-first note shell does not rely on
  the panes-backed side-panel arrangement as its default layout
- **AND** it SHALL verify that extension panel rendering and command routing
  remain connected to the existing contribution and workspace command contracts
- **AND** it SHALL verify that `panes` imports remain confined to the approved
  adapter boundary
- **AND** it SHALL verify that concrete panes-backed host imports remain behind
  the fixed layout facade
- **AND** it SHALL verify that `docking` imports are absent from app code and
  tests unless a later approved docking proposal reintroduces them
- **AND** it SHALL verify that stale docking model names and helper APIs are
  absent from active workbench code and tests

### Requirement: Bottom-panel layout slot
The system SHALL allow eligible bottom-panel contributions to remain available
from the note workspace without allocating an always-visible bottom region that
competes with the primary page surface.

#### Scenario: Reveal a bottom panel in the note workspace
- **WHEN** the ready note workspace has an eligible panel contribution with
  bottom-panel placement
- **THEN** the editor SHALL expose a compact affordance to reveal that panel on
  demand
- **AND** the panel SHALL appear in an overlay, sheet, drawer, or collapsible
  region that preserves the editor page as the primary surface
- **AND** hiding the panel SHALL restore the document-first editor composition
  without resizing the page unpredictably

#### Scenario: Render without a bottom panel
- **WHEN** no eligible bottom-panel contribution is available
- **THEN** the workbench SHALL preserve the document-first editor, floating
  toolbar, and secondary panel affordance behavior
- **AND** it SHALL NOT allocate an empty bottom-panel surface

#### Scenario: Keep concrete layout dependencies contained
- **WHEN** bottom-panel reveal behavior is added to a concrete panes-backed
  adapter or editor shell
- **THEN** direct `panes` imports SHALL remain limited to approved
  `lib/workbench/layout/panes_*.dart` adapter files
- **AND** contribution descriptors and runtime models SHALL NOT expose panes
  controller objects or serialized split-view state

### Requirement: Resizable document-first secondary panels
The document-first note editor shell SHALL let users resize visible secondary
panel overlays on wide viewports without exposing docking, tabbed layout, or
extension-owned layout state.

#### Scenario: Resize a visible secondary panel
- **WHEN** a user opens an eligible inspector, runtime, collaboration, or
  extension panel from the document-first note shell on a wide viewport
- **THEN** the panel SHALL expose a drag target on its left edge
- **AND** dragging that target left SHALL widen the visible panel
- **AND** dragging that target right SHALL narrow the visible panel
- **AND** the resized width SHALL be clamped to documented minimum and maximum
  bounds derived from the available viewport
- **AND** the active editor page and floating note chrome SHALL remain usable
  while the panel is resized

#### Scenario: Preserve compact panel behavior
- **WHEN** the document-first note shell is shown on a compact viewport
- **THEN** secondary panels SHALL continue to use the compact near-full-width
  overlay behavior
- **AND** the resize handle MAY be hidden or inactive to avoid small-screen
  drag targets that compete with note controls

#### Scenario: Share width within the active editor session
- **WHEN** a user resizes one secondary panel and then switches to another
  eligible secondary panel without leaving the editor route
- **THEN** the new panel SHALL use the same session-local resized width
- **AND** the width SHALL NOT be written into the durable note document
