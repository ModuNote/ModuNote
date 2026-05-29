## 1. Specification And Architecture
- [x] 1.1 Confirm the editor interaction taxonomy for raw traces, internal
      signals, and public domain events against the existing `ink-core`
      boundaries
- [x] 1.2 Define the public event envelope additions needed for `eventId`,
      `eventScope`, `documentRevision`, intra-mutation ordering, and
      actor/session metadata without breaking current MVP consumers
- [x] 1.3 Define the command or mutation result shape that editor features
      will use to emit state changes, internal signals, public events, and
      typed rejection outcomes
- [x] 1.4 Define duplicate replay detection and causation metadata rules for
      authoritative imported events before introducing sync-driven mutation
      paths

## 2. Stroke And Tool Interaction Pipeline
- [x] 2.1 Add stroke lifecycle boundaries for started, committed, and cancelled
      interactions while keeping sample-level traces off the default public
      channel unless an opt-in session observer is enabled
- [x] 2.2 Add shared public events for tool changes, brush changes, and preset
      application using tool-discriminating payloads and explicit
      `session`-scoped semantics instead of per-tool event namespaces
- [x] 2.3 Add eraser and selection interaction plans so destructive or
      transform operations emit document mutation events rather than only UI
      gestures
- [x] 2.4 Define rejection behavior for invalid tool, preset, or selection
      targets so failed requests do not emit committed mutation events

## 3. Document, Page, And PDF Lifecycle
- [x] 3.1 Define page lifecycle events for create, delete, select, reorder, and
      coarse-grained page mutation reporting, including the distinction between
      durable page structure mutations and session-scoped page focus changes
- [x] 3.2 Define document lifecycle events for create, load, save, close, and
      metadata changes
- [x] 3.3 Define PDF attachment and export lifecycle events that align with the
      future PDF overlay workflow without forcing viewer-internal viewport
      updates onto the public event channel

## 4. Integration Boundaries
- [x] 4.1 Reserve and document separate namespaces for core editor events
      versus `sync.*` and `extension.*` integration events
- [x] 4.2 Define how future extension and sync adapters consume core public
      events and emit their own integration events without mutating editor state
      directly
- [x] 4.3 Define replay-safe import behavior so duplicate remote event delivery
      becomes an idempotent no-op instead of a second document mutation
- [x] 4.4 Close authoritative replay gaps for locally emitted durable core
      mutations such as erase and selection transform events
- [x] 4.5 Reject malformed authoritative structural payloads such as duplicate
      page orders or missing undo targets before any durable mutation commits

## 5. Validation
- [x] 5.1 Add or update unit tests for envelope serialization, `eventScope`,
      revision ordering, and separation between internal and public channels
- [x] 5.2 Add controller-level tests that verify stroke lifecycle, history,
      tool, and future page/document events are emitted only after state
      mutation commits and that rejected commands emit no committed mutation
      events
- [x] 5.3 Add replay-focused tests that verify duplicate authoritative events
      are rejected or ignored without reapplying document mutations
- [x] 5.4 Perform manual validation that the drawing path still avoids public
      per-sample event churn after the pipeline expansion, including when raw
      trace capture is disabled by default
- [x] 5.5 Add regression tests for explicit `selectionContext` payloads and
      malformed authoritative replay inputs
