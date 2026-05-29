## Context

The current editor implementation already distinguishes durable state,
transient interaction state, event runtime delivery, and presentation widgets
at the behavior level. However, the code layout still concentrates most of the
editor logic under `features/ink/core` and `InkEditorController`.

The new architecture documents introduce five practical boundaries:

- Presentation / Rendering
- Input Pipeline
- Editor Core
- App / Application
- Data / Infrastructure

This change aligns the specification with that intended structure so future
work such as gesture support, viewport interactions, save orchestration, and
collaboration adapters can land without rebuilding the architecture again. It
establishes the first-stage folder layout and compatibility seams, not the
final extracted boundary set.

## Goals / Non-Goals

- Goals:
  - Define a layered source layout that matches the documented architecture.
  - Preserve the current command-centered mutation model.
  - Preserve the existing event runtime semantics.
  - Allow a migration path away from a controller-heavy implementation without
    breaking current shell behavior.
  - Keep room for `Bloc/Cubit`, `Riverpod`, or `Provider` in app/application
    orchestration without forcing those libraries into the drawing hot path.
- Non-Goals:
  - Replacing the current editor behavior with new user-facing functionality.
  - Locking the project to one specific app-state management library.
  - Introducing remote sync or persistence behavior that is not already planned.

## Decisions

- Decision: Introduce an explicit code-organization capability.
  - Rationale: Existing specs describe behavior and state semantics but do not
    state where input, core, and app orchestration code must live.

- Decision: Generalize controller-owned responsibilities into session-host or
  facade-owned responsibilities.
  - Rationale: The authoritative state still needs one owner per editor
    session, but that owner should not be forced to remain a monolithic
    controller class as the architecture evolves.

- Decision: Keep input processing outside app-state management layers.
  - Rationale: Raw stylus, finger, and gesture handling are high-frequency and
    should not be modeled as ordinary app-state events.

- Decision: Keep event runtime delivery session-owned and post-commit.
  - Rationale: Runtime semantics already align well with the intended
    architecture and should be preserved while the internal module boundaries
    shift.

- Decision: Migrate incrementally with compatibility adapters.
  - Rationale: Current tests and shell surfaces depend on controller methods
    and listenables. A compatibility window lowers risk while code is
    extracted.

## Proposed Layering

### Presentation / Rendering

Responsibilities:

- Widgets, screens, painters, overlays
- Shell rendering and UI composition
- Input entrypoints only

### Input Pipeline

Responsibilities:

- Pointer tracking
- Gesture disambiguation
- Preview buffers
- Semantic intent generation

### Editor Core

Responsibilities:

- Immutable commands
- Authoritative document/session/history state
- Transaction application
- Runtime frame production

### App / Application

Responsibilities:

- Session selection
- Save/load orchestration
- Collaboration and shell state
- App-state library integration

### Data / Infrastructure

Responsibilities:

- Local persistence
- Remote sync adapters
- Settings storage
- External IO

## Alternatives Considered

- Keep `InkEditorController` as the long-term architecture center.
  - Rejected because it keeps input, state, runtime, and shell coordination too
    tightly coupled for upcoming gesture and app-state work.

- Move all editor state into `Bloc/Cubit`.
  - Rejected because the drawing hot path and raw input cadence do not fit
    coarse-grained app-state patterns.

- Flatten everything into `ui/domain/data`.
  - Rejected because it leaves no explicit home for high-frequency input
    processing or app/application orchestration.

## Risks / Trade-offs

- Risk: The proposal broadens architecture terminology while current code still
  uses a controller-centric API.
  - Mitigation: Preserve compatibility adapters during migration and make the
    spec explicit about the migration window.

- Risk: Over-specifying folder names can create unnecessary rigidity.
  - Mitigation: Specify mandatory layer boundaries and dependency direction,
    while allowing file-level naming flexibility within those layers.

- Risk: Splitting responsibilities can create indirection too early.
  - Mitigation: The proposal requires incremental extraction and preserving
    existing behavior rather than rewriting the editor in one step.

## Migration Plan

1. Introduce new feature-layer directories and keep the current controller as a
   facade.
2. Extract input-specific responsibilities into an input pipeline boundary.
3. Extract authoritative mutation and history logic into editor-core services.
4. Move runtime and serialization helpers into editor-core infrastructure.
5. Introduce app/application orchestration for session, save, and shell state.
6. Remove compatibility adapters only after tests and call sites migrate.

## Follow-up Note

This completed change established the directory layout and first-stage
compatibility seams only. Input-session hardening, transactional runtime
registration, explicit canvas scope decisions, codec extraction, session-host
extraction, and hot-path tuning are handled by later changes such as
`stabilize-editor-layered-migration`.

## Open Questions

- Whether the first migration step should keep the feature named `ink` or
  rename it to `editor` immediately.
- Whether the project will prefer `Cubit`, `Riverpod`, or another library for
  app/application state during the first orchestration extraction.
