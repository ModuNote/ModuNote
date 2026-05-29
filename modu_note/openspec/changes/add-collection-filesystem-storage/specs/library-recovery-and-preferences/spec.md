## RENAMED Requirements
- FROM: `### Requirement: Provide a runtime-local Trash or Recently Deleted surface`
- TO: `### Requirement: Provide a durable Trash or Recently Deleted surface for Collection items`

- FROM: `### Requirement: Provide a Settings surface for library-adjacent preferences`
- TO: `### Requirement: Provide a Settings surface for Collection-adjacent preferences`

## MODIFIED Requirements
### Requirement: Provide a durable Trash or Recently Deleted surface for Collection items
The system SHALL provide a Trash or Recently Deleted surface for recoverable Collection-backed deletion after durable storage is introduced.

#### Scenario: Restore an item from Trash
- **WHEN** the user opens the Trash surface and restores a previously deleted note or folder
- **THEN** the restored item SHALL return to normal Collection visibility
- **AND** notes SHALL retain the same durable note identity they had before deletion
- **AND** the repository SHALL update `.modu_note/trash.json` or equivalent Collection trash metadata

#### Scenario: Permanently delete an item from Trash
- **WHEN** the user permanently deletes an item from the Trash surface
- **THEN** the app SHALL require a destructive-action confirmation that identifies the item name, item type, and affected count
- **AND** the repository SHALL create or update a durable tombstone before removing the recoverable local trash record
- **AND** the underlying Collection files SHALL be deleted or otherwise made unrecoverable according to the local repository policy
- **AND** any note-owned attachments SHALL be deleted, tombstoned, or retained for restore according to the same lifecycle as the owning note
- **AND** any enabled sync provider SHALL receive the corresponding delete intent through the sync coordinator
- **AND** derived metadata such as index entries, previews, and recents SHALL be purged except for the minimal tombstone data needed for sync and conflict prevention

#### Scenario: Disclose durable Trash limits clearly
- **WHEN** the user moves an item into Trash or views the Trash surface
- **THEN** the app SHALL clearly disclose whether the item is recoverable locally, synced remotely, or pending sync
- **AND** it SHALL not imply that Google Drive or other remote providers guarantee indefinite recovery beyond their own retention behavior

#### Scenario: View an empty Trash surface
- **WHEN** the user opens the Trash surface with no deleted items available
- **THEN** the app SHALL show a clear empty-state presentation
- **AND** restore and permanent-delete actions SHALL NOT remain enabled against nonexistent items

### Requirement: Provide a Settings surface for Collection-adjacent preferences
The system SHALL provide a Settings page or modal for preferences that directly affect the active Collection, note entry, sync, or stylus-related app behavior.

#### Scenario: Change a Collection-adjacent preference
- **WHEN** the user updates a supported preference such as theme, stylus behavior, Collection defaults, or sync configuration
- **THEN** the app SHALL persist that preference in the appropriate Collection metadata or secure platform store
- **AND** the settings surface SHALL remain scoped to supported app-shell concerns rather than becoming a catch-all for unrelated future settings

#### Scenario: Update the default note template preference
- **WHEN** the user changes the default note template in Settings
- **THEN** later note-creation flows MAY use that template as their default starting point
- **AND** that preference SHALL NOT block the user from still choosing a different template explicitly during note creation

#### Scenario: Configure Google Drive sync from Settings
- **WHEN** the user configures Google Drive sync for the active Collection
- **THEN** the settings surface SHALL show provider connection, last-sync, and recoverable error state
- **AND** provider-specific details SHALL be routed through the sync adapter boundary rather than embedded directly in library presentation logic
- **AND** the settings surface SHALL disclose what Collection data is uploaded, which Google account is connected, where the remote folder is stored, and what disconnect does

#### Scenario: Reconnect Google Drive after authentication expires
- **WHEN** Google Drive sync reports that credentials expired, refresh failed, or the `drive.file` grant was revoked
- **THEN** the settings surface SHALL show a user-actionable reconnect state
- **AND** it SHALL explain that local Collection changes remain pending until reconnection
- **AND** reconnect SHALL route through the sync/auth boundary rather than through library presentation logic
- **AND** the settings surface SHALL NOT expose OAuth access tokens, refresh tokens, or full account identifiers

#### Scenario: Show recoverable storage diagnostics
- **WHEN** the repository detects malformed files, duplicate note IDs, path rejections, interrupted-write recovery, or stale sync state
- **THEN** the settings or recovery surface SHALL expose a user-understandable diagnostic summary
- **AND** diagnostics SHALL use Collection-relative paths or item titles rather than absolute local paths
- **AND** diagnostics SHALL avoid exposing document payloads, thumbnails, OAuth tokens, refresh tokens, or full account identifiers
