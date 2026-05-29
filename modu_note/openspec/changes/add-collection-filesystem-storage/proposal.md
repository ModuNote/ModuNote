# Change: Add Collection filesystem storage and Google Drive sync boundary

## Why
The current library shell is runtime-local and seeded with example data, so user-created folders, notes, settings, trash state, and restore snapshots do not survive app restart. ModuNote needs an Obsidian-like folder-based storage model while using product language that fits the app: a user opens or creates a **Collection**, not a Vault.

## What Changes
- Introduce a durable `Collection` root as the filesystem-backed unit that contains user-visible folders and note files.
- Store app-specific Collection metadata in a hidden root `.modu_note/` directory rather than scattering required sidecar files into every folder.
- Define versioned JSON envelopes for Collection metadata and `.mnote` files so future migrations can be handled explicitly.
- Require atomic writes, recoverable metadata updates, path containment checks, filename allocation, and malformed-file diagnostics before replacing runtime-local state.
- Persist ink notes as individual `.mnote` files that carry stable note identity, editor document JSON, template/cover metadata, and restore snapshot state.
- Define platform-specific Collection location rules for desktop, Android, and iOS/iPadOS based on what each platform can safely expose.
- Replace runtime-local library bootstrap with a repository-backed Collection snapshot while keeping `LibraryBloc` focused on orchestration and presentation state.
- Add a sync boundary with a provider-neutral adapter contract and a first Google Drive adapter using platform-appropriate Google OAuth and the Google Drive API client flow.
- Store Collection content in a user-visible Google Drive folder with explicit `https://www.googleapis.com/auth/drive.file` access; reserve hidden app-data storage only for provider-private bookkeeping if it is needed later.
- Coalesce bursty local save and filesystem-change triggers before sync, and run tombstone or attachment cleanup as non-blocking maintenance work.
- Surface Google Drive token expiry, refresh failure, or permission revocation as a user-actionable reconnect state instead of silently retrying protected remote operations forever.
- Keep OneDrive, FTP, and other sync providers out of scope for the first implementation while ensuring they can be added through the same adapter boundary.

## Scope And Phasing
This change is intentionally broad, so implementation approval should treat it as two ordered delivery gates rather than one all-or-nothing milestone:

- **Phase A: Local Collection storage** delivers durable Collection roots, `.mnote` files, repository-backed library state, platform location resolution, trash/settings persistence, and local recovery diagnostics.
- **Phase B: Google Drive sync** starts only after Phase A is usable and covered by tests. It adds the sync adapter foundation, Google Drive provider, OAuth setup, reconnect UI, and sync diagnostics behind feature-gated entry points.

If schedule pressure appears, Phase A SHALL remain independently releasable and Phase B SHALL be deferred rather than blocking local durable storage.

## Impact
- Affected specs: `collection-filesystem-storage`, `collection-sync`, `note-library-shell`, `library-recovery-and-preferences`, `application-bloc-orchestration`, `library-discovery-surfaces`, `library-note-creation-options`
- Affected code: `lib/app`, `lib/workbench/library`, future `lib/workbench/collection` or equivalent storage/sync modules, tests under `test/workbench/library` and storage-focused unit tests
- Data model impact: introduces durable Collection manifests, versioned `.mnote` files, local rebuildable index/cache files, tombstones, diagnostics, and provider-scoped sync state
- Platform impact: desktop folder selection, Android app storage and Storage Access Framework-backed shared storage, iOS/iPadOS app-managed Collection locations with Google Drive API sync rather than arbitrary folder access
- Dependency impact: likely adds file-picker/path-provider style location packages, secure credential storage, mobile Google Sign-In support, desktop browser-based OAuth support, and `googleapis`; exact package additions happen only during the apply stage
