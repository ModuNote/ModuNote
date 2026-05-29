## ADDED Requirements
### Requirement: Provide provider-neutral Collection sync adapters
The system SHALL define Collection sync through provider-neutral adapter interfaces so sync providers can be added without changing library presentation code.

#### Scenario: Sync through an adapter boundary
- **WHEN** sync is enabled for a Collection
- **THEN** the sync coordinator SHALL talk to a `CollectionSyncAdapter` or equivalent provider-neutral contract
- **AND** `LibraryBloc` SHALL not depend directly on Google Drive, OneDrive, FTP, or provider-specific SDK APIs
- **AND** local Collection file scanning and remote sync transport SHALL remain separate concerns

#### Scenario: Add a future sync provider
- **WHEN** a future OneDrive, FTP, or other sync provider is added
- **THEN** it SHALL implement the sync adapter contract
- **AND** it SHALL register provider capabilities and provider-owned state through the same provider-neutral sync registry shape
- **AND** it SHALL not require rewriting `.mnote` serialization, Collection scanning, or library UI state projection

#### Scenario: Persist provider-specific sync state
- **WHEN** a sync provider needs to store remote IDs, cursors, operation journals, capabilities, or last-run metadata
- **THEN** it SHALL store that state under `.modu_note/sync/providers/<providerId>.json` or an equivalent provider-scoped metadata file
- **AND** that state SHALL remain separate from credentials and from local Collection scanning caches
- **AND** the provider ID SHALL be stable enough for future settings and diagnostics to identify the provider

### Requirement: Support Google Drive as the first sync provider
The system SHALL support Google Drive as the first remote Collection sync provider.

#### Scenario: Connect a Collection to Google Drive
- **WHEN** the user enables Google Drive sync for a Collection
- **THEN** the app SHALL authenticate through the platform-supported Google OAuth flow
- **AND** it SHALL request exactly `https://www.googleapis.com/auth/drive.file` or the equivalent `DriveApi.driveFileScope` constant for the first implementation
- **AND** it SHALL NOT request broader Drive scopes such as `drive`, `drive.readonly`, or `drive.metadata` unless a later approved change requires them
- **AND** it SHALL associate the local Collection with a user-visible remote Google Drive folder
- **AND** it SHALL store remote mapping metadata under `.modu_note/sync/providers/google_drive.json`
- **AND** it SHALL not store OAuth access tokens or refresh tokens inside the Collection folder

#### Scenario: Sync local and remote Collection changes
- **WHEN** Google Drive sync runs
- **THEN** the app SHALL upload local `.mnote` and supported metadata changes to Google Drive
- **AND** it SHALL download remote changes into the local Collection root
- **AND** it SHALL preserve Collection-relative folder structure where Google Drive APIs provide enough remote identity information

#### Scenario: Initial sync finds existing remote Collection content
- **WHEN** Google Drive sync connects to a remote Collection folder that already contains ModuNote files from another device
- **THEN** the adapter SHALL treat the run as an initial reconciliation scan
- **AND** it SHALL validate remote items before applying them locally
- **AND** it SHALL merge safe remote notes into the local Collection without deleting local files solely because remote mapping state was not known yet
- **AND** conflicts SHALL follow the normal conflict-copy policy

### Requirement: Use the official Flutter Google Drive client path
The system SHALL implement Google Drive sync through platform-appropriate Google OAuth and Google API client packages unless a later approved change replaces that integration.

#### Scenario: Build an authenticated Drive client
- **WHEN** the Google Drive adapter needs to call Drive APIs
- **THEN** mobile and web targets MAY authenticate the user with `google_sign_in` or the platform-endorsed Google Sign-In implementation
- **AND** desktop targets SHALL authenticate the user through system-browser OAuth with a local redirect URI
- **AND** the adapter SHALL obtain an authenticated Google API HTTP client through the platform-specific auth gateway
- **AND** it SHALL call Drive v3 through the Dart `googleapis` `DriveApi` client
- **AND** it SHALL NOT ship service account credentials inside the Flutter app

