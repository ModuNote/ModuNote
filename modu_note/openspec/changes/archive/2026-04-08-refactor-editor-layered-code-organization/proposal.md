# Change: Refactor editor code organization around layered input, core, and app boundaries

## Why
The current ink implementation is concentrated under `features/ink/core` and a
single controller surface. That layout was acceptable for the blank-note MVP,
but it no longer matches the architectural direction documented in
`architecture.md` and `lib strucutre.md`.

Upcoming work such as finger gestures, viewport manipulation, richer
application state, persistence, and collaboration adapters will be harder to
ship safely if raw input processing, authoritative editor state, runtime
delivery, and app orchestration continue to live behind one coarse-grained
module boundary.

## What Changes
- Add a new `editor-code-organization` capability describing the target layered
  source structure for presentation, input, editor core, app/application, and
  data/infrastructure concerns.
- Update `editor-state-architecture` so authoritative editor state is owned by
  a session host or facade boundary rather than requiring one monolithic
  controller implementation.
- Update `editor-interaction-pipeline` so realtime input, semantic intent
  resolution, command dispatch, and application orchestration can evolve as
  separate layers while preserving the existing command-centered mutation path.
- Update `editor-event-runtime` so the runtime remains session-owned but is
  integrated through a dedicated editor-core or application bridge rather than
  being controller-exclusive.
- Define an incremental first-stage migration plan that preserves current
  behavior and test coverage while reshaping the code layout.
- Keep controller-backed adapters and widget-owned session composition as
  temporary compatibility seams for the first migration stage rather than
  claiming final boundary extraction.

## Impact
- Affected specs:
  - `editor-code-organization`
  - `editor-state-architecture`
  - `editor-interaction-pipeline`
  - `editor-event-runtime`
- Affected code:
  - `lib/features/ink/core/**`
  - `lib/features/ink/presentation/**`
  - `lib/app/**`
  - future `lib/features/editor/**`, `lib/app/application/**`, and `lib/data/**`
- Non-goals:
  - changing the user-visible drawing workflow
  - introducing collaboration or persistence behavior beyond architecture
    boundaries
  - selecting one mandatory state-management library for all app surfaces
