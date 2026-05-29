## ADDED Requirements

### Requirement: Explicit session host lifetime contract during migration
The system SHALL make the editor session lifetime contract explicit while the
screen, controller, and runtime ownership boundaries are still migrating.

#### Scenario: Replace a session host in a mounted screen
- **WHEN** a presentation widget accepts injected session-owned objects such as
  a controller or runtime override
- **THEN** it SHALL either support replacing those objects safely during widget
  updates or document that the widget is session-immutable and must be remounted
  with a new identity to change the session
- **AND** the widget SHALL NOT silently keep routing work to stale session
  objects after the caller provided replacements