#### Scenario: Store synced Collection content in Drive
- **WHEN** the adapter creates the remote root for a Collection
- **THEN** it SHALL create or select a normal user-visible Drive folder for the Collection content
- **AND** it SHALL NOT store the main Collection body inside Drive `appDataFolder`
- **AND** it MAY use app-owned Drive file properties for compact metadata such as Collection ID, note ID, relative-path fingerprint, and schema version
- **AND** hidden app-data storage MAY be considered only for provider-private bookkeeping in a later approved change

#### Scenario: Use Google Drive sync on desktop platforms
- **WHEN** the app runs on macOS, Linux, or Windows and Google Drive sync is enabled
- **THEN** the app SHALL use Google's installed-app OAuth flow with a Desktop app OAuth client
- **AND** it SHALL open the user's system browser for authorization
- **AND** it SHALL receive the authorization response through a local redirect URI using loopback on `127.0.0.1` or `[::1]`
- **AND** it SHALL validate PKCE and `state` before exchanging the authorization code for tokens
- **AND** it SHALL store long-lived credentials only in platform secure storage
- **AND** it SHALL NOT use an embedded webview, service-account private key, copy/paste out-of-band flow, or broader Drive scope as a desktop workaround

### Requirement: Resolve Google Drive conflicts safely
The system SHALL handle Google Drive conflicts without silently discarding local or remote note data.

#### Scenario: Detect a note conflict
- **WHEN** a local `.mnote` file and its Google Drive remote counterpart both changed since the last synced revision
- **THEN** the sync coordinator SHALL keep both versions
- **AND** it SHALL create a conflict copy with a clear user-visible suffix or equivalent recoverable representation
- **AND** it SHALL record enough diagnostic metadata to explain the conflict source

#### Scenario: Detect duplicate note identities
- **WHEN** sync or external file movement creates two `.mnote` files with the same stable note identifier
- **THEN** the app SHALL keep both files recoverable
- **AND** it SHALL surface a duplicate-identity diagnostic rather than deleting one version automatically
- **AND** conflict bookkeeping SHALL distinguish files by note identifier, Collection-relative path, and content fingerprint or provider revision rather than note identifier alone

#### Scenario: Sync a permanent delete
- **WHEN** the user permanently deletes a local note or folder while Google Drive sync is enabled
- **THEN** the repository SHALL record a durable tombstone before the local recoverable record is removed
- **AND** the sync coordinator SHALL propagate the delete intent to Google Drive through the adapter
- **AND** a later remote change SHALL NOT silently resurrect the deleted local item unless conflict policy explicitly creates a recoverable conflict copy

#### Scenario: Compact acknowledged tombstones
- **WHEN** every enabled sync provider has acknowledged a tombstone or advanced its change cursor beyond the delete operation
- **THEN** the repository MAY compact the tombstone after a bounded retention period through a background maintenance job
- **AND** the compacted tombstone SHALL leave enough aggregate diagnostic information to explain that a delete was synced without retaining unnecessary note metadata indefinitely
- **AND** unacknowledged tombstones SHALL remain durable across app restarts
- **AND** compaction SHALL NOT remove tombstones still referenced by a pending sync operation journal
- **AND** compaction SHALL NOT block editor saves, library navigation, Collection open, or foreground sync reconciliation

### Requirement: Keep sync credentials outside Collection files
The system SHALL keep provider credentials in platform secure storage rather than in Collection files.

#### Scenario: Persist sync state
- **WHEN** Google Drive sync completes
- **THEN** `.modu_note/sync/providers/google_drive.json` MAY store remote file IDs, revision markers, sync cursors, operation IDs, run summaries, and last-sync timestamps
- **AND** OAuth access tokens, refresh tokens, and account secrets SHALL be stored only in platform secure storage
- **AND** exporting or sharing a Collection folder SHALL not expose Google account credentials

