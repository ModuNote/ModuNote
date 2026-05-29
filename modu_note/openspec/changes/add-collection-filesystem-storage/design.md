## Context
ModuNote currently models the library shell as runtime-local `LibraryBloc` state. That was useful for validating folder-first navigation, discovery surfaces, recovery UI, settings, and editor handoff, but it is not a real storage model. The next step is to make the library durable without turning notes into one opaque archive file.

The desired product language is `Collection`. A Collection should feel like an Obsidian-style folder tree: users can understand the files on disk, move note files through platform file tools where allowed, and sync the same directory-shaped data through a provider. Unlike Obsidian, ModuNote stores ink documents, so note files should use a ModuNote-specific `.mnote` JSON format rather than Markdown as the primary document body.

## Goals
- Make the Collection root the durable unit that users create, open, sync, and back up.
- Keep user-visible folders and note files readable at the filesystem level.
- Avoid a single zip-like primary storage file because it makes incremental saves, external moves, sync conflict isolation, and partial recovery harder.
- Avoid mandatory `.folder.json` files in every folder for the first version.
- Keep app-specific settings, index/cache data, sync state, and trash records under a root `.modu_note/` directory.
- Persist stable note identity inside each `.mnote` file so moved files can be recognized after a rescan.
- Treat durable files as versioned envelopes with explicit schema handling rather than as ad hoc JSON maps.
- Make repository writes atomic and recoverable before the library shell depends on them.
- Coalesce bursty local writes and filesystem-change notifications before automatic sync work starts.
- Run attachment garbage collection and tombstone compaction as safe background maintenance rather than foreground UI work.
- Surface Google Drive authentication expiry or permission revocation as an explicit reconnect state.
- Validate all Collection-relative paths from UI, local scans, and remote sync before touching the filesystem.
- Keep folder identity path-based for external filesystem changes in the first version, while preserving IDs for app-initiated moves through the local manifest.
- Add only Google Drive sync first, using least-privilege Google Drive access through a provider adapter boundary that can later support OneDrive, FTP, or other providers.

## Non-Goals
- Do not implement realtime multi-device collaboration.
- Do not support OneDrive, FTP, iCloud, Dropbox, Syncthing, or WebDAV in the first sync implementation.
- Do not require arbitrary-folder access on iOS/iPadOS.
- Do not make Google Drive the local source of truth; local Collection files remain authoritative while sync reconciles remote changes.
- Do not store OAuth access tokens inside the Collection folder or `.modu_note/` files.
- Do not implement cross-process file locking for multiple independent app instances editing the same Collection in the first version.
- Do not require attachment content deduplication in the first version.

## Delivery Phasing
The proposal is larger than a single storage refactor, so delivery should be gated:

- Phase A: local Collection storage, codecs, atomic writes, repository-backed library state, platform locations, trash/settings persistence, diagnostics, and tests.
- Phase B: sync adapter foundation, Google Drive OAuth/API integration, provider state, reconnect UI, and sync diagnostics.

Phase A should be independently releasable. Phase B should stay behind feature-gated UI entry points until Phase A is stable and tested, so Google Drive complexity does not block durable local notes.

## Filesystem Layout
The first durable layout should be:

```text
Collection Name/
  .modu_note/
    collection.json
    manifest.json
    settings.json
    index.json
    trash.json
    sync/
      providers/
        google_drive.json
  _attachments/
    pdf/
      lecture-pack.pdf
  Courses/
    Linear Algebra.mnote
    Algorithms.mnote
  Projects/
    Architecture Ideas.mnote
```

`collection.json` stores Collection-level identity and format metadata. `manifest.json` stores durable app-owned identity mappings and write epochs that should not be treated as a rebuildable cache. `settings.json` stores preferences scoped to that Collection. `index.json` is a rebuildable cache for scan performance. `trash.json` tracks recoverable deletes and minimal tombstone records. `sync/providers/google_drive.json` stores Google Drive remote mapping metadata, cursors, revision markers, provider tombstone acknowledgements, and last-run summaries, but not credentials.

