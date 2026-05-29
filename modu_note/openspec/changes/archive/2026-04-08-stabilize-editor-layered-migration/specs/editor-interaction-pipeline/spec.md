## ADDED Requirements

### Requirement: Interaction-scoped input routing
The system SHALL route follow-up pointer events according to the interaction
session established at pointer-down time rather than the live toolbar state so
the active interaction can complete or cancel deterministically.

#### Scenario: Change tools during an active stroke
- **WHEN** a pointer sequence begins as a stroke-capable interaction and the
  user changes tools before the matching `up` or `cancel`
- **THEN** the editor SHALL apply one explicit policy for that active
  interaction, either canceling it immediately or preserving the original
  interaction mode until completion
- **AND** the editor SHALL NOT silently drop the matching follow-up events only
  because the toolbar selection changed

#### Scenario: Cancel an extracted pointer interaction
- **WHEN** the presentation layer forwards a `PointerCancelEvent` through the
  extracted input seam
- **THEN** the active interaction SHALL be cleaned up through the same
  interaction-scoped routing contract
- **AND** the editor SHALL NOT leave an orphaned active stroke or partial
  preview buffer behind

### Requirement: Policy-gated destructive and selection input
The system SHALL enforce explicit input policy checks for destructive and
selection interactions as well as for stroke creation so unsupported device
kinds cannot mutate the document through special-case adapter paths.

#### Scenario: Receive touch input while eraser or selection is active
- **WHEN** the current input policy classifies `touch` or `unknown` input as
  unsupported for the current MVP editor surface
- **AND** the active tool is `eraser` or `selection`
- **THEN** the input seam SHALL reject that interaction before it calls
  destructive or selection mutations
- **AND** the default public event channel SHALL NOT emit a committed mutation
  event for that rejected interaction

#### Scenario: Keep desktop and stylus inputs allowed where the policy permits
- **WHEN** the input policy allows a stylus, mouse, or trackpad interaction for
  the active editor tool
- **THEN** the input seam SHALL continue routing that interaction through the
  normal editor command or mutation path
- **AND** adding per-tool device gating SHALL NOT silently narrow allowed input
  kinds beyond the declared policy

### Requirement: Explicit staged canvas input scope
The system SHALL record the current non-pointer interaction scope explicitly
while the canvas remains in a staged migration state so known accessibility and
desktop-input gaps do not remain unowned.

#### Scenario: Keep the MVP canvas pointer or stylus only
- **WHEN** the current hardening pass does not make the canvas keyboard
  operable
- **THEN** the project docs and change tasks SHALL explicitly record that the
  canvas remains a pointer or stylus-first MVP surface for this stage
- **AND** the change SHALL NOT imply that keyboard or semantic canvas operation
  is already supported

#### Scenario: Defer desktop trackpad pan and zoom safely
- **WHEN** the current hardening pass keeps the extracted input seam limited to
  pointer-sample callbacks
- **THEN** the project docs and change tasks SHALL explicitly record whether
  desktop trackpad pan and zoom are deferred to a later gesture-pipeline change
- **AND** the current change SHALL NOT claim that the input seam is already the
  final contract for near-term viewport interactions