#### Scenario: Reset provider sync state
- **WHEN** the user disconnects and reconnects Google Drive, or provider state is missing, corrupt, or intentionally reset
- **THEN** the next sync SHALL run as an initial reconciliation scan for that provider
- **AND** the adapter SHALL NOT delete local files solely because remote mapping state is absent
- **AND** the adapter SHALL rebuild provider mapping state from validated local and remote Collection items where possible
- **AND** unrecoverable provider-state corruption SHALL be surfaced as a redacted diagnostic

#### Scenario: Require reauthentication after credential or grant failure
- **WHEN** a Google Drive access token cannot be refreshed, credentials are missing, or the user revokes the `drive.file` grant
- **THEN** the Google Drive auth gateway or adapter SHALL return an `auth-required` or `permission-denied` provider state instead of silently queueing protected remote work forever
- **AND** the sync coordinator SHALL pause protected Drive operations for that provider until the user reconnects
- **AND** local Collection writes and pending operation journal entries SHALL remain durable
- **AND** Settings SHALL be able to present a reconnect action from the provider state without reading OAuth secrets

### Requirement: Run sync through a single-flight, resumable coordinator
The system SHALL coordinate sync runs so remote and local reconciliation is idempotent, observable, and safe to retry.

#### Scenario: Start sync while another run is active
- **WHEN** a sync request arrives for the same Collection and provider while a sync run is already active
- **THEN** the coordinator SHALL avoid starting a second concurrent reconciliation run
- **AND** it SHALL either ignore the duplicate request or coalesce one follow-up run after the active run finishes
- **AND** the run summary SHALL make the final state visible to settings or diagnostics

#### Scenario: Coalesce bursty local change triggers
- **WHEN** repository saves, filesystem watcher events, or app-resume rescans request sync repeatedly within a short interval
- **THEN** automatic sync triggers SHALL be debounced or throttled per `{collectionId, providerId}`
- **AND** repeated dirty signals SHALL collapse into one pending sync run or one follow-up run after the active run finishes
- **AND** a user-requested manual sync MAY bypass the debounce delay
- **AND** manual sync SHALL still respect single-flight execution and the idempotent operation journal

#### Scenario: Resume after a partial sync failure
- **WHEN** upload, download, move, or delete work fails partway through a sync run
- **THEN** the coordinator SHALL keep an idempotent operation journal for unfinished work
- **AND** a later retry SHALL continue or safely redo operations without duplicating notes or losing delete intent
- **AND** the user SHALL receive a recoverable provider error category such as auth-required, permission-denied, network, rate-limit, quota, conflict, malformed-remote-item, or cursor-reset

#### Scenario: Avoid overwriting an open dirty note
- **WHEN** sync downloads a remote change for a note that is currently open with unsaved local editor changes
- **THEN** the coordinator SHALL NOT overwrite the editor's dirty snapshot
- **AND** it SHALL defer the remote apply until the local save boundary is resolved or create a recoverable conflict copy
- **AND** the result SHALL be visible through sync diagnostics or conflict UI

### Requirement: Validate remote Drive changes before applying locally
The system SHALL treat Google Drive change data as untrusted input until it is validated against Collection rules.

#### Scenario: Reject an unsafe remote item
- **WHEN** Google Drive reports a file or folder change with an unsafe name, path escape, unsupported MIME type, unexpected parentage, excessive size, or stale revision
- **THEN** the sync adapter SHALL reject or quarantine that remote item before writing to local storage
- **AND** it SHALL emit a redacted diagnostic that identifies the provider, remote item category, and recovery action
- **AND** it SHALL NOT overwrite local Collection files with unvalidated remote content

#### Scenario: Use Drive change cursors incrementally
- **WHEN** Google Drive sync has completed an initial scan
- **THEN** the adapter SHALL persist Drive change cursors or start-page tokens in provider state
- **AND** later sync runs SHALL use paginated change listing when possible instead of repeatedly scanning the entire Drive folder
- **AND** cursor resets SHALL be surfaced as recoverable sync diagnostics