| File | Primary record types |
| ---- | -------------------- |
| `.modu_note/collection.json` | Collection ID, format version, created/updated metadata |
| `.modu_note/manifest.json` | app-owned folder/note path hints, write epochs, identity reconciliation hints |
| `.modu_note/settings.json` | Collection-scoped preferences and defaults |
| `.modu_note/index.json` | rebuildable scan cache and derived presentation index |
| `.modu_note/trash.json` | recoverable trash entries, original paths, delete timestamps, attachment references, minimal tombstones |
| `.modu_note/sync/providers/google_drive.json` | remote IDs, revisions, cursors, pending operation IDs, tombstone acknowledgement state, last-run summaries |

Each `.mnote` file stores the note's stable note ID, display title, document JSON, template/cover metadata, last-opened metadata, and restore snapshot fields needed to seed `WorkspaceBloc`.

Binary note assets such as PDF backgrounds should live in a dedicated Collection-relative attachment tree, initially `_attachments/`. The `.mnote` file should reference attachments by stable asset ID and Collection-relative path rather than embedding binary payloads. Attachment files are user content, so they should sync with the Collection and participate in trash/permanent-delete policy instead of being hidden inside provider credentials or rebuildable cache files. Attachment IDs should be generated by the repository, independent of filename and path. UUID/ULID-style IDs are acceptable for the first version; content-addressed IDs and deduplication can be added later if needed. Duplicate imports may create duplicate attachment files in the first version.

## Durable File Contracts
All durable JSON files should use a small envelope:

```json
{
  "kind": "modu.note",
  "schemaVersion": 1,
  "createdBy": "ModuNote",
  "payload": {}
}
```

The `kind` distinguishes `.mnote`, Collection metadata, settings, manifest, trash, and sync-state files. `schemaVersion` is mandatory and must be checked before using the payload. Unknown compatible fields may be preserved or ignored according to the codec contract, but unsupported major schema versions must produce a typed diagnostic instead of a partial load.

`.mnote` payloads should separate note metadata from the ink document payload with top-level payload sections such as `metadata`, `document`, and optional `assets`. This keeps library scans able to read note titles, IDs, timestamps, cover/template metadata, and fingerprints without hydrating full ink documents unless the editor is opening the note or sync needs content hashes. Codecs should provide a metadata-only decode path so a large ink document does not need to be materialized for normal library listing.

## Write And Recovery Policy
The local repository should use an atomic write helper for every durable file, including `.mnote` note files and non-cache `.modu_note/` metadata:

1. Encode and validate the next envelope in memory.
2. Write to a temporary sibling file inside the same directory.
3. Flush the file data where the platform API supports it.
4. Replace the target with an atomic rename or platform-equivalent replace.
5. Keep a bounded backup or journal entry for metadata files whose corruption would affect Collection discovery.

If a prior write was interrupted, the repository should recover from the newest valid target, backup, or journal entry and emit a diagnostic describing the recovery action. User-visible `.mnote` files remain the primary source for notes and must not be written through a weaker path than metadata files. Rebuildable `index.json` may be deleted and rebuilt if invalid.

Editor snapshot persistence should be debounced or otherwise coalesced at the repository boundary so stroke-level bursts do not force full-file atomic writes on every pointer event. The first version should prefer periodic whole-file `.mnote` commits plus explicit save acknowledgement over an append-only stroke journal; an incremental journal can be proposed later if profiling shows whole-file commits are too slow.

## Path And External Input Policy
Every path crossing into the repository must become a validated Collection-relative path before use.

- Reject absolute paths, `..` segments, empty segments, NUL/control characters, platform-reserved names, and any path that resolves into `.modu_note/` unless the caller is an internal metadata writer.
- Allocate safe filenames from note and folder titles instead of trusting display titles as raw path names.
- Resolve canonical paths and ensure the result stays inside the active Collection root before read, write, move, restore, or delete operations.
- Ignore or diagnose symlinks by default in the first implementation. Do not follow symlinks during scans or sync apply unless a later spec explicitly allows them.
- Apply depth, file-count, and file-size limits during scans so malformed or adversarial folders do not freeze the app.

