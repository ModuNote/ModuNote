## MODIFIED Requirements
### Requirement: Provide a Quick Access carousel for recent or pinned notes
The system SHALL provide a Quick Access carousel that surfaces recent or pinned notes for fast reopening from the Collection-backed library shell.

#### Scenario: Browse quick-access cards from the library
- **WHEN** the user views the library shell after notes have recent or pinned relevance
- **THEN** the library SHALL render a Quick Access carousel of note cards
- **AND** each card SHALL reference the same durable Collection note identity used by the main library grid and recents
- **AND** selecting a card SHALL open that note in the editor through the same note-opening flow as other library surfaces

#### Scenario: Rank quick-access cards predictably
- **WHEN** the library assembles the Quick Access carousel
- **THEN** pinned notes SHALL sort ahead of unpinned recent notes
- **AND** recent notes that are not pinned SHALL keep a deterministic recent-first ordering policy
- **AND** the first version SHALL NOT require an opaque recommendation model

#### Scenario: Cap quick-access size for scanability
- **WHEN** the library assembles the first-release Quick Access carousel
- **THEN** it SHALL expose at most 8 note cards in that primary surface
- **AND** overflow notes SHALL remain reachable through other library discovery surfaces instead of forcing the carousel to grow without bound

#### Scenario: Render quick-access empty state
- **WHEN** no notes qualify for the Quick Access carousel
- **THEN** the library MAY hide the carousel or show a lightweight empty-state prompt
- **AND** it SHALL NOT leave behind an empty horizontal scroller that consumes primary layout space

### Requirement: Provide a Favorites or Starred aggregation view
The system SHALL provide a dedicated Favorites or Starred view that aggregates Collection items marked for priority access.

#### Scenario: Open the Favorites view
- **WHEN** the user selects the Favorites or Starred entry point
- **THEN** the app SHALL display an aggregated library surface containing the favorited notes, folders, or both according to the configured scope
- **AND** those entries SHALL remain openable through the same durable note or folder identities used elsewhere in the library shell
- **AND** the surface SHALL visually distinguish note entries from folder entries when both types appear together

#### Scenario: Remove an item from Favorites
- **WHEN** the user removes a note or folder from Favorites while viewing the Favorites surface
- **THEN** the item SHALL stop appearing in that aggregated favorites listing
- **AND** the repository SHALL persist the favorite-state change in Collection metadata
- **AND** the underlying note or folder SHALL remain available through its ordinary library location

### Requirement: Provide a dedicated search results surface
The system SHALL provide a dedicated search results surface that expands beyond the Phase 1 inline quick-open interaction.

#### Scenario: View search results from a library query
- **WHEN** the user submits a library search query that should show more than a lightweight inline quick-open list
- **THEN** the app SHALL show a dedicated search results surface
- **AND** the results SHALL remain navigable into notes or folders through the same durable identities used by the rest of the library shell
- **AND** the first version SHALL NOT require OCR or persistence-backed full-text indexing to satisfy this requirement

#### Scenario: Group or filter search results by type
- **WHEN** the search results surface contains multiple result types
- **THEN** the surface SHALL allow the user to distinguish notes from folders through grouping, tabs, or equivalent lightweight type filters
- **AND** that grouping SHALL rely on repository-provided Collection metadata available in this phase

#### Scenario: Show a no-results state
- **WHEN** a submitted search query produces no matches
- **THEN** the dedicated search results surface SHALL show a clear empty state
- **AND** it SHALL provide an obvious path to clear the query or return to the default library shell
