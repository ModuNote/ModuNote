## 1. Specification
- [x] 1.1 Update `editor-state-architecture` to require a controller-owned
      serialized restore/import ingress that converts malformed nested restore
      decode failures into typed rejection outcomes before an adoptable
      document reaches the typed load path.
- [x] 1.2 Update `editor-interaction-pipeline` to require nested authoritative
      replay payload failures to be rejected before any session-scoped or
      durable mutation is committed, with stable rejection reasons and the
      existing structured-diagnostic contract.

## 2. Safe Decode Boundary
- [x] 2.1 Introduce non-throwing decode helpers or wrapper utilities for JSON
      primitives, nested maps/lists, and enum restoration used by restore and
      authoritative replay ingress paths.
- [x] 2.2 Route malformed nested replay payloads such as unknown tool names,
      invalid eraser modes, malformed brush snapshots, and wrong primitive
      field types to typed `InkEditorCommandResult.rejected` outcomes instead
      of allowing parser exceptions to escape, and preserve a stable rejection
      reason plus structured rejection diagnostics.
- [x] 2.3 Introduce or document a controller-owned raw restore/import ingress
      that decodes serialized payloads before the typed `loadDocument()`
      command path runs, without removing the existing typed API for
      already-validated in-memory documents.

## 3. Validation
- [x] 3.1 Add regression tests for malformed authoritative replay payloads,
      including unknown enum values, malformed nested maps, and wrong primitive
      field types.
- [x] 3.2 Add regression tests for malformed restore decoding through the
      serialized restore/import ingress so bad nested document fields fail with
      typed outcomes rather than uncaught exceptions.
- [x] 3.3 Add regression coverage that malformed nested replay/restore
      rejections emit the expected stable rejection reason and structured
      diagnostic metadata.
- [x] 3.4 Run `flutter analyze` and targeted `flutter test` coverage for
      controller replay, restore validation, diagnostics, and model decoding
      behavior.
