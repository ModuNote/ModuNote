## MODIFIED Requirements
### Requirement: Provide optional template choice during note creation
The system SHALL let the user choose a note template during Collection-backed note creation without removing the fast path for immediate blank-note creation.

#### Scenario: Create a note with a selected template
- **WHEN** the user opts into template selection during note creation
- **THEN** the creation flow SHALL allow the user to choose from supported templates for the initial note content
- **AND** the resulting note SHALL open in the editor with that chosen template applied to the first note surface
- **AND** the chosen template metadata SHALL be persisted in the created `.mnote` file or associated Collection metadata before the note is considered durably created

#### Scenario: Offer a curated built-in template set
- **WHEN** the user opens template choice during note creation
- **THEN** the first version SHALL offer a small built-in set of templates such as blank, ruled, grid, or dotted
- **AND** the first version SHALL NOT require external template packs or a marketplace to satisfy this requirement

#### Scenario: Create a note without opening the template chooser
- **WHEN** the user uses the quick blank-note action instead of template selection
- **THEN** the app SHALL still create and open a blank note immediately
- **AND** template customization SHALL NOT become a mandatory blocking step
- **AND** the repository SHALL still persist deterministic default template metadata for the created note

### Requirement: Provide optional cover choice during note creation
The system SHALL let the user assign note-cover metadata during Collection-backed note creation without requiring cover customization for every note.

#### Scenario: Create a note with a chosen cover
- **WHEN** the user selects a cover during note creation
- **THEN** the created note SHALL retain that cover metadata in the library shell
- **AND** the cover assignment SHALL remain tied to the same durable note identity used for later reopen and library display
- **AND** the repository SHALL persist the cover metadata with the created `.mnote` file or associated Collection metadata

#### Scenario: Skip cover choice during note creation
- **WHEN** the user creates a note without explicitly choosing a cover
- **THEN** the note SHALL still receive a deterministic default cover treatment or no-cover fallback defined by the library shell
- **AND** skipping cover choice SHALL NOT leave the note in a partially configured creation state
