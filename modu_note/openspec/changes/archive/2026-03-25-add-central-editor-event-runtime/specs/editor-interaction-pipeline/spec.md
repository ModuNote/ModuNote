## MODIFIED Requirements
### Requirement: Three-tier editor interaction channels
The system SHALL classify editor interaction outputs into raw input traces,
internal editor signals, and public domain events, and SHALL route those
outputs through a central editor event runtime so that high-frequency input
processing remains lightweight while downstream consumers can observe committed
editor mutations through a stable managed contract.

#### Scenario: Process a high-frequency stroke without default public sample churn
- **WHEN** the user draws a continuous stroke and raw pointer samples arrive at
  a high rate
- **THEN** the editor MAY record or expose those samples on a raw trace
  channel that is not the default public subscription surface
- **AND** the editor SHALL use internal signals for preview rendering and other
  hot-path coordination
- **AND** the default public event channel SHALL remain focused on committed
  domain mutations instead of per-sample updates

#### Scenario: Deliver channel output through the runtime
- **WHEN** a controller action produces raw traces, internal signals, or public
  events
- **THEN** the controller SHALL hand those outputs to the shared editor event
  runtime
- **AND** the runtime SHALL apply channel routing, logging policy, and
  subscriber filtering before delivery
- **AND** shells and future extensions SHALL observe those channels through the
  runtime rather than through widget-local broadcaster ownership

#### Scenario: Enable raw traces for diagnostics or replay
- **WHEN** a host enables raw trace capture for diagnostics, replay, or
  specialized sync analysis
- **THEN** the raw trace channel SHALL remain opt-in and bounded by documented
  retention or sampling limits
- **AND** enabling raw traces SHALL not require default public event listeners
  to consume sample-level traffic
- **AND** raw trace publication SHALL not block committed public mutation
  delivery

#### Scenario: Expose committed editor mutations to external consumers
- **WHEN** an editor action commits a user-visible state change
- **THEN** the editor SHALL emit a public domain event describing the committed
  mutation
- **AND** that event SHALL be serializable and safe for extension, persistence,
  and sync consumers to observe without access to framework-specific widget
  objects

### Requirement: Command-centered editor mutation pipeline
The system SHALL route editor state changes through core command or mutation
entry points and SHALL submit the resulting event outputs to the shared editor
event runtime rather than allowing widgets, extensions, or sync adapters to
mutate editor state and publish directly to listeners.

#### Scenario: Drive the same mutation from multiple shells
- **WHEN** a toolbar, command palette, or future extension host triggers the
  same editor action
- **THEN** each shell SHALL invoke the same core command or mutation entry
  point
- **AND** the resulting document state, internal signals, and public events
  SHALL be derived from the same core logic rather than separate shell-specific
  code paths

#### Scenario: Emit events only after a mutation commits
- **WHEN** an editor command changes the editor state
- **THEN** the editor SHALL commit the state mutation before submitting the
  corresponding event outputs to the runtime
- **AND** listeners SHALL observe the new state as the authoritative result of
  the event rather than an event that races ahead of state mutation

#### Scenario: Reject a stale or invalid mutation request
- **WHEN** a command references a missing page, unknown preset, stale revision,
  duplicate authoritative event, or other unsupported target
- **THEN** the editor SHALL reject the request before any durable state
  mutation is committed
- **AND** the mutation entry point SHALL surface a typed rejection outcome to
  the caller
- **AND** the default public domain event channel SHALL NOT emit a committed
  mutation event for the rejected request

#### Scenario: Prevent extensions from publishing fake committed mutations
- **WHEN** an extension, shell helper, or external adapter observes editor
  events through the runtime
- **THEN** that consumer SHALL remain an observer of the shared mutation
  pipeline rather than a side channel that publishes committed editor mutations
  independently
- **AND** any new durable editor mutation requested by that consumer SHALL
  still go back through a core command entry point
