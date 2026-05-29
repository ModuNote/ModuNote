## 1. Specification and Documentation
- [x] 1.1 Add the missing `editor-code-organization` capability to the active
      spec set.
- [x] 1.2 Update the relevant specs so first-stage migration shims, remaining
      hardening scope, and library-neutral app/application planning are
      described accurately.
- [x] 1.3 Record the current canvas accessibility scope explicitly by choosing
      one documented outcome:
      pointer/stylus-only MVP constraint or a separate follow-up change for
      keyboard/semantics support.
- [x] 1.4 Record the near-term desktop trackpad pan/zoom scope explicitly by
      choosing one documented outcome:
      deferred to a later gesture change or in-scope for the next input-boundary
      change.
- [x] 1.5 Update `architecture.md`, `lib strucutre.md`, and the previous
      change notes so they clearly distinguish first-stage compatibility work
      from later boundary extraction and performance tuning.

## 2. Immediate Correctness Hardening
- [x] 2.1 Rework the canvas input seam so follow-up events are routed by an
      interaction session keyed from pointer-down rather than by the live
      toolbar selection.
- [x] 2.2 Define and implement the active-interaction tool-switch policy
      consistently across `selectTool`, pointer routing, and cancellation.
- [x] 2.3 Apply explicit per-tool device-kind gating so unsupported touch or
      unknown input cannot erase or select content during the MVP stage.
- [x] 2.4 Add regression tests for pointer cancel, tool switching during an
      active stroke, and touch rejection on destructive/select paths.

## 3. Runtime and Diagnostic Hardening
- [x] 3.1 Make managed component registration transactional so post-dispose
      registration and failed `attach` or `activate` callbacks cannot leave
      stale registrations behind.
- [x] 3.2 Preserve actionable runtime failure diagnostics while redacting
      stable event identifiers and payload-shape hints from default logs.
- [x] 3.3 Decide whether controller rejection diagnostics remain local-only or
      flow to a longer-lived app or session diagnostic sink, then document that
      boundary.

## 4. Validation
- [x] 4.1 Validate the new OpenSpec change with
      `openspec validate stabilize-editor-layered-migration --strict`.
- [x] 4.2 Run static analysis after the implementation phase.
- [x] 4.3 Run targeted Flutter tests for input seam, runtime, and workspace
      lifecycle behavior after each implementation phase.

## Deferred Follow-up After This Change
- Introduce a narrow editor-core-facing input port so the input seam no longer
  depends directly on `InkEditorController`.
- Move JSON parsing, schema migration, and wire-format helpers behind codecs or
  mappers that depend on domain types instead of the reverse.
- Move default workspace session creation into an application host so the
  widget-owned shell no longer acts as the composition root.
- Split repaint invalidation so committed content and transient preview do not
  share the same high-frequency canvas notifier.
- Cache ordered runtime registrations between registry mutations and
  re-evaluate repeated lookups on the paint path.