Malformed `.mnote` files should not block the whole Collection from opening. The scanner should skip the invalid file, surface a redacted diagnostic, and keep the rest of the Collection usable.

Default scan limits may be implementation-defined in the first version, but they should be centralized in repository configuration and surfaced in diagnostics when reached.

## Platform Storage Decisions
- Desktop: allow a user-selected folder to be opened or created as a Collection when the OS grants access.
- Android: support app storage and user-approved shared storage. Shared storage should use the platform's document-tree permission model, such as Storage Access Framework-backed locations, rather than requesting broad all-files access for the first implementation.
- iOS/iPadOS: use app-managed document locations for local Collections. Do not claim arbitrary external folder access. Google Drive sync should mirror a remote Collection into the app-managed local Collection rather than treating Google Drive's Files provider folder as a stable local root.
- All platforms: use the same logical Collection layout once a root path has been resolved.

The application should pass opaque `CollectionLocationRef` values through app and repository boundaries instead of raw path strings. Desktop implementations may resolve to normal filesystem paths. Android shared-storage implementations may resolve to persisted document-tree references. iOS implementations may resolve to app-managed document roots. The rest of the repository should depend on a file-store port, not on platform-specific picker or URI APIs.

## Repository Boundary
`LibraryBloc` should not call `dart:io`, Google APIs, or platform pickers. A repository boundary should own durable storage:

- `CollectionRepository` loads and saves local Collection snapshots.
- `CollectionFileStore` performs typed filesystem reads and writes.
- `CollectionScanner` rebuilds in-memory projections from files and `.modu_note/` metadata.
- `CollectionCodec` serializes and deserializes `.mnote`, `collection.json`, settings, index, and trash records.
- `CollectionLocationService` resolves platform-specific root locations and user folder selections.
- `CollectionDiagnosticsSink` records redacted storage and sync diagnostics.

`LibraryBloc` should consume a snapshot from `CollectionRepository` and emit UI state from that snapshot. Create, rename, favorite, trash, restore, and snapshot-save events should call repository methods, then publish the repository's updated snapshot.

Repository snapshots should carry a monotonic snapshot revision or epoch. `LibraryBloc` and editor-return handoff code should use that revision to avoid applying stale async load, rescan, or save results after the active Collection changes.

The first version should enforce single-writer semantics inside one app process by routing Collection writes through one active repository session per Collection. It should not claim cross-process locking safety for two independent desktop app instances editing the same Collection. If sync or external file changes touch a note that is currently open with unsaved local changes, the repository and coordinator should defer the remote apply or create a conflict copy rather than overwriting the editor's dirty snapshot.

## Sync Boundary
Sync should be isolated from local storage behind an adapter contract:

- `CollectionSyncAdapter` owns remote-provider operations such as connect, list changes, download, upload, delete, and conflict metadata.
- `GoogleDriveCollectionSyncAdapter` is the only first implementation.
- `CollectionSyncCoordinator` compares local Collection state with adapter state and applies a deterministic reconciliation policy.
- Credentials must live in platform secure storage. `.modu_note/sync/providers/google_drive.json` may store remote folder IDs, file IDs, revision tokens, change cursors, pending operation IDs, and last successful sync metadata, but not access or refresh tokens.
- Provider registration should use a provider-neutral registry shape so future `onedrive`, `ftp`, or other providers do not require a Google-specific state schema.

Future OneDrive or FTP support should add new adapters without changing `LibraryBloc` or the `.mnote` codec.

## Google Drive Integration
The first Google Drive implementation should follow platform-appropriate Google OAuth and Drive API flows:

