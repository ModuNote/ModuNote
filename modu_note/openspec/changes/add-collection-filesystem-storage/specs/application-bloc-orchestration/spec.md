## MODIFIED Requirements
### Requirement: Workspace bloc models lifecycle through explicit event and state
The system SHALL model workspace lifecycle orchestration through an explicit `WorkspaceBloc`, typed `WorkspaceEvent`, and immutable `WorkspaceState`, even when editor session creation is triggered from a durable Collection-backed library shell rather than at app launch.

#### Scenario: Start the requested workspace session
- **WHEN** the user creates a blank note from the library shell, opens an existing note entry, or a higher-level host resolves directly to a selected note editor target
- **THEN** the presentation layer SHALL dispatch a startup or replacement event to `WorkspaceBloc`
- **AND** the bloc SHALL emit state transitions such as initializing and ready through `WorkspaceState`
- **AND** session creation SHALL occur as a consequence of those explicit bloc events instead of implicit widget-local initialization
- **AND** app boot MAY defer workspace session creation until a note-selection action occurs

#### Scenario: Return from the editor to the library shell
- **WHEN** the user navigates back from the editor surface to the library shell
- **THEN** the presentation layer SHALL persist the selected note's latest restore payload through the active Collection repository before the active workspace session is torn down or replaced
- **AND** the presentation layer SHALL base the route pop on an explicit bloc-observed repository save acknowledgement rather than assuming that the handoff completed immediately after dispatching the save event
- **AND** `WorkspaceBloc` MAY dispose the inactive session after that durable handoff completes
- **AND** reopening the same note later SHALL create a new workspace session from the persisted note snapshot rather than an empty default note

#### Scenario: Replace or shut down the active workspace session
- **WHEN** the app needs to replace the active session, switches to another selected note, or shuts the workspace host down
- **THEN** the presentation layer or higher-level host SHALL dispatch explicit replacement or shutdown events to `WorkspaceBloc`
- **AND** the bloc SHALL drive the corresponding state transition through `WorkspaceState`
- **AND** replacement or teardown SHALL NOT rely on ad-hoc public bloc helper methods as the primary lifecycle contract
