## ADDED Requirements

### Requirement: Typed widget-owned command invocation API
The system SHALL expose widget-owned extension command invocations to
TypeScript HTML widgets through a typed ModuNote API instead of requiring
widgets to listen to raw DOM host-message events.

#### Scenario: Receive a widget-owned command invocation
- **WHEN** an active extension widget registers a command invocation handler
  through the ModuNote TypeScript API
- **AND** the workbench invokes a command declared by that extension with
  `handler: "widget"`
- **THEN** the host SHALL deliver the invocation to the owning active widget
  session
- **AND** the widget API SHALL call the registered handler with the command id
  and structured arguments
- **AND** the handler registration SHALL be disposable without affecting other
  bridge subscriptions

#### Scenario: Ignore unrelated host messages
- **WHEN** a widget receives a host message that is not a widget-owned command
  invocation
- **THEN** the typed command invocation API SHALL ignore that message
- **AND** existing public event delivery and bridge request correlation SHALL
  continue to work

#### Scenario: Surface widget command handler failures
- **WHEN** a widget-owned command invocation is delivered to an active widget
  session
- **AND** no widget command handler is registered, or the registered handler
  throws or rejects
- **THEN** the widget API SHALL record a redacted diagnostic through the
  supported diagnostic bridge
- **AND** the failure SHALL NOT crash the widget bridge or break future command
  invocations
- **AND** the original host invocation MAY remain a delivery-level accepted
  result because the first-stage protocol does not require widget command
  acknowledgements

### Requirement: Handler-aware extension command invocation
The system SHALL route extension-contributed commands according to their
declared execution owner before any editor or widget side effect occurs.

#### Scenario: Invoke a widget-owned command with an active session
- **WHEN** the user invokes a workbench command contribution whose manifest
  command declares `handler: "widget"`
- **AND** the owning extension is enabled and has an active widget session
- **THEN** the host SHALL deliver a `command.invoke` message to that session
- **AND** it SHALL return a structured accepted result to the command invoker
- **AND** it SHALL NOT route the command directly to the editor controller or
  workspace bloc

#### Scenario: Reject a widget-owned command without an active session
- **WHEN** the user invokes a widget-owned extension command while no owning
  widget session is active
- **THEN** the host SHALL reject the invocation with a stable
  `extension-widget-session-unavailable` reason
- **AND** it SHALL record a redacted extension diagnostic
- **AND** the editor and shell state SHALL remain unchanged

#### Scenario: Reject a disabled extension command
- **WHEN** an extension command contribution is invoked after the owning
  extension has been disabled
- **THEN** the host SHALL reject the invocation with a stable
  `extension-disabled` reason
- **AND** it SHALL NOT deliver a widget message or execute a host command

#### Scenario: Reject unsupported background command handlers
- **WHEN** an extension command declares `handler: "background"`
- **THEN** the host SHALL reject the contribution or invocation as
  `unsupported-command-handler`
- **AND** it SHALL NOT expose the command as executable in the first-stage host

## MODIFIED Requirements

### Requirement: TypeScript widget authoring API
The system SHALL provide a TypeScript authoring surface for extension widgets
so extension authors can compile npm packages against a stable ModuNote bridge
contract.

#### Scenario: Compile a widget against the ModuNote API
- **WHEN** an extension author writes TypeScript widget code that imports or
  references the ModuNote extension API declarations
- **THEN** the code SHALL type-check calls for command execution, widget-owned
  command invocation handling, public event subscription, state reads, region
  capture, image handoff, approved external opening, and diagnostics
- **AND** unsupported bridge methods SHALL fail at TypeScript authoring time
  when the declarations are used
- **AND** the compiled JavaScript SHALL still be validated by the Flutter host
  at runtime before any command, event, state, capture, handoff, or external
  open access is granted
