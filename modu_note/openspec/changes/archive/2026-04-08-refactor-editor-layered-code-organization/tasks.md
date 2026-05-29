## 1. Specification
- [x] 1.1 Add the `editor-code-organization` capability describing the required layered source boundaries and dependency direction.
- [x] 1.2 Update `editor-state-architecture` to move from controller-exclusive ownership wording to session-host or facade ownership wording while preserving one authoritative editor state owner.
- [x] 1.3 Update `editor-interaction-pipeline` to formalize the separation between presentation input entrypoints, the input pipeline, the editor core, and app/application orchestration.
- [x] 1.4 Update `editor-event-runtime` to preserve session-owned runtime semantics while allowing an editor-core or application bridge instead of direct controller exclusivity.

## 2. First-stage implementation
- [x] 2.1 Introduce the new layered source directories for `app/presentation`, `features/editor/presentation`, `features/editor/application`, `features/editor/domain`, `features/editor/infrastructure`, and `features/editor/input`.
- [x] 2.2 Move the existing ink editor files into the new layered directories without changing the user-visible drawing workflow.
- [x] 2.3 Keep the current `InkEditorController` as the session-owned host facade during the first migration stage.
- [x] 2.4 Extract a minimal canvas input adapter so presentation no longer performs direct tool-branching logic inline.
- [x] 2.5 Update imports and app entrypoints to compile against the new layered structure.

## 3. Validation
- [x] 3.1 Confirm the proposal stays aligned with `architecture.md` and `lib strucutre.md` for the first-stage migration layout.
- [x] 3.2 Validate the OpenSpec change with `openspec validate refactor-editor-layered-code-organization --strict`.
- [x] 3.3 Validate the migrated code with static analysis and Flutter tests.

## Follow-up Note
- This archived change completed the folder migration and compatibility shims.
- It did not complete the final input, runtime, session-host, codec, or paint-path extraction work.
- Those hardening and follow-up boundary tasks are tracked by later changes such as `stabilize-editor-layered-migration`.
