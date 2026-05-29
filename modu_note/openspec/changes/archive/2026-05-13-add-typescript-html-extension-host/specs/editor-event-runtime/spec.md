## ADDED Requirements

### Requirement: Extension event bridge consumes public runtime events only
The system SHALL connect extension widget event subscriptions to the editor
event runtime public channel and SHALL keep raw trace and internal signal
channels unavailable to extension widgets by default.

#### Scenario: Deliver a public event to an authorized extension widget
- **WHEN** an active extension widget subscribes to a public event allowed by
  its manifest capabilities
- **THEN** the extension bridge SHALL subscribe through the editor event
  runtime public stream or managed public-only component path
- **AND** matching public events SHALL be serialized and forwarded to the
  widget after the editor mutation has already committed
- **AND** bridge delivery failures SHALL be recorded as extension diagnostics
  without failing the editor runtime dispatch frame

#### Scenario: Prevent extension access to non-public channels
- **WHEN** an extension widget requests raw traces, internal signals, or
  sample-level input events
- **THEN** the bridge SHALL reject the request before registering any runtime
  listener
- **AND** the runtime SHALL continue delivering those channels only to eligible
  first-party or explicitly approved diagnostic consumers
