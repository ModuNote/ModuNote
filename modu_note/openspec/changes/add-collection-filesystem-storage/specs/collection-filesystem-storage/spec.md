## ADDED Requirements
### Requirement: Represent user storage as a Collection root
The system SHALL represent durable user-visible note storage as a filesystem-backed Collection root.

#### Scenario: Create a Collection
- **WHEN** the user creates a new Collection on a platform-supported location
- **THEN** the app SHALL create a root directory for that Collection
- **AND** the root directory SHALL contain a hidden `.modu_note/` directory for app-specific Collection metadata
- **AND** the user-visible folders and note files SHALL remain outside `.modu_note/`

#### Scenario: Open an existing Collection
- **WHEN** the user opens an existing directory that contains Collection metadata
- **THEN** the app SHALL load that directory as a Collection
- **AND** it SHALL derive the library folder and note surfaces from the files and directories inside that Collection
- **AND** it SHALL not require the directory to be packaged as a zip or other single-file archive

### Requirement: Store Collection metadata in a root hidden directory
The system SHALL store Collection-level app metadata under the Collection root `.modu_note/` directory.

#### Scenario: Persist Collection metadata
- **WHEN** a Collection is created or updated
- **THEN** the app SHALL store Collection identity and format metadata in `.modu_note/collection.json`
- **AND** durable app-owned identity mappings and write epochs SHALL be stored in `.modu_note/manifest.json` or an equivalent non-cache metadata file
- **AND** Collection-scoped settings SHALL be stored under `.modu_note/`
- **AND** cache, index, trash, and sync metadata SHALL be stored under `.modu_note/` rather than in every visible folder

#### Scenario: Rebuild stale cache data
- **WHEN** `.modu_note/index.json` is missing, stale, or invalid
- **THEN** the app SHALL rescan the Collection files to rebuild the library projection
- **AND** the app SHALL treat user-visible `.mnote` files as more authoritative than rebuildable cache entries

### Requirement: Use versioned durable file envelopes
The system SHALL encode every durable Collection JSON file with an explicit kind and schema version.

#### Scenario: Decode a supported durable file
- **WHEN** the repository reads a `.mnote` file or a `.modu_note/` metadata file with a supported `kind` and `schemaVersion`
- **THEN** the matching codec SHALL validate required payload fields before returning a typed domain object
- **AND** optional compatible fields MAY be ignored or preserved according to the codec contract
- **AND** the library SHALL not consume unvalidated raw JSON maps as Collection truth

#### Scenario: Reject an unsupported durable file version
- **WHEN** the repository reads a durable file whose `schemaVersion` is not supported by the current app
- **THEN** the repository SHALL skip or quarantine that file according to the file type
- **AND** it SHALL emit a typed diagnostic that identifies the unsupported kind, version, and Collection-relative path
- **AND** it SHALL NOT hydrate the unsupported payload into partial library or editor state

### Requirement: Persist notes as individual ModuNote note files
The system SHALL persist each note as an individual `.mnote` file inside the Collection folder tree.

#### Scenario: Save a note document
- **WHEN** the user creates or edits a note
- **THEN** the app SHALL save the note as a `.mnote` JSON file
- **AND** the file SHALL include the note's stable note identifier
- **AND** the file SHALL include the ink document payload needed to restore the editor session
- **AND** note metadata SHALL be readable without requiring the scanner to hydrate the full ink document payload
- **AND** the file SHALL include supported note metadata such as title, template, cover, and restore snapshot fields

#### Scenario: Scan note metadata without hydrating ink payload
- **WHEN** the scanner lists notes from `.mnote` files
- **THEN** the `.mnote` payload SHALL expose metadata in a distinct section from the ink document payload
- **AND** the codec SHALL provide a metadata-only decode path for library listing
- **AND** the scanner SHALL NOT construct the full editor document model merely to show title, note ID, timestamps, cover, template, or fingerprint metadata

#### Scenario: Move a note file externally
- **WHEN** a `.mnote` file is moved to another folder within the same Collection by an external file manager
- **THEN** a subsequent rescan SHALL recognize the note by the stable note identifier inside the file
- **AND** the note SHALL appear at its new Collection-relative folder location

### Requirement: Store binary note assets as Collection attachments
The system SHALL store binary note assets as Collection-relative attachment files rather than embedding them into `.mnote` JSON.

