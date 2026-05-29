## 0. Scope Gates And External Prerequisites
- [x] 0.1 Treat local Collection storage as Phase A and keep it independently releasable before starting feature-gated Google Drive sync work in Phase B.
- [ ] 0.2 Complete Google Cloud Console prerequisites outside code implementation: project/API enablement, OAuth consent screen, mobile/web client IDs, desktop OAuth client ID, package identifiers, redirect configuration, and signing or bundle identifiers where required.
- [x] 0.3 Document that desktop OAuth client IDs may be compiled into app configuration, client secrets SHALL NOT ship in the app, and `drive.file` remains the only default Drive scope.

## 1. Storage Contracts
- [x] 1.1 Define typed Collection models for root metadata, manifest records, note metadata, settings, rebuildable index records, trash/tombstone records, and diagnostics.
- [x] 1.2 Define versioned JSON envelope contracts for `.mnote`, `.modu_note/collection.json`, `.modu_note/manifest.json`, `.modu_note/settings.json`, `.modu_note/index.json`, `.modu_note/trash.json`, and provider sync state.
- [x] 1.3 Implement codecs that decode required fields, preserve or ignore compatible unknown fields according to contract, reject unsupported schema versions, and never hydrate malformed payloads into partial domain objects.
- [x] 1.4 Define `.mnote` payload sections for metadata, document payload, and asset references, with a metadata-only decode path for library scans.
- [x] 1.5 Define repository save coalescing for editor snapshot persistence so bursty stroke updates do not force a full-file atomic write for every pointer event.
- [x] 1.6 Add unit tests for valid round trips, metadata-only decode, missing required fields, unsupported versions, malformed nested document payloads, and backward-compatible unknown fields.

## 2. Safe Local File Store
- [x] 2.1 Define `CollectionLocationRef`, `CollectionFileStore`, `CollectionAtomicWriter`, `CollectionPathPolicy`, and `CollectionDiagnosticsSink` interfaces with explicit return types and documentation comments.
- [x] 2.2 Implement Collection-relative path validation for UI-created names, local scan results, trash restore targets, and sync-applied remote paths.
- [x] 2.3 Implement safe filename allocation from display titles, including duplicate-name suffixing and rejection of reserved names or `.modu_note/` collisions.
- [x] 2.4 Implement atomic writes for `.mnote`, non-cache metadata, attachment metadata, and provider state using temporary sibling files, flush where supported, atomic replace, and bounded metadata backups or journal entries.
- [x] 2.5 Implement interrupted-write recovery for metadata and `.mnote` files plus rebuild behavior for invalid `index.json`.
- [x] 2.6 Add tests for path traversal, absolute paths, control characters, symlinks, duplicate filenames, interrupted metadata writes, interrupted `.mnote` writes, backup recovery, and stale cache rebuilds.

## 3. Local Repository And Scanner
- [x] 3.1 Define `CollectionRepository`, `CollectionScanner`, `CollectionSnapshot`, repository mutation result, and repository diagnostic types.
- [x] 3.2 Implement Collection creation with `.modu_note/` metadata, default settings, manifest initialization, and empty visible folder state.
- [x] 3.3 Implement Collection open/rescan from real directories and `.mnote` files while ignoring `.modu_note/` from visible library surfaces.
- [x] 3.4 Persist folder and note creation into the Collection root instead of mutating only runtime maps.
- [x] 3.5 Persist editor snapshot saves into the corresponding `.mnote` file and return an acknowledgement only after the repository commit succeeds.
- [x] 3.6 Persist supported binary note assets under a Collection-relative attachment tree and store stable asset references in `.mnote` files.
- [x] 3.7 Generate stable attachment IDs independent of filename/path, enforce configured attachment size limits, and leave attachment deduplication out of the first implementation unless later approved.
- [x] 3.8 Persist favorites, recents, settings, trash, restore, permanent delete, attachment cleanup, and tombstones under `.modu_note/`.
- [x] 3.9 Implement attachment cleanup as a retry-safe background maintenance job that only deletes assets unreferenced by live notes, trash records, tombstones, and pending sync operations.
- [x] 3.10 Add repository tests for create, open, move, external file move, malformed file isolation, missing attachment diagnostics, safe attachment cleanup, restore, permanent delete, restart persistence, single-writer session behavior, and stale snapshot rejection.

## 4. Library And Workspace Integration
- [x] 4.1 Inject the repository into app bootstrap through `RepositoryProvider`, constructor injection, or an equivalent dependency boundary.
- [x] 4.2 Replace hardcoded `LibraryBloc` startup seed data with repository-backed Collection snapshot loading.
- [x] 4.3 Convert library events for create, favorite, recent update, trash, restore, settings, and snapshot-save to repository calls followed by updated snapshot emission.
- [x] 4.4 Convert search flows to repository-provided Collection metadata and durable note identities.
- [x] 4.5 Convert favorites and starred aggregation to persisted Collection metadata.
- [x] 4.6 Convert quick access and recents to repository-backed durable note identities.
- [x] 4.7 Convert template selection to persisted `.mnote` metadata and Collection defaults.
- [x] 4.8 Convert cover selection to persisted `.mnote` metadata.
- [x] 4.9 Add loading, failure, empty Collection, diagnostics, rescan, and stale-Collection states to the library UI where needed.
- [x] 4.10 Keep demo seed data available only through explicit test/demo fixtures.
- [x] 4.11 Add bloc and widget tests that prove data survives repository reload and editor-return waits for durable save acknowledgement.

