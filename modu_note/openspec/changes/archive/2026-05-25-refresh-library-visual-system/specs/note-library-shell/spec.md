## MODIFIED Requirements
### Requirement: Use a modern, clean, responsive visual system for the library shell
The system SHALL render the library shell with a polished, uncluttered visual
hierarchy that matches a production note-taking workspace on both wide and
compact widths.

#### Scenario: Render a focused workbench shell on wide screens
- **WHEN** the library shell is shown on a wide viewport
- **THEN** the shell SHALL use a restrained workbench visual system with dark
  navigation chrome, quiet content surfaces, hairline dividers, subtle
  elevation, and a single primary accent
- **AND** it SHALL avoid the current prototype-like combination of large
  frosted panels, high-radius cards, busy gradients, and mixed default Material
  treatments
- **AND** the persistent sidebar and main pane SHALL read as one coherent
  note-taking workspace rather than independent dashboard cards

#### Scenario: Render informative folder and note surfaces
- **WHEN** the library shell shows folder cards or note previews
- **THEN** those surfaces SHALL expose concise summary metadata such as title,
  last-edited time, item count, preview text, or visual accent where relevant
- **AND** visual hierarchy SHALL make the title, item type, and primary action
  scannable before secondary metadata
- **AND** the metadata SHALL support quick scanning without making the main
  library pane feel denser than the primary folder-first layout

#### Scenario: Render library actions without visual clutter
- **WHEN** the library shell renders navigation, search, view mode, sort,
  create, settings, trash, or item action controls
- **THEN** controls SHALL share a consistent component vocabulary for icon
  buttons, labeled commands, chips, input fields, and bottom sheets
- **AND** destructive, selected, disabled, and primary states SHALL remain
  visually distinct without introducing unrelated accent colors
- **AND** existing keyboard, tap, and BLoC-driven behavior SHALL remain
  unchanged

#### Scenario: Render icon-forward controls accessibly
- **WHEN** the library shell renders icon-only or icon-forward controls
- **THEN** each control SHALL expose a user-understandable tooltip or semantic
  label
- **AND** each control SHALL remain reachable through keyboard focus traversal
- **AND** touch-oriented controls SHALL preserve a practical minimum hit target
- **AND** selected, destructive, disabled, and primary states SHALL be
  distinguishable through semantics as well as visuals

#### Scenario: Render the library on a compact viewport
- **WHEN** the library shell is shown on a compact width
- **THEN** the persistent sidebar MAY collapse into a drawer, sheet, or rail
  variant
- **AND** the floating create affordance SHALL remain reachable
- **AND** folder and note cards SHALL reflow without overlapping, clipping text,
  or hiding primary actions
- **AND** the compact shell SHALL preserve the same visual tokens and active
  state semantics as the wide shell
