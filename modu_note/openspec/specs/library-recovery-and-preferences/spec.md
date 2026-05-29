# library-recovery-and-preferences Specification

## Purpose
TBD - created by archiving change add-library-phase-two-surfaces. Update Purpose after archive.
## Requirements
### Requirement: Provide a runtime-local Trash or Recently Deleted surface
The system SHALL provide a Trash or Recently Deleted surface for runtime-local
recovery of deleted library items after the core library shell is established.

#### Scenario: Restore an item from Trash during the current app run
- **WHEN** the user opens the Trash surface and restores a previously deleted
  note or folder during the same app run
- **THEN** the restored item SHALL return to normal library visibility
- **AND** it SHALL retain the same runtime identity it had before deletion

#### Scenario: Permanently delete an item from Trash
- **WHEN** the user permanently deletes an item from the Trash surface
- **THEN** the item SHALL be removed from runtime-local recovery state
- **AND** the first version SHALL NOT claim durable retention beyond the
  current app run

#### Scenario: Disclose runtime-local Trash limits clearly
- **WHEN** the user moves an item into Trash or views the Trash surface
- **THEN** the app SHALL clearly disclose that Trash recovery is limited to the
  current app run
- **AND** the first version SHALL NOT imply that the item will remain
  recoverable after the app exits or restarts

#### Scenario: View an empty Trash surface
- **WHEN** the user opens the Trash surface with no deleted items available
- **THEN** the app SHALL show a clear empty-state presentation
- **AND** restore and permanent-delete actions SHALL NOT remain enabled against
  nonexistent items

### Requirement: Provide a Settings surface for library-adjacent preferences
The system SHALL provide a Settings page or modal for preferences that directly
affect the library shell, note entry, or stylus-related app behavior.

#### Scenario: Change a library-adjacent preference
- **WHEN** the user updates a supported preference such as theme, stylus
  behavior, or library-level defaults
- **THEN** the app SHALL reflect that preference through the appropriate shell
  surface or note-entry flow
- **AND** the settings surface SHALL remain scoped to supported app-shell
  concerns rather than becoming a catch-all for unrelated future settings

#### Scenario: Update the default note template preference
- **WHEN** the user changes the default note template in Settings
- **THEN** later note-creation flows MAY use that template as their default
  starting point
- **AND** that preference SHALL NOT block the user from still choosing a
  different template explicitly during note creation