## 5. Platform Locations
- [x] 5.1 Implement desktop Collection open/create flows for user-selected folders.
- [x] 5.2 Implement Android app-storage Collection roots.
- [x] 5.3 Implement Android user-approved shared-storage roots through a permission-aware location abstraction rather than broad all-files access, with feature gating if OEM-specific SAF behavior is not release-ready.
- [x] 5.4 Implement iOS/iPadOS app-managed local Collection roots and avoid arbitrary-folder claims in UI copy.
- [x] 5.5 Add tests for platform-location decisions and recoverable permission failures where they can be covered without real device permissions.
- [x] 5.6 Add manual/device verification notes for Android SAF grant persistence, permission revocation, and recoverable access failures.

## 6. Sync Adapter Foundation
- [x] 6.1 Define `CollectionSyncAdapter`, `CollectionSyncCoordinator`, provider registry records, provider capabilities, sync operation journal, remote change DTOs, sync result types, conflict records, and redacted sync diagnostics.
- [x] 6.2 Implement single-flight sync coordination per `{collectionId, providerId}` with coalesced reruns.
- [x] 6.3 Add a bounded debounce/throttle policy for automatic sync triggers from repository saves, filesystem watcher events, and app-resume rescans, while allowing manual sync to bypass the delay but not single-flight execution.
- [ ] 6.4 Implement idempotent operation journal handling for upload, download, move, delete, tombstone propagation, and conflict-copy creation.
- [x] 6.5 Store provider state under `.modu_note/sync/providers/<providerId>.json` without credentials.
- [ ] 6.6 Implement tombstone compaction as a non-blocking maintenance job that waits for provider acknowledgement or cursor advancement and skips tombstones referenced by pending operations.
- [ ] 6.7 Implement initial reconciliation when a remote provider already contains Collection files and provider mapping state is missing or new.
- [ ] 6.8 Implement provider-state reset behavior for disconnect/reconnect or corrupt provider state without deleting local files.
- [ ] 6.9 Add fake-adapter tests for initial sync with existing remote content, incremental sync, provider-state reset, bursty local-change coalescing, retry after partial failure, open-dirty-note protection, delete propagation, conflict copy, duplicate note IDs, tombstone acknowledgement, tombstone compaction, and run-summary diagnostics.

## 7. Google Drive Provider
- [ ] 7.1 Add approved Google Drive dependencies during the apply stage: mobile/web Google OAuth support, desktop system-browser OAuth support, `googleapis`, and secure credential storage.
- [ ] 7.2 Consume pre-provisioned mobile/web Google OAuth client configuration through platform-supported Google Sign-In on Android, iOS, and web targets where enabled.
- [ ] 7.3 Implement macOS, Linux, and Windows Google account authentication through a pre-provisioned Desktop app OAuth client, system-browser OAuth, local redirect URI, PKCE, `state` validation, loopback redirect handling, and platform secure credential storage.
- [ ] 7.4 Request exactly `DriveApi.driveFileScope` / `https://www.googleapis.com/auth/drive.file` for the first Google Drive implementation.
- [ ] 7.5 Implement `GoogleDriveCollectionSyncAdapter` against Drive v3 with a user-visible remote Collection folder.
- [ ] 7.6 Persist remote folder IDs, file IDs, revision markers, change cursors, operation IDs, and last-run summaries in provider state.
- [ ] 7.7 Implement Drive folder/file creation, metadata updates, resumable uploads where appropriate, downloads, deletes, and change-token pagination.
- [ ] 7.8 Validate remote names, paths, MIME types, parentage, file sizes, revisions, and unsupported Google Workspace files before applying changes locally.
- [ ] 7.9 Bridge token expiry, refresh failure, missing credentials, and revoked `drive.file` grants into explicit auth-required or permission-denied provider states while preserving local pending work.
- [ ] 7.10 Add adapter tests with a fake Drive gateway for mobile auth, desktop local-redirect auth, token refresh success, refresh failure, permission revocation, auth-required, permission-denied, network, rate-limit, quota, malformed remote item, conflict, tombstone acknowledgement, tombstone compaction, and cursor-reset cases.

## 8. UX, Privacy, And Diagnostics
- [ ] 8.1 Add Settings copy and states for Google Drive account, remote folder location, last sync, pending work, reconnect-required authentication state, disconnect behavior, and recoverable errors.
- [ ] 8.2 Add user-visible diagnostics for malformed local files, duplicate note IDs, path rejections, interrupted-write recovery, and sync conflicts.
- [ ] 8.3 Add permanent-delete confirmation that includes item name, item type, count, local recoverability, and pending sync implications.
- [ ] 8.4 Ensure diagnostics and exported Collection files do not expose absolute paths, document payloads, thumbnails, OAuth tokens, refresh tokens, or full account identifiers.
- [ ] 8.5 Add widget tests for empty states, destructive confirmations, sync status, reconnect-required auth state, conflict diagnostics, and accessible long-running status text.

## 9. Verification
- [x] 9.1 Run targeted storage, repository, sync coordinator, library bloc, and library widget tests.
- [x] 9.2 Run `flutter analyze`.
- [x] 9.3 Run `openspec validate add-collection-filesystem-storage --strict`.
