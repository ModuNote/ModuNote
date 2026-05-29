## MODIFIED Requirements

### Requirement: Central event runtime ownership
The system SHALL route editor raw traces, internal signals, and public domain
events through a central editor event runtime that owns publication,
subscription, logging, and teardown policy for each editor workspace session.
That runtime SHALL remain session-owned, while the concrete submission path MAY
be mediated by a controller, facade, editor-core bridge, or equivalent
session-owned integration boundary.

#### Scenario: Submit a committed mutation frame to the runtime
- **WHEN** a committed editor command or interaction boundary produces event
  output
- **THEN** the session-owned editor host or bridge SHALL submit the resulting
  event frame to the shared runtime instead of iterating listeners or writing
  directly to widget-managed broadcasters
- **AND** the runtime SHALL distribute the frame outputs to eligible
  subscribers through the configured channel surfaces
- **AND** listeners SHALL observe already-committed editor state as the
  authoritative result of the action

#### Scenario: Own one runtime per editor session
- **WHEN** the workspace creates an editor session
- **THEN** the host SHALL create one runtime instance for that session
- **AND** event consumers for that session SHALL attach through the runtime
  rather than through ad hoc widget-local or controller-local broadcaster
  ownership
- **AND** disposing the session SHALL dispose runtime-owned delivery resources
