# Change: Add library phase-two surfaces

## Why
The `add-library-first-note-shell` change intentionally narrowed Phase 1 to the
core library flow: browse folders, create a blank note, open the editor, and
return safely. That was the right scope for the semester constraint, but it
left several user-facing surfaces explicitly deferred:

- Quick Access carousel and recent interactions
- Template or cover chooser for structured note creation
- Favorites or Starred view
- Trash or Recently Deleted view
- Global search results layout
- Settings page or modal
- Advanced library layouts (Grid vs. List) and sorting functionalities

These surfaces still matter to the product shape. Modern premium note apps 
(like Goodnotes, Notability, and Apple Notes) do not stop at a bare library grid; 
they also provide deep discovery shortcuts, safer recovery semantics, lightweight 
personalization, and robust entry points for note creation.

This follow-up proposal treats those deferred surfaces as a Phase 2 expansion
that should happen only after the core library-first shell is approved and
stable. The goal is to extend the library shell without reopening Phase 1
architecture questions or pushing new state into `editor_core/`.

## What Changes
- Add a `library-discovery-surfaces` capability for:
  - **Quick Access carousel**: A horizontally scrollable "Recents" section showing large thumbnail previews and last-edited metadata, capped to a small deterministic first-release limit for scanability.
  - **Favorites or Starred view**: A dedicated sidebar tab or pinned top-section for starred items, with prominent un-star toggles.
  - **Dedicated global search results layout**: An immersive search experience with recent search history, empty states, and visual highlighting of matched titles.
  - **Advanced Layout & Sorting**: Toggle between Grid (visual thumbnail focus) and List (metadata focus, tags) views. Add sorting options (Date Modified, Date Created, Name).
- Add a `library-recovery-and-preferences` capability for:
  - **Trash or Recently Deleted view**: A dedicated recovery area supporting "Restore", "Delete Permanently", and bulk "Empty Trash" actions.
  - **Settings page or modal**: Manage global visual theme (System/Dark/Light), default stylus configurations (color, thickness constraints), and default library sorting.
  - runtime-local restore and delete semantics that remain honest without
    durable persistence, effectively simulating a recycle bin lifecycle with
    explicit user-facing disclosure that recovery ends when the app run ends.
- Add a `library-note-creation-options` capability for:
  - **Template chooser**: A categorized selection modal (e.g., Blank, Ruled, Dotted, Cornell, Graph) during note creation to bootstrap different document structures.
  - **Optional cover choice**: Predefined covers (solid colors, minimalist patterns) to differentiate notebooks visually.
  - **Default-creation fallback**: A direct "Quick Note" shortcut that bypasses the chooser and creates a note instantly with default settings, preserving the fast Phase 1 path.
- Tighten `application-bloc-orchestration` so a failed note reopen can retry
  with the same runtime restore payload instead of dropping back to a blank
  workspace.
- Keep these surfaces scoped to `workbench/library/` and related app-shell
  routing rather than moving any of their state into `editor_core/`.
- Reuse the runtime note identity and restore model introduced by
  `add-library-first-note-shell` instead of inventing separate note-tracking
  paths.
- Add shared library presentation primitives for mixed note-folder discovery
  surfaces and empty states so Favorites, Search, and Trash do not each invent
  a separate rendering contract.
- Sequence implementation so discovery and creation polish can land before
  heavier recovery semantics if schedule pressure remains high.
- Concretely prioritize the follow-up work in this order:
  - **Discovery and Layout first**, because search, grid/list toggles, and Recents improve daily library navigation without changing delete semantics.
  - **Note creation options second**, because they enrich the entry flow into the editor while preserving the Phase 1 quick note path and visually uplifting the app experience.
  - **Recovery and preferences third**, because Trash semantics and persistent app defaults require tighter behavior definitions even in runtime-local form.

## Impact
- Affected specs:
  - `library-discovery-surfaces` (new)
  - `library-recovery-and-preferences` (new)
  - `library-note-creation-options` (new)
  - `application-bloc-orchestration` (modified)
- Affected code:
  - `lib/workbench/library/` state and widgets
  - app-shell navigation and overlays related to library secondary surfaces
  - shared presentation models or widgets for mixed library items and empty
    states
  - workspace retry and restore-request orchestration for library-opened notes
  - tests for library browsing, search, view modes, recovery, and settings behavior
- Dependencies:
  - this change assumes the core library shell from
    `add-library-first-note-shell` is approved first
- Assumptions:
  - Phase 2 remains library-shell centric and does not introduce durable disk
    persistence or sync on its own
  - the Trash view may begin as runtime-local recovery semantics, with durable
    retention rules deferred until persistence work exists
  - search results remain metadata-driven in this phase and do not require OCR
    or persistence-backed indexing
  - template choice begins with a small curated set of built-in note surfaces
    (e.g., standard grids and ruled lines) rather than a full marketplace or external template system
