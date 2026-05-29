## Context
`add-library-first-note-shell` deliberately shipped a narrow Phase 1 scope:
library-first entry, folder-centric browsing, quick note creation, and safe
editor handoff. That change deferred several secondary surfaces to protect the
core milestone.

Those deferred surfaces are now the subject of this proposal. They share a
common theme: they all enrich the library shell rather than changing the ink
engine. Some are discovery-oriented, such as a Quick Access carousel or search
results. Others are preference and safety surfaces, such as Settings and
Trash. Note creation options sit between the two because they shape entry into
the editor without changing editor-core architecture.

## Goals
- Extend the library shell with dedicated Phase 2 surfaces after the core
  library flow is stable.
- Keep new state and UI concerns in `workbench/library/` and the app shell.
- Reuse Phase 1 runtime note identity and restore flows.
- Keep the implementation sequence flexible so lower-risk discovery surfaces can
  land before heavier recovery semantics if schedule pressure remains high.

## Non-Goals
- Replacing `WorkspaceBloc` or moving settings, trash, or search state into
  `editor_core/`.
- Introducing durable persistence, cloud sync, or OCR as part of this change.
- Reopening the Phase 1 question of whether the app should boot into the
  library shell.
- Requiring all Phase 2 surfaces to ship simultaneously if schedule pressure
  forces narrower delivery.

## Decisions

### Decision: Split Phase 2 by capability, not by one giant library delta
The deferred items do not all change the system in the same way:
- discovery surfaces affect how users find and reopen content
- recovery and preferences affect safety and personalization
- note creation options affect the path into the editor

This proposal therefore defines three focused capabilities:
- `library-discovery-surfaces`
- `library-recovery-and-preferences`
- `library-note-creation-options`

That keeps later implementation and archive steps clearer than one oversized
capability with unrelated requirements.

### Decision: Keep Phase 2 surfaces library-scoped
All proposed surfaces should remain in `workbench/library/` or closely related
app-shell presentation code. They may navigate into the editor, but they should
not move their state into `editor_core/`.

This preserves the existing boundary:
- library browsing, search, favorites, and recovery are shell concerns
- note document content and drawing remain editor concerns

### Decision: Make the Phase 2 UI model concrete and minimal
The Phase 2 surfaces should map to specific UI patterns instead of vague
"future polish" buckets.

Recommended first implementations:
- Quick Access:
  - horizontal carousel at the top of the main library pane
  - cards sourced from recents and pinned items only
  - max visible set capped at 8 cards for scanability, with overflow handled
    by the dedicated Favorites surface instead of an unbounded carousel
- Favorites:
  - one dedicated library route or pane showing starred notes and folders
  - grouped into folder items and note items when both are supported
- Search results:
  - one dedicated results page or overlay entered from the Phase 1 omnibox
  - grouped by result type such as notes and folders
  - basic sort or filter controls limited to metadata already available in the
    runtime library state
- Trash:
  - one dedicated library route or pane using the same general list or grid
    primitives as the main library shell
  - restore and permanent delete actions surfaced clearly and separately
  - clear disclosure that runtime-local recovery ends when the current app run
    ends
- Settings:
  - one focused modal or page for theme, stylus preferences, and library-level
    defaults only
- Creation options:
  - one creation sheet or modal branching into template choice and optional
    cover selection
  - quick blank-note action remains outside that richer flow

### Decision: Treat Trash as runtime-local until persistence exists
Without durable persistence, Trash cannot promise true long-lived recovery.
The first version of Trash in this proposal should therefore be defined as
runtime-local recovery:
- deleted items move out of normal library views
- users can restore them during the current app run
- permanent delete can remove them from runtime-local state

If later persistence work adds durable retention windows, that should extend
this behavior rather than forcing Phase 2 to pretend persistence already exists.

The Trash model should therefore be explicit:
- normal delete moves an item into runtime-local trash state
- restore returns it to ordinary library visibility under the same identity
- permanent delete removes it from runtime-local state entirely
- day-count retention labels and promises about recovery after app restart are
  out of scope until persistence exists
- delete and trash surfaces should clearly warn that app exit ends recovery for
  runtime-local trash items so the first version does not over-promise safety

### Decision: Keep creation customization optional around quick note flow
The Phase 1 blank-note flow should remain the fastest path into the editor.
Template choice and cover choice should therefore enrich creation, not block
it. The user should still be able to create a plain note quickly, while richer
creation options remain available when explicitly chosen.

The initial template set should stay small and built-in, for example:
- blank
- ruled
- grid
- dotted

Cover choice should remain metadata-only in this phase. It changes how the
note appears in the library shell, but it does not need to alter editor-core
document behavior beyond the selected template.

### Decision: Reuse runtime note identity and restore payloads
Phase 2 surfaces should reuse the runtime note identity and restore model from
the library-first shell:
- search results should open the same note identity as the main grid
- favorites should point at the same note identity as recents
- quick-access cards should reopen the same note snapshot
- template and cover choices should attach to the same note metadata boundary
- if a library-opened note route fails during workspace startup, retry should
  preserve that same restore payload instead of degrading into a blank editor

