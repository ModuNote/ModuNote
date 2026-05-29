# note-library-shell Specification

## Purpose
Define the library-first home shell, folder and note identity model, quick
access behaviors, and editor handoff expectations for ModuNote.
## Requirements
### Requirement: Boot into a library-first note shell
The system SHALL boot into a library-first note shell before showing the editor
so users can browse folders, recent notes, and creation actions from a single
home surface.

#### Scenario: Open the app on a wide screen
- **WHEN** the app launches on a desktop or landscape-tablet viewport
- **THEN** the default root surface SHALL render a persistent left sidebar and
  a primary library content pane
- **AND** the library content pane SHALL show folder-oriented organization
  instead of immediately opening a blank canvas
- **AND** the shell SHALL keep an explicit path for opening a note into the
  existing editor workspace

### Requirement: Provide sidebar navigation with recent-note access
The system SHALL expose low-frequency library navigation through a left sidebar
that combines top-level menu entries, quick access affordances, and a
recent-note list.

#### Scenario: Browse from the library sidebar
- **WHEN** the user views the library shell on a wide screen
- **THEN** the sidebar SHALL show at least one primary library menu region and
  one recent-note region
- **AND** recent-note entries SHALL be directly actionable for reopening a note
- **AND** the sidebar SHALL remain visible while the user navigates folders in
  the main library pane

#### Scenario: Use quick access from the sidebar
- **WHEN** the user needs to jump to a commonly used view or note
- **THEN** the sidebar SHALL expose at least one quick-access mechanism such as
  pinned items, shortcuts, or saved sections
- **AND** that mechanism SHALL remain distinct from the regular folder tree so
  priority items can be reopened without drilling through nested folders

### Requirement: Provide search and fast note access from the library shell
The system SHALL provide a shell-level search or quick-open entry point so the
user can locate notes faster than manual folder traversal alone.

#### Scenario: Search from the home shell
- **WHEN** the user invokes the library search or quick-open control
- **THEN** the shell SHALL allow the user to find notes by stable note
  identity, including the assigned runtime note ID, or by user-visible text
  metadata
- **AND** the matched note SHALL remain directly openable into the dedicated
  editor surface

### Requirement: Assign stable runtime identities to library folders and notes
The system SHALL assign stable library-layer identities to folders and notes so
navigation, recents, favorites, and restore flows refer to the same entities
across repeated opens within one app run.

#### Scenario: Create a new folder or note
- **WHEN** the user creates a folder or a note from the library shell
- **THEN** the created entity SHALL receive a stable library-layer identifier
- **AND** that identifier SHALL remain distinct from `editor_core` page or
  stroke identifiers
- **AND** the identifier SHALL remain usable for later reopen, pin, favorite,
  and recent-note projections in the same app run

#### Scenario: Reopen a previously opened note
- **WHEN** the user reopens a note that already exists in runtime-local library
  state
- **THEN** the shell SHALL locate that note by the same library-layer
  identifier that was assigned earlier
- **AND** recents, shortcuts, and restore payload lookups SHALL continue to
  refer to that same note identity

### Requirement: Display folders as the primary home canvas
The system SHALL present folders as the primary organizational objects in the
main library pane and allow navigation into nested folders.

#### Scenario: View the root library
- **WHEN** the user lands on the home library surface
- **THEN** the main pane SHALL render folders in a responsive card or grid
  layout
- **AND** each folder card SHALL expose enough metadata to distinguish it, such
  as title and visual accent
- **AND** the shell SHALL provide a breadcrumb, title, or equivalent container
  context for the currently viewed folder level

#### Scenario: Open a folder from the grid
- **WHEN** the user selects a folder card
- **THEN** the library shell SHALL navigate into that folder without leaving
  the library surface
- **AND** the current container context SHALL update so the user can navigate
  back out

### Requirement: Expose library context and organization controls in the main pane
The system SHALL provide header-level library controls so users can understand
their current location and adjust how folders and note previews are browsed.

#### Scenario: Use header controls in the library pane
- **WHEN** the user views a library container
- **THEN** the main pane SHALL show current location context such as a title or
  breadcrumb
- **AND** the shell SHALL expose at least one organization control such as sort
  order or grid-versus-list presentation
- **AND** the header controls SHALL remain separate from the lower-right create
  affordance

### Requirement: Create folders and blank notes from a floating action menu
The system SHALL provide a floating create affordance anchored to the
lower-right corner of the library shell for adding folders and blank notes.

#### Scenario: Add a folder
- **WHEN** the user taps the floating create affordance and chooses the folder
  action
- **THEN** the shell SHALL collect the minimum folder metadata, including a
  user-visible name
- **AND** the new folder SHALL appear in the currently viewed container without
  requiring an app restart

#### Scenario: Add a blank note
- **WHEN** the user taps the floating create affordance and chooses the blank
  note action
- **THEN** the shell SHALL create a new blank-note entry in the current
  container
- **AND** the app SHALL open that note in the existing editor workspace
  immediately after creation

### Requirement: Open notes from the library into a dedicated editor surface
The system SHALL open library notes into the existing blank-note editor
workspace through an explicit editor transition and provide a way back to the
library.

#### Scenario: Open a note from the library grid or recent list
- **WHEN** the user selects a note entry from the main library pane or sidebar
  recent list
- **THEN** the app SHALL navigate to a dedicated editor surface for that note
- **AND** the active editor session SHALL be derived from the selected note
  identity rather than an anonymous default workspace
- **AND** the editor surface SHALL expose a clear return path to the library
  shell
- **AND** the first milestone MAY implement that transition through Flutter's
  built-in `Navigator` and `PageRoute` surfaces rather than requiring a
  third-party router

#### Scenario: Return to the library after editing
- **WHEN** the user leaves the editor surface for the library
- **THEN** the library shell SHALL remain able to show the note in recents
- **AND** the note SHALL continue to exist in the current app runtime without
  requiring it to be recreated manually
- **AND** the latest note snapshot SHALL remain reopenable even if the inactive
  editor session itself is disposed after the transition back to the library
- **AND** the editor route SHALL wait for the runtime-local snapshot write to
  be acknowledged before the library surface becomes interactive again

#### Scenario: Update recents after returning from the editor
- **WHEN** the user opens a note, edits it, and returns to the library shell
- **THEN** the sidebar recent-note region SHALL remain able to reopen that same
  note identity
- **AND** the note SHALL appear in recents according to the current recent-note
  ordering policy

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

