# lecture-session-companion Specification

## Purpose
TBD - created by archiving change update-product-grade-extension-samples. Update Purpose after archive.
## Requirements
### Requirement: Lecture Session Companion Extension Package
The system SHALL provide a project-local TypeScript HTML extension widget that
acts as a compact lecture session companion instead of a bridge-only timer
demo.

#### Scenario: Discover the lecture session companion panel
- **WHEN** the extension host scans the project-local `extensions/` directory
- **THEN** it SHALL discover the existing `modunote.lecture-timer` extension
  package
- **AND** the package path SHALL remain `extensions/lecture-timer` unless a
  later migration proposal changes the stable extension identity
- **AND** the package display name or panel title SHALL identify the upgraded
  workflow as "Lecture Session Companion"
- **AND** the package SHALL contribute one right-panel HTML widget panel
- **AND** the package SHALL declare exactly these required capabilities:
  `state:read:workspace.snapshot` and `events:read:stroke.committed`
- **AND** the package SHALL NOT declare `commands:execute:editor.history.undo`
  or `commands:execute:editor.history.redo`
- **AND** the package SHALL NOT request undo, redo, raw pointer, raw stroke,
  whole-document, file-system, network fetch, capture, clipboard, or external
  open capabilities

#### Scenario: Run a lecture session timer
- **WHEN** the user starts a lecture session from the panel
- **THEN** the widget SHALL show elapsed session time and expose pause, resume,
  reset, and checkpoint controls
- **AND** timer state SHALL remain inside the widget session
- **AND** the widget SHALL NOT require a background extension runtime

#### Scenario: Show session context from approved host surfaces
- **WHEN** the widget loads or the user refreshes session context
- **THEN** it SHALL read approved workspace snapshot fields through
  `moduNote.state.getSnapshot`
- **AND** it SHALL show compact context such as active document, active page,
  active tool, revision, undo availability, and redo availability when provided
  by the host
- **AND** it SHALL degrade gracefully when optional snapshot fields are absent

#### Scenario: Track public note-taking activity
- **WHEN** the extension subscribes to allowed public editor events such as
  `stroke.committed`
- **THEN** it SHALL update session activity counters or recent activity text
  without reading raw pointer samples or direct stroke payloads
- **AND** unsubscribing or disposing the widget SHALL stop activity updates for
  that widget session

#### Scenario: Render as a polished right-panel tool
- **WHEN** the panel is rendered in a right-panel or floating document-first
  panel surface
- **THEN** controls, labels, counters, and status text SHALL fit within the
  available panel width without overlapping
- **AND** disabled, empty, paused, running, and error states SHALL be visible
  without requiring developer console inspection