This prevents duplicate note-tracking logic across the library shell.

### Decision: Keep the library data model repository-friendly
Phase 2 should keep runtime-local storage details behind library-layer state
and projection seams so later persistence work can replace the backing store
without rewriting presentation contracts.

That means:
- discovery, trash, and favorites surfaces should consume typed library-layer
  projections instead of reading ad hoc widget-owned maps
- search, favorites, and trash lookup logic should stay separable from the
  concrete runtime-local source of truth
- future SQLite, Hive, or OCR-backed implementations should be able to replace
  the current runtime-local source behind the same shell-facing contracts

### Decision: Prefer shared library item and empty-state presentation seams
Favorites, search results, and trash can all render mixed collections or empty
states. Phase 2 should therefore reuse shared presentation seams where that
reduces duplicate rendering code.

Recommended first approach:
- define one shared library-item presentation model or interface for mixed
  note-folder collections rendered by Favorites or Search
- keep note-only and folder-only specialized cards available where they improve
  clarity, but avoid duplicating grouping and list-grid plumbing across
  multiple surfaces
- implement one reusable library empty-state widget that accepts surface-
  specific copy and actions for Search, Favorites, and Trash

### Decision: Keep ephemeral Phase 2 UI state local to widgets
Not every Phase 2 interaction belongs in `LibraryBloc`.

`LibraryBloc` should own durable or shareable Phase 2 shell state such as:
- favorites membership
- runtime trash membership
- search results datasets once a query resolves
- library defaults that materially affect multiple surfaces

Widget-local state should continue to own ephemeral interactions such as:
- active search field focus and transient query draft before submission
- carousel page position
- settings modal visibility
- template sheet expansion and cover-picker visibility

This keeps rebuild scope smaller and avoids turning presentation micro-state
into application-wide bloc data.

## Concrete Surface Notes

### Quick Access
- Source priority should be:
  - pinned notes first
  - then most recently edited notes not already pinned
- Limit:
  - show at most 8 cards in the first release
  - overflow should move to Favorites or deeper navigation rather than
    extending the carousel indefinitely
- Each card should show:
  - note title
  - cover or preview surface
  - last edited time
  - pinned marker when relevant
- Empty state:
  - hide the carousel entirely or replace it with a lightweight prompt instead
    of rendering an empty horizontal scroller

### Favorites
- Favorites should support notes and folders in the same Phase 2 proposal, but
  the first implementation may group them visually by type to avoid mixed-card
  ambiguity.
- Unfavorite should immediately remove the item from the Favorites surface
  while preserving the underlying note or folder elsewhere in the library.
- Mixed note-folder favorites should share one presentation seam for grouping,
  list-grid switching, and empty-state handling even if their cards differ.

### Search Results
- Phase 2 search should remain metadata-driven:
  - title
  - folder name
  - lightweight text metadata already available in runtime state
- Result presentation should be grouped or filterable by type:
  - notes
  - folders
- Empty state:
  - show a clear "no results" surface with a reset path back to the library
- Search result sections that mix folders and notes should reuse the same
  shared grouping model as Favorites where practical.

### Settings
- Keep the first settings surface limited to:
  - theme mode
  - stylus-adjacent preferences already meaningful to the client
  - default note template
- Avoid expanding this surface into account, sync, or platform integration
  concerns during the same change.

### Template and Cover Creation
- Creation flow should offer:
  - quick blank note
  - create note with template
  - optional cover assignment before entry
- If the user skips cover selection, the note should receive a deterministic
  default cover treatment rather than a partially configured state

## Risks / Trade-offs
- Phase 2 can easily become another oversized bucket.
  Mitigation: capability split plus explicit sequencing in tasks.
- Trash semantics may feel incomplete without durable persistence.
  Mitigation: define Trash honestly as runtime-local recovery for now.
- Shared presentation seams can feel like premature abstraction if created too
  early.
  Mitigation: keep the first shared models narrow and specific to mixed-item
  discovery surfaces plus empty-state rendering.
- Settings can sprawl into unrelated app concerns.
  Mitigation: keep the first scope limited to theme, stylus preferences, and
  library-level defaults that materially affect the library shell or note entry.
- Search results can drift toward OCR or full indexing expectations.
  Mitigation: keep OCR and persistence-backed indexing out of scope here.

## Sequencing
1. Land `library-discovery-surfaces` first if the goal is visible UX polish.
2. Land `library-note-creation-options` next if note-entry customization is a
   higher priority than recovery.
3. Land `library-recovery-and-preferences` once delete semantics and settings
   ownership are ready to be implemented cleanly.

## Open Questions
- Whether Quick Access should prioritize recents, pinned notes, or a mixed
  ranking model in its first release.
- Whether favorites should allow folders only, notes only, or both.
- Whether template choice should be presented as a modal step or a lighter
  bottom sheet attached to the create flow.
- Whether the search results surface should default to an overlay or a full
  routed page in the first implementation.