#### Scenario: Persist a PDF-backed note
- **WHEN** a note references a PDF background or other supported binary asset
- **THEN** the repository SHALL store the binary asset under a dedicated Collection-relative attachment tree such as `_attachments/`
- **AND** the `.mnote` file SHALL reference the asset by stable asset identifier and Collection-relative path
- **AND** the attachment SHALL participate in Collection sync, trash, restore, and permanent-delete policy with the note or folder that owns it

#### Scenario: Assign stable attachment identity
- **WHEN** the repository imports a supported binary attachment
- **THEN** it SHALL generate a stable asset identifier that is independent of the attachment filename and current path
- **AND** it SHALL reject or diagnose attachments that exceed configured size limits
- **AND** the first implementation MAY store duplicate imports as separate attachment files rather than deduplicating by content hash

#### Scenario: Detect a missing attachment
- **WHEN** the scanner opens a `.mnote` file whose referenced attachment is missing
- **THEN** the note SHALL remain visible as a recoverable note
- **AND** the repository SHALL emit a diagnostic for the missing attachment
- **AND** the app SHALL NOT silently delete the note solely because an attachment is missing

### Requirement: Run Collection cleanup as background maintenance
The system SHALL run attachment cleanup and other local storage maintenance without blocking normal Collection use.

#### Scenario: Clean up an unreferenced attachment safely
- **WHEN** an attachment file is no longer referenced by any live `.mnote`, recoverable trash record, durable tombstone, or pending sync operation
- **THEN** the repository MAY delete the attachment through a background maintenance job
- **AND** the cleanup job SHALL NOT block editor saves, library navigation, Collection open, or foreground sync reconciliation
- **AND** the cleanup job SHALL be safe to retry after interruption without deleting newly referenced attachments
- **AND** it SHALL emit only redacted maintenance diagnostics or summaries

### Requirement: Write durable Collection files atomically
The system SHALL write durable Collection files through an atomic and recoverable file-write policy.

#### Scenario: Commit a durable metadata update
- **WHEN** the repository updates `.modu_note/collection.json`, `.modu_note/manifest.json`, `.modu_note/settings.json`, `.modu_note/trash.json`, a `.mnote` note file, attachment metadata, or provider sync state
- **THEN** it SHALL write the next payload to a temporary sibling file before replacing the target
- **AND** it SHALL flush data where the platform file API supports it
- **AND** it SHALL replace the target with an atomic rename or platform-equivalent replace operation
- **AND** it SHALL keep bounded backup or journal data for metadata whose corruption would affect Collection discovery or recovery

#### Scenario: Recover from an interrupted write
- **WHEN** the app opens a Collection after a prior write was interrupted
- **THEN** the repository SHALL choose the newest valid target, backup, or journal entry for non-cache metadata
- **AND** interrupted `.mnote` writes SHALL recover to the newest valid note file version rather than leaving a partially decoded note
- **AND** it SHALL rebuild cache files such as `index.json` when the cache is invalid
- **AND** it SHALL emit a redacted diagnostic describing the recovery action

### Requirement: Validate Collection-relative paths before file access
The system SHALL validate and normalize every path that crosses into the Collection repository.

#### Scenario: Reject a path escape
- **WHEN** a UI action, local scan, trash restore, or sync apply request provides an absolute path, `..` segment, empty path segment, NUL/control character, or `.modu_note/` metadata path from an untrusted caller
- **THEN** the repository SHALL reject that path before reading, writing, moving, restoring, or deleting files
- **AND** it SHALL emit a diagnostic with only a redacted or Collection-relative path
- **AND** it SHALL NOT allow the operation to touch files outside the active Collection root

#### Scenario: Allocate a safe filename from a display title
- **WHEN** the user creates or renames a note or folder with a display title
- **THEN** the repository SHALL allocate a safe filesystem name for the target platform
- **AND** duplicate names SHALL receive a deterministic suffix or equivalent non-destructive allocation
- **AND** the display title SHALL remain separate from the raw filename so later title edits do not require unsafe path assumptions

### Requirement: Keep visible folder structure filesystem-derived
The system SHALL derive visible folders from the Collection directory tree instead of requiring mandatory metadata files in every folder.

#### Scenario: Scan visible folders
- **WHEN** the app scans a Collection root
- **THEN** directories outside `.modu_note/` SHALL appear as library folders when they contain notes or user-created subfolders
- **AND** the app SHALL not require a `.folder.json` sidecar in each folder to display it

#### Scenario: Preserve app-initiated folder identity
- **WHEN** the app moves or renames a folder through ModuNote UI
- **THEN** the repository SHALL update its Collection metadata so app-managed references can keep the same folder identity
- **AND** note identities inside moved `.mnote` files SHALL remain unchanged