- Use platform-supported Google Sign-In on Android, iOS, and web targets where the app enables those platforms.
- Use system-browser installed-app OAuth with a local redirect URI on macOS, Linux, and Windows desktop targets.
- Keep authentication behind a `GoogleDriveAuthGateway` or equivalent port so mobile/web and desktop authentication implementations can be swapped without changing sync reconciliation.
- Use `googleapis` `DriveApi` for Drive v3 file, folder, upload, download, and change-list operations.
- Request exactly `DriveApi.driveFileScope` / `https://www.googleapis.com/auth/drive.file` for the first implementation. Do not request full Drive access unless a later approved requirement needs it.
- Store Collection content in a user-visible Drive folder, for example `Modu Note Collections/<Collection name>/`, so the sync model still feels like folder-based storage.
- Do not use Drive `appDataFolder` for the main Collection because it is hidden from the user and cannot be shared or trashed like normal Drive files. It may be considered later only for provider-private bookkeeping.
- Use Drive file `appProperties` for compact app-owned metadata such as Collection ID, note ID, relative-path fingerprint, and schema version where useful for recovery.
- Use resumable uploads for `.mnote` and metadata writes when the adapter cannot confidently bound payload size or network stability.
- Use Drive changes tokens for incremental sync after the initial remote scan.

Platform support should be explicit:

- Android, iOS, and web MAY use the official `google_sign_in` plugin path where the project targets those platforms.
- macOS, Linux, and Windows SHALL use a desktop OAuth implementation based on a Desktop app OAuth client, system browser, PKCE, `state` validation, local redirect URI handling, loopback redirect on `127.0.0.1` or `[::1]`, secure long-term token storage, and no embedded webview, copy/paste OOB flow, service-account key, or broad Drive scope.
- Desktop OAuth SHALL treat `drive.file` as the only default Drive scope and SHALL not request `drive`, `drive.readonly`, or `drive.metadata` in the first implementation.
- The sync/auth boundary must allow the Google Drive adapter to swap `GoogleDriveAuthGateway` implementations per platform without changing Collection scanning, `.mnote` codecs, or `LibraryBloc`.

Desktop OAuth client IDs for the `drive.file` scope may be compiled into the app configuration because OAuth client IDs are not secrets. The app must not ship a desktop client secret. PKCE, `state` validation, system-browser authorization, and least-privilege scope remain the risk controls for the first version.

The Google Drive adapter must validate remote items before applying them locally. It should reject or quarantine remote paths that escape the Collection root, unsupported Google Workspace document types, oversized files, unexpected MIME types, duplicate parentage that cannot map to the Collection tree, and stale revision data that would overwrite a newer local save.

If a Google Drive access token expires and refresh succeeds, the adapter may continue without user interruption. If refresh fails, credentials are missing, or the user revokes the `drive.file` grant, the adapter should return a durable `auth-required` or `permission-denied` provider state. The coordinator should pause protected remote operations for that provider, keep local pending work in the operation journal, and let Settings present a reconnect action rather than silently retrying forever.

If provider state is missing, corrupt, or intentionally reset after disconnect/reconnect, the next sync should fall back to an initial reconciliation scan. Missing remote mapping state must not be interpreted as permission to delete local files.

## Sync Lifecycle
Only one sync run should be active per `{collectionId, providerId}`. If another sync is requested while one is running, the coordinator should coalesce a rerun rather than running two reconcilers at once.

Repository saves, app lifecycle rescans, and filesystem watcher events should not start one sync run per event. Automatic sync triggers should pass through a bounded debounce or throttle policy keyed by `{collectionId, providerId}` and collapse repeated dirty signals into one pending run. A user-requested manual sync may bypass the debounce delay, but it must still respect the single-flight coordinator and idempotent journal.

The coordinator should maintain an idempotent operation journal for uploads, downloads, moves, deletes, and conflict-copy creation. A partially failed sync should produce a `CollectionSyncRunSummary` with counts, provider error category, recovery action, and a run ID that can be shown in settings or diagnostics without exposing file contents or account secrets.

