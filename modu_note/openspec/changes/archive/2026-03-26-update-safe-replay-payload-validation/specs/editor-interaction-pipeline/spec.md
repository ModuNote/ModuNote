## MODIFIED Requirements
### Requirement: Replay-safe authoritative event import
The system SHALL allow integration adapters to replay authoritative core editor
events without double-applying durable mutations or minting conflicting core
event identities.

#### Scenario: Ignore a duplicate authoritative replay
- **WHEN** a sync or import adapter replays a core editor event whose `eventId`
  has already been applied to the relevant document
- **THEN** the editor SHALL reject or ignore the replay before any durable state
  mutation occurs
- **AND** the editor SHALL NOT emit a second committed core mutation event for
  that duplicate delivery

#### Scenario: Preserve authoritative metadata for a new replayed event
- **WHEN** a sync or import adapter applies a previously unseen authoritative
  core editor event from another actor or session
- **THEN** local consumers SHALL observe the original core `eventId`,
  actor/session metadata, and document revision for that mutation
- **AND** any local delivery bookkeeping, acknowledgement, or retry reporting
  SHALL remain in `sync.*` or other integration namespaces rather than a new
  core mutation family

#### Scenario: Replay locally emitted durable core mutations through the same contract
- **WHEN** a sync or import adapter replays a previously unseen authoritative
  `stroke.erased` or `selection.transformed` event
- **THEN** the editor SHALL apply that mutation through the shared core replay
  path rather than forcing the adapter to invent a different mutation contract
- **AND** local consumers SHALL observe the original core `eventId`,
  `documentRevision`, and actor or session metadata for the replayed mutation

#### Scenario: Reject malformed authoritative structural payloads
- **WHEN** a controller-owned authoritative replay ingress receives a replayed
  event that carries a non-permutation `pageOrder`, references a missing
  durable stroke target, contains invalid enum values, malformed nested maps or
  lists, or otherwise fails nested structural validation
- **THEN** the editor SHALL reject the replay before any durable or
  session-scoped mutation is committed
- **AND** the replay entry point SHALL surface a typed rejection outcome with a
  stable rejection reason to the caller
- **AND** the controller or runtime SHALL emit a structured rejection
  diagnostic consistent with existing rejected authoritative-envelope
  diagnostics
- **AND** malformed nested decode failures SHALL NOT escape as uncaught
  exceptions from the replay path
- **AND** the default public event channel SHALL NOT emit a committed core
  mutation event for that rejected replay