#### Scenario: Handle external folder moves conservatively
- **WHEN** a folder is moved externally and no reliable app-managed identity can be matched
- **THEN** the app MAY treat that folder as a new folder path after rescan
- **AND** it SHALL still preserve any note identities found inside `.mnote` files
- **AND** it SHALL not corrupt or delete files solely because folder identity could not be reconciled

### Requirement: Resolve Collection locations per platform
The system SHALL resolve Collection roots according to each platform's filesystem and permission model.

#### Scenario: Use a desktop Collection location
- **WHEN** the app runs on a desktop platform
- **THEN** the user SHALL be able to create or open a Collection from an operating-system-approved folder location
- **AND** the same logical Collection layout SHALL be used inside that folder

#### Scenario: Use an Android Collection location
- **WHEN** the app runs on Android
- **THEN** the app SHALL support an app-storage Collection location
- **AND** it SHOULD support a user-approved shared-storage Collection location through a persisted document-tree or equivalent user-granted location reference when platform permissions allow it
- **AND** it SHALL NOT require broad all-files access for the first implementation
- **AND** permission failures SHALL be surfaced as recoverable location-selection errors

#### Scenario: Use an iOS or iPadOS Collection location
- **WHEN** the app runs on iOS or iPadOS
- **THEN** the app SHALL use app-managed document locations for local Collections
- **AND** it SHALL not promise arbitrary external folder access equivalent to desktop
- **AND** Google Drive sync SHALL mirror remote Collection files into an app-managed local Collection rather than requiring direct filesystem access to a Google Drive provider folder

#### Scenario: Pass opaque location references across app boundaries
- **WHEN** app bootstrap, settings, repository, or platform services refer to a Collection root
- **THEN** they SHALL pass an opaque `CollectionLocationRef` or equivalent typed location reference
- **AND** platform-specific path, URI, bookmark, or document-tree details SHALL remain inside the location/file-store implementation

### Requirement: Keep repository responsibilities separate from presentation
The system SHALL place durable Collection storage behind repository interfaces rather than inside widgets or blocs.

#### Scenario: Load a Collection snapshot
- **WHEN** the library shell starts
- **THEN** `LibraryBloc` SHALL request a Collection snapshot through an injected repository boundary
- **AND** filesystem APIs, platform pickers, sync APIs, and codecs SHALL remain outside `LibraryBloc`
- **AND** `LibraryBloc` SHALL publish presentation state derived from the repository snapshot

#### Scenario: Persist a library mutation
- **WHEN** the user creates, edits, favorites, trashes, restores, or permanently deletes a library item
- **THEN** the corresponding event SHALL be persisted through the repository boundary
- **AND** the next library state SHALL reflect the repository's updated Collection snapshot

#### Scenario: Route writes through one active repository session
- **WHEN** the same Collection is active in the app process
- **THEN** repository mutations SHALL be serialized through one active repository session or equivalent single-writer boundary
- **AND** sync-applied mutations SHALL NOT overwrite an editor's unsaved dirty snapshot
- **AND** the first implementation SHALL NOT claim cross-process file-locking safety for two independent app instances editing the same Collection simultaneously
- **AND** external changes from another process SHALL be handled through later rescan, diagnostics, or conflict policy rather than unsafe concurrent writes

#### Scenario: Ignore stale repository work
- **WHEN** a repository load, rescan, save, or sync-derived mutation completes after the active Collection has changed
- **THEN** the application layer SHALL compare the result with the active Collection session or snapshot revision
- **AND** it SHALL reject stale results instead of applying them to the wrong library state

### Requirement: Surface bounded scan diagnostics without blocking the Collection
The system SHALL keep the Collection usable when individual files or folders are malformed, unsupported, or unsafe.

#### Scenario: Scan a Collection with one malformed note
- **WHEN** the scanner finds one malformed `.mnote` file among otherwise valid Collection files
- **THEN** the scanner SHALL skip or quarantine only the malformed file
- **AND** valid folders and notes SHALL remain visible
- **AND** the library SHALL expose a recoverable diagnostic for the malformed file

#### Scenario: Hit scanner safety limits
- **WHEN** a Collection scan exceeds configured depth, file-count, or file-size limits
- **THEN** the scanner SHALL stop or skip the offending subtree according to policy
- **AND** it SHALL emit a diagnostic describing the limit that was reached
- **AND** it SHALL NOT freeze the app while trying to parse the entire tree
- **AND** default limits SHALL be centralized in repository configuration even when the exact numeric defaults are implementation-defined