## Conflict Policy
The first version should prefer simple and explicit conflict handling:

- If local and remote versions both changed since the last synced revision, keep both by creating a conflict copy with a clear suffix.
- If a note file moved but its internal note ID is unchanged, treat it as the same note at a new relative path.
- If two files have the same note ID after external edits, keep both files visible and surface a recoverable duplicate-ID warning in repository diagnostics. The conflict model should key records by note ID, Collection-relative path, and content fingerprint rather than note ID alone.
- Permanent delete should create a durable tombstone before removing recoverable local files. The sync coordinator uses tombstones to propagate deletes and to avoid resurrecting remote copies that were deleted locally. Tombstones should be retained until every enabled provider has acknowledged the delete or advanced its cursor beyond the delete operation, then compacted according to a bounded retention policy.
- Folder identity may change after external manual moves if no app-managed manifest entry can reconcile it. Note identity must remain stable because the ID is inside the `.mnote` file.

## Maintenance Jobs
Cleanup work should be explicit and low priority. Unreferenced attachment cleanup and tombstone compaction should run as background maintenance jobs that can be paused, resumed, or retried without blocking editor saves, library navigation, Collection open, or the foreground sync reconciliation path.

Attachment garbage collection must be conservative. The repository should delete an attachment only after the scanner, manifest/trash metadata, tombstones, and pending sync operation journal agree that no live note, recoverable trash item, tombstone, or remote operation still references it. Maintenance summaries should be redacted and bounded so they are useful for diagnostics without exposing document payloads.

## Diagnostics, Privacy, And UX
Diagnostics should be actionable but redacted by default:

- Include diagnostic ID, Collection ID, operation, component, severity, stable error code, Collection-relative path, note ID when safely decoded, schema version, recovery action, and timestamp.
- Exclude absolute local paths, ink document payloads, thumbnails, OAuth tokens, account secrets, and full Google account identifiers.
- Settings should disclose what Google Drive sync uploads, which account is connected, where the remote folder is stored, what disconnect does, and whether local changes are pending.
- Settings should show when Google Drive requires reauthentication because credentials expired, refresh failed, or the Drive grant was revoked, and should provide a reconnect action without discarding pending local changes.
- Permanent delete UI should confirm item name, type, and count before deleting. Cancel should be the safe default.
- Long-running open, scan, and sync operations should expose progress or status text that can be announced by assistive technologies.

## Migration Plan
1. Introduce repository interfaces, codecs, and in-memory fake implementations without changing UI behavior.
2. Add local filesystem repository and scanner tests using temporary directories.
3. Add atomic write, path validation, malformed-file diagnostics, and cache rebuild behavior.
4. Replace hardcoded `LibraryBloc` bootstrap with repository snapshot loading.
5. Persist note creation, snapshot save, settings, favorites, and trash through the repository.
6. Add platform location resolution.
7. Add Google Drive adapter and sync coordinator behind feature-gated UI entry points.
8. Remove or quarantine seed data so it is used only for tests and demos.

## Risks / Trade-offs
- Filesystem watching differs by platform. Mitigation: support explicit rescan on app resume, Collection reopen, and manual refresh before adding realtime watchers.
- Root `.modu_note/index.json` can become stale if users edit files externally. Mitigation: make it rebuildable and treat `.mnote` files as authoritative.
- iOS arbitrary folder access is constrained. Mitigation: document app-managed local Collections and Google Drive mirroring instead of promising desktop-equivalent folder selection.
- Google Drive conflict behavior is provider-specific. Mitigation: isolate provider details inside the adapter and keep conflict copies local and visible.
- Google Drive full-access scopes would increase review and privacy burden. Mitigation: use `drive.file` for the first implementation and design any future broader access as a separate OpenSpec change.
- Atomic write semantics vary by platform and storage provider. Mitigation: keep a file-store abstraction, test with temporary directories, and add platform-specific tests or manual verification for Android shared storage and iOS document roots before release.
