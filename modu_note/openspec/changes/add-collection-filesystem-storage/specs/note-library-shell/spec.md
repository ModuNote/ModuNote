## RENAMED Requirements
- FROM: `### Requirement: Assign stable runtime identities to library folders and notes`
- TO: `### Requirement: Assign stable durable identities to library folders and notes`

## MODIFIED Requirements
### Requirement: Assign stable durable identities to library folders and notes
The system SHALL assign stable library-layer identities to notes and app-managed folder references so navigation, recents, favorites, restore flows, and persisted storage refer to durable entities across app restarts.

#### Scenario: Create a new folder or note
- **WHEN** the user creates a folder or a note from the library shell
- **THEN** the created entity SHALL receive a library-layer identifier
- **AND** that identifier SHALL remain distinct from `editor_core` page or stroke identifiers
- **AND** notes SHALL persist their stable note identifier inside the corresponding `.mnote` file
- **AND** app-initiated folder moves or renames SHOULD preserve folder identity through Collection metadata

#### Scenario: Reopen a previously opened note after restart
- **WHEN** the user reopens the app and opens a note that exists in the active Collection
- **THEN** the shell SHALL locate that note from the Collection repository rather than from hardcoded seed data
- **AND** recents, shortcuts, favorites, and restore payload lookups SHALL continue to refer to that same durable note identity when metadata is available
- **AND** the note SHALL reopen from the persisted `.mnote` document snapshot

#### Scenario: Return from the editor after a durable save
- **WHEN** the user leaves the editor surface for the library after editing a Collection-backed note
- **THEN** the route handoff SHALL wait for the repository to persist the latest note snapshot
- **AND** the library SHALL only emit the save acknowledgement after the `.mnote` commit succeeds or a recoverable failure is surfaced
- **AND** retrying a failed editor startup for that note SHALL use the same durable note identity rather than falling back to a blank workspace

#### Scenario: Rescan externally moved notes
- **WHEN** a user moves a `.mnote` file within the Collection using platform file tools
- **THEN** the shell SHALL reflect the new file location after repository rescan
- **AND** the note SHALL keep its identity because the identifier is stored inside the file

#### Scenario: Start with an empty Collection
- **WHEN** the user opens a newly created Collection with no notes or folders
- **THEN** the library shell SHALL show an empty Collection state with create actions
- **AND** it SHALL NOT populate the user's Collection with demo folders or hardcoded sample notes
- **AND** demo seed data SHALL remain available only through explicit test or demo fixtures
