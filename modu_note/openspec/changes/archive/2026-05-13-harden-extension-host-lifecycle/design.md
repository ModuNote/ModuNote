## Context
The current extension host supports project-local npm extension manifests,
HTML widget panels rendered through `webview_flutter`, a JavaScript bridge, and
an extension manager panel. The review found that these pieces are not yet
coordinated by a single host-owned state boundary. Discovery is injected as an
optional screen argument, enablement is local widget state, and bridge parsing
and WebView content policy are not hardened enough for side-loaded extensions.

## Goals
- Make extension host state authoritative for discovery, diagnostics,
  enablement, contribution eligibility, and widget session lifecycle.
- Keep ordinary workbench widgets unaware of WebView controllers and bridge
  internals.
- Preserve the first-stage project-local `extensions/` root restriction.
- Default extension WebView content to local package assets only.
- Convert malformed bridge traffic into structured errors and diagnostics.

## Non-Goals
- No marketplace, remote install, package download, or npm build execution in
  app startup.
- No background extension runtime.
- No global/user-data extension roots.
- No arbitrary remote-origin allowlist UI in this change.
- No broad settings backend. This change MAY add only a narrow extension
  enablement store needed to make enable/disable behavior durable and testable.

## Decisions

### Host controller owns extension state
Introduce an `ExtensionHostController` or equivalent bloc/service. It will own:
- project-local discovery result
- redacted diagnostics
- enabled extension ids
- contribution eligibility for active extensions
- active widget session disposal when an extension is disabled or the workbench
  scope is disposed

The controller should expose immutable state to the manager panel and
workbench integration points. UI widgets should issue actions such as
`setExtensionEnabled(extensionId, false)` instead of mutating local-only state.

Alternative considered: continue passing `ExtensionDiscoveryResult` into
`BlankNoteWorkspaceScreen`. This is too easy for real app paths to omit and
does not solve enablement/contribution/session consistency.

### Enablement gates contributions and runtime calls
Enabled extensions are eligible for contribution adaptation and widget session
creation. Disabled extensions are not. Disabling an active extension disposes
its widget sessions and rejects further bridge messages or command dispatch for
that extension.

Enablement SHALL be durable across host refresh and app restart for discovered
extension ids. The implementation should hide persistence behind an
`ExtensionEnablementStore` interface so the first storage location can be small
and local, then move into future Collection settings without changing manager
or contribution semantics.

Alternative considered: leave enablement as an inspector-only toggle. This is
misleading because visible UI state would not match actual extension behavior.

Alternative considered: keep enablement in memory only. This is simpler, but it
would make an installed-extension toggle reset during normal restart and would
not match user expectations for an authoritative enable/disable control.

### WebView defaults to local-only content
The HTML renderer should inject a default-deny policy that permits the
extension HTML and sibling package assets required for first-stage widgets but
blocks remote scripts, frames, network fetches, and unapproved navigation.
Remote origin permissions can be added later through explicit manifest fields
and review.

The first-stage default policy should be reviewable and concrete:
`default-src 'none'; script-src 'self' 'unsafe-inline'; style-src 'self'
'unsafe-inline'; img-src 'self' data:; connect-src 'none'; frame-src 'none';
object-src 'none'; base-uri 'none'; form-action 'none'`. Local file access must
remain package-root-contained; `data:` is allowed only for images; `http` and
`https` subresources, frames, navigation, CSS imports, and fetch/XHR/WebSocket
traffic are blocked unless a later manifest-scoped network proposal changes
that default.

Alternative considered: trust all side-loaded extension HTML. This is simpler
but lets an extension delegate its granted bridge capabilities to third-party
scripts.

### Bridge parser fails closed
The WebView JavaScript channel must treat malformed JSON, non-object payloads,
missing required fields, wrong extension ids, and unsupported message types as
structured bridge failures. If a request id exists, the host should reject the
corresponding JavaScript promise. If not, it should record a redacted
diagnostic and keep the editor usable.

Alternative considered: silently ignore malformed traffic. This avoids crashes
but leaves extension authors without actionable diagnostics.

## Risks / Trade-offs
- A strict content policy may break extension author experiments that rely on
  CDN scripts. This is acceptable for the first-stage local host; later
  manifest-scoped network allowances can be proposed.
- A host controller adds a new state boundary. Keep it narrow and avoid pulling
  editor controller state into the extension host.
- Durable enablement persistence may overlap with future Collection settings.
  Keep it adapter-based and narrowly scoped so storage can move later without
  changing UI or contribution semantics.

## Migration Plan
1. Introduce host state/controller behind existing extension host package
   boundaries.
2. Route app and library workspace creation through the controller state.
3. Replace manager panel local toggle state with controller actions.
4. Gate contribution adaptation and widget sessions by controller enablement.
5. Harden WebView content policy and bridge parsing.
6. Add tests that reproduce each review finding before completing the change.
