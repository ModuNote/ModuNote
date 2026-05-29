## ADDED Requirements

### Requirement: Preserve requested note restore context across workspace retry
The system SHALL preserve the directly requested note restore context when the
user retries a failed workspace startup from a library-driven editor route.

#### Scenario: Retry reopening a note after seeded startup failure
- **WHEN** the app opens a note editor route from a library-owned restore
  payload and workspace startup fails before the editor becomes ready
- **THEN** the retry action SHALL restart the workspace with the same restore
  payload or an equivalent session request for that same note identity
- **AND** the retry flow SHALL NOT silently fall back to a fresh blank note
  unless the user explicitly chooses a new-note path instead
- **AND** shared failure UI MAY still be reused across blank-note and
  library-note routes as long as seeded retry semantics remain correct
