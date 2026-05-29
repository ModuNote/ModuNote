## MODIFIED Requirements
### Requirement: Normalize authoritative and restore inputs before mutation
The system SHALL validate and normalize authoritative replay, restore, or future
sync inputs before they become `EditorCommand` mutations so malformed or
duplicate external payloads cannot partially mutate authoritative editor state.

#### Scenario: Accept a valid authoritative envelope
- **WHEN** an external replay or restore envelope passes validation
- **THEN** the controller SHALL normalize it into the same command-oriented
  mutation path used by local editor actions
- **AND** the resulting state transition SHALL preserve update provenance such
  as authoritative replay or restore tags

#### Scenario: Require provenance and target binding for authoritative envelopes
- **WHEN** an external authoritative envelope targets the editor session
- **THEN** validation SHALL confirm that the envelope is bound to the expected
  document or session identity before mutation begins
- **AND** envelopes with missing or mismatched provenance or target binding
  SHALL be rejected before they can mutate current state

#### Scenario: Validate and migrate versioned restore payloads
- **WHEN** a restore or import payload arrives from serialized storage
- **THEN** the payload SHALL carry a supported schema or format version
- **AND** the authoritative ingress SHALL either apply an explicit migration to
  the pending draft shape or reject the payload with a typed outcome
- **AND** unknown or unsupported versions SHALL NOT be adopted as current state

#### Scenario: Decode serialized restore payloads before the typed load path
- **WHEN** serialized restore or import data crosses into the editor from
  storage or import adapters
- **THEN** a controller-owned restore/import ingress SHALL decode and validate
  that raw payload before it produces an adoptable in-memory document for the
  typed load path
- **AND** callers that already provide a validated in-memory document MAY keep
  using the typed load path without re-decoding raw serialized payloads

#### Scenario: Reject malformed nested restore payload members
- **WHEN** the controller-owned serialized restore or import ingress receives a
  payload that passes top-level version checks but contains malformed nested
  members such as invalid enum values, malformed nested maps or lists, or wrong
  primitive field types
- **THEN** that ingress SHALL convert the decode failure into a typed rejection
  outcome before the controller adopts the restored state
- **AND** the rejection SHALL preserve a stable rejection reason consistent
  with rejected authoritative work
- **AND** the controller or runtime SHALL emit a structured rejection
  diagnostic consistent with existing rejected-envelope diagnostics
- **AND** the restore entry point SHALL NOT surface that malformed payload as
  an uncaught exception

#### Scenario: Apply bulk restore or replay without per-event projection churn
- **WHEN** a validated restore snapshot or replay batch contains many durable
  changes
- **THEN** the controller MAY ingest that batch through one authoritative
  transaction boundary with one projection flush and one post-commit delivery
  boundary
- **AND** the batch path SHALL preserve rejection, provenance, and ledger
  semantics equivalent to the single-command path

#### Scenario: Reject an invalid or duplicate authoritative envelope
- **WHEN** an external envelope is malformed, duplicate, stale, or unsupported
- **THEN** the controller SHALL reject it before opening or committing a durable
  state transition
- **AND** the caller SHALL receive a typed rejection outcome
- **AND** the default public event channel SHALL NOT emit a fake committed
  mutation for that rejected envelope
