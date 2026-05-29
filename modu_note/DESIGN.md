## Overview

ModuNote uses a warm document-workbench system: the precision and restraint of Vercel-style product UI, softened with Claude-style cream surfaces and coral primary actions. The app should feel calm, editorial, and ready for long study sessions, not like a dark developer console or a test harness. The default atmosphere is a tinted cream canvas (`{colors.canvas}`), with warm ink text (`{colors.ink}`), fine cream hairlines (`{colors.hairline}`), and one recognizable action color: coral (`{colors.primary}`).

Type remains product-first and highly legible. Use a geometric or humanist sans for most app chrome, body, buttons, and labels; reserve monospaced text for technical labels, file-like metadata, and runtime/code surfaces. Headlines are sentence-case, slightly tightened, and never ornamental inside dense workbench surfaces.

Surfaces use a four-step ladder: `{colors.canvas}` (warm cream page floor), `{colors.surface-soft}` (soft inset bands and control fills), `{colors.surface-card}` (selected tabs, feature cards, grouped content), and `{colors.surface-elevated}` (floating chrome where extra separation is needed). Shadows stay exceptionally subtle; depth should come first from color-blocking, hairlines, and spacing. Avoid heavy Material-style elevation.

**Key Characteristics:**

- A single coral primary CTA `{colors.primary}` carries create, confirm, and selected-tool actions. Black ink is text, not the button fill.
- Decoration is restrained. Prefer warm surface contrast, hairlines, and sparse coral accents over gradients, dark chrome, or busy color swatches.
- Every section eyebrow and small label uses the monospace face `{typography.caption-mono}` or `{typography.code}`; everything else is in the geometric sans.
- Subtle stacked-shadow elevation — three offsets layered with 4-12 % black opacity — never a single heavy drop-shadow.
- The app color scale is intentionally small: cream surfaces, warm ink text, coral actions, and a few semantic tones for success, warning, and destructive states.
- Active rows and tabs should use `{colors.surface-card}` instead of a filled coral block. Coral is for primary commitment actions, links, and selected tool affordances.

## Colors

### Brand & Accent

- **Coral / Primary** (`{colors.primary}` — `#cc785c`): The primary action color. Use for create, confirm, selected tool, focused input border, and text links. It should appear deliberately, not as general decoration.
- **Coral Active** (`{colors.primary-active}` — `#a9583e`): Pressed / high-emphasis variant for primary controls.
- **Primary Disabled** (`{colors.primary-disabled}` — `#e6dfd8`): Disabled primary state and the default cream hairline.
- **Accent Teal** (`{colors.accent-teal}` — `#5db8a6`): Sparse status accent for success-like product details.
- **Accent Amber** (`{colors.accent-amber}` — `#e8a55a`): Sparse warm companion accent for badges and category hints.

### Surface

- **Canvas** (`{colors.canvas}` — `#faf9f5`): The warm cream page floor. This replaces cool gray-white as the default app background.
- **Surface Soft** (`{colors.surface-soft}` — `#f5f0e8`): Inset controls, low-emphasis bands, dropdown backgrounds, and secondary fills.
- **Surface Card** (`{colors.surface-card}` — `#efe9de`): Selected navigation rows, active category tabs, feature cards, and grouped content panels.
- **Surface Elevated** (`{colors.surface-elevated}` — `#fffdfa`): Floating toolbars, dialogs, and panels that need a crisp edge over the cream canvas.
- **Surface Dark** (`{colors.surface-dark}` — `#181715`): Optional runtime/code chrome surface. It is not the default app shell background.
- **Hairline** (`{colors.hairline}` — `#e6dfd8`): 1 px dividers, card borders, input borders, and disabled primary tone.
- **Hairline Soft** (`{colors.hairline-soft}` — `#ebe6df`): Barely-visible separators inside a single cream band.

### Text

- **Ink** (`{colors.ink}` — `#141413`): Every heading, primary label, and icon on light surfaces.
- **Body Strong** (`{colors.body-strong}` — `#252523`): Emphasized paragraphs and lead text.
- **Body** (`{colors.body}` — `#3d3d3a`): Default running text.
- **Muted** (`{colors.muted}` — `#6c6a64`): Secondary labels, metadata, breadcrumbs, inactive nav text.
- **Muted Soft** (`{colors.muted-soft}` — `#8e8b82`): Captions, timestamps, placeholder text, fine print.
- **On Primary** (`{colors.on-primary}` — `#ffffff`): Text and icons on coral primary controls.
- **On Dark** (`{colors.on-dark}` — `#faf9f5`): Cream-tinted text on `{colors.surface-dark}` code/runtime surfaces.

### Semantic

- **Success** (`{colors.success}` — `#5db872`): Available states and positive status dots.
- **Warning** (`{colors.warning}` — `#d4a017`): Caution states and pending indicators.
- **Error** (`{colors.error}` — `#c64545`): Destructive actions, validation errors, and failed states.

### Decorative Accent

The app does not rely on a signature gradient. Its decoration system is warm surface contrast plus sparse coral emphasis:

- **Coral action accents** (`{colors.primary}` `#cc785c` → `{colors.primary-active}` `#a9583e`) — used for primary actions, links, selected tools, and focused input states.
- **Cream surface rhythm** (`{colors.canvas}` `#faf9f5` → `{colors.surface-soft}` `#f5f0e8` → `{colors.surface-card}` `#efe9de`) — used to separate navigation, cards, panels, and active rows without visual noise.
- **Dark product chrome** (`{colors.surface-dark}` `#181715`, optional) — reserved for runtime/code panels or product mockups, not default app navigation.

Do not introduce a cool blue/cyan accent or a decorative multi-color mesh unless the screen explicitly needs a marketing hero. The product shell should read as a focused cream document surface.

## Typography

### Font Family

Two custom faces carry the entire system:

1. **A custom geometric sans** (extracted as `Geist`) for every display, body, button, link, and label. Weights 400 / 500 / 600 are the working set; the face never appears in 700 or heavier. Display sizes are tracked aggressively negative (`-2.4 px` at 48 px hero, `-1.28 px` at 32 px section); body stays at neutral or slightly-negative tracking.
2. **A custom monospaced face** (extracted as `Geist Mono`) for terminal mockups, code blocks, and small mono-caption labels — anything that wants to signal "technical." Weight 400 only at 12 – 13 px. Tracking neutral.

A condensed display sans (`Space Grotesk`) is loaded as a third face for occasional editorial moments but does not render as the primary face anywhere in the captured surfaces.

### Hierarchy

| Token                         | Size | Weight | Line Height | Letter Spacing | Use                                                                                    |
| ----------------------------- | ---- | ------ | ----------- | -------------- | -------------------------------------------------------------------------------------- |
| `{typography.display-xl}`     | 48px | 600    | 48px        | -2.4px         | Hero headline ("Build and deploy on the AI Cloud.").                                   |
| `{typography.display-lg}`     | 32px | 600    | 40px        | -1.28px        | Section headlines ("Your frontend, delivered.", "A compute model for all workloads."). |
| `{typography.display-md}`     | 24px | 600    | 32px        | -0.96px        | Card-cluster headlines, pricing-tier names.                                            |
| `{typography.display-sm}`     | 20px | 600    | 28px        | -0.6px         | Inline display micro-headings.                                                         |
| `{typography.body-lg}`        | 18px | 400    | 28px        | 0              | Lead paragraphs under section headlines.                                               |
| `{typography.body-md}`        | 16px | 400    | 24px        | 0              | Default body paragraph.                                                                |
| `{typography.body-md-strong}` | 16px | 500    | 24px        | 0              | Bolded inline body.                                                                    |
| `{typography.body-sm}`        | 14px | 400    | 20px        | -0.28px        | Secondary body, nav-link text, button-md labels.                                       |
| `{typography.body-sm-strong}` | 14px | 500    | 20px        | -0.28px        | Nav CTA labels, table-row emphasis.                                                    |
| `{typography.caption}`        | 12px | 400    | 16px        | 0              | Footer secondary lines, badge labels.                                                  |
| `{typography.caption-mono}`   | 12px | 400    | 16px        | 0              | Section eyebrows and label captions that want a technical voice.                       |
| `{typography.code}`           | 13px | 400    | 20px        | 0              | Inline code, terminal mockups, command snippets.                                       |
| `{typography.button-md}`      | 14px | 500    | 20px        | 0              | Small / nav-scale button labels.                                                       |
| `{typography.button-lg}`      | 16px | 500    | 24px        | 0              | Marketing-scale pill button labels.                                                    |

### Principles

- **Negative tracking is part of the voice.** Display sizes use aggressive `-2.4` to `-0.6` px tracking. Reverting to default tracking breaks the brand.
- **Sentence-case headlines, period-terminated.** Headlines like "Build and deploy on the AI Cloud." end with a deliberate period — that punctuation is part of the brand's voice.
- **Mono for the technical layer only.** Section eyebrows, code blocks, terminal mockups. Body paragraphs never set in mono.
- **Weight 600 is the display ceiling.** The geometric sans never appears at 700 / 800. The brand reads as a calmer system because of this.

### Note on Font Substitutes

The two primary faces are proprietary (custom-cut for the brand). Open-source substitutes:

- **Geometric sans** — _Inter_ (400 / 500 / 600) is the closest stylistic match; `font-feature-settings: "ss01", "ss02"` enables the geometric alternates. _Satoshi_ is a passable second choice.
- **Monospace** — _JetBrains Mono_ (400) at 12 – 13 px matches the technical voice. _IBM Plex Mono_ is the second-best option.

## Layout

### Spacing System

- **Base unit**: 4 px. The brand's `--geist-space` token is exactly 4 px and every captured value is a multiple of 4.
- **Tokens**: `{spacing.xxs}` 4 px · `{spacing.xs}` 8 px · `{spacing.sm}` 12 px · `{spacing.md}` 16 px · `{spacing.lg}` 24 px · `{spacing.xl}` 32 px · `{spacing.2xl}` 40 px · `{spacing.3xl}` 48 px · `{spacing.4xl}` 64 px · `{spacing.5xl}` 96 px · `{spacing.6xl}` 128 px · `{spacing.section}` 192 px.
- **Section padding**: product bands use `{spacing.4xl}` to `{spacing.5xl}` top/bottom. Hero or onboarding bands can stretch to `{spacing.section}` to give cream whitespace room to breathe.
- **Card interior padding**: marketing cards sit at `{spacing.lg}` to `{spacing.xl}`; template-grid cards stay tighter at `{spacing.md}` because they sit in a denser grid.
- **Inline gap**: button rows, nav rows, and chip rows use `{spacing.sm}` to `{spacing.md}` between siblings. The brand's `--geist-gap` is exactly 24 px.

### Grid & Container

- **Max width**: ~1400 px (`--ds-page-width`); the legacy `--geist-page-width` is 1200 px and still appears on some marketing surfaces. Content centres with horizontal gutters of `{spacing.lg}` 24 px on desktop, `{spacing.md}` 16 px on mobile.
- **Column patterns**:
  - Three-feature row: 3-up at desktop, 1-up at mobile (rows like "Web Apps / Composable Commerce / Multi-tenant Platforms").
  - Tab pill row: 5-up centred row of `tab-ghost` pills.
  - Template-grid cluster: 5-up at desktop, scaling to 1-up at mobile.
  - Pricing tier grid: 3-up at desktop with the featured tier using a dark product surface or coral callout, not a default black CTA fill.
  - Logo strip: ~5 logos wide, single row.

### Whitespace Philosophy

Warm whitespace does most of the decorative lifting; surface changes separate bands. Section spacing is generous — `{spacing.4xl}` to `{spacing.5xl}` between bands lets the cream canvas breathe. Inside a card, the headline/paragraph stack is tight (`{spacing.xs}` 8 px gap), then a wider gap before the CTA cluster. The page reads as engineered and calm — large gaps + tight interior, never the other way around.

### Responsive Strategy

#### Breakpoints

| Name       | Width       | Key Changes                                                                                                       |
| ---------- | ----------- | ----------------------------------------------------------------------------------------------------------------- |
| Mobile     | < 600px     | Hero stacks; nav collapses to hamburger; 3-up feature grids drop to 1-up; tab pill row enables horizontal scroll. |
| Tablet     | 600–959px   | 3-up grids drop to 2-up; nav still horizontal.                                                                    |
| Desktop    | 960–1199px  | Full 3-up grids; pricing 3-up.                                                                                    |
| Wide       | 1200–1399px | Container caps at 1400 px content width.                                                                          |
| Ultra-wide | ≥ 1400px    | Content stays centred at 1400 px; bands stretch edge-to-edge in colour but content holds the max-width.           |

#### Touch Targets

The `button-primary` pill renders at ~32 px tall in nav and ~48 px tall in marketing contexts. Marketing CTAs comfortably meet WCAG AAA at all breakpoints; nav buttons inflate touch area through `{spacing.xs}` padding on mobile to meet the 44 × 44 px floor.

#### Collapsing Strategy

- **Nav**: full link row + secondary text actions + one coral primary action at desktop. Collapses to logo + hamburger at mobile with the menu opening as a full-overlay.
- **Hero**: warm cream whitespace stays centred; headline + body stack vertically at all breakpoints.
- **Three-feature row**: 3-up → 2-up → 1-up at the breakpoints above; cards keep their `{rounded.md}` 8 px shape across all viewports.
- **Pricing card grid**: 3-up at desktop, vertical stack at mobile with `pricing-card-featured` always sitting in the middle.
- **Template grid**: 5-up → 3-up → 2-up → 1-up. Each `template-card` keeps its 16:9 aspect on the image.

#### Image Behavior

- **Coral accent fields**: used at callout scale or as primary controls, never as dense decoration.
- **Customer logos**: rendered as monochrome SVGs in the logo strip; consistent 24 px height.
- **Code editor mockup**: dark `{colors.surface-dark}` rectangle with mono text rendered inside; treated as an image at the layout level.
- **Template thumbnails**: 16:9 landscape inside `{rounded.md}` card chrome; lazy-loaded; consistent grayscale palette in the placeholder state.

## Elevation & Depth

| Level                    | Treatment                                                                                               | Use                                                                      |
| ------------------------ | ------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------ |
| Level 0 — Flat           | No shadow, optional cream surface contrast.                                      | Body bands and primary library/note workbench surfaces.                  |
| Level 1 — Hairline       | 1 px `{colors.hairline}` border.                                                | Default card, input, toolbar, and panel chrome.                          |
| Level 2 — Subtle Drop    | `0px 1px 3px rgba(20,20,19,0.08)` plus hairline.                                | Slightly elevated floating controls.                                     |
| Level 3 — Soft Stack     | `0px 2px 8px rgba(20,20,19,0.08)` plus hairline.                                | Modal, dropdown, and floating document panels.                           |
| Level 4 — Product Dark   | `{colors.surface-dark}` without heavy shadow.                                   | Runtime/code surfaces and developer product chrome.                      |

The brand uses color-block first, shadow second. When shadows are needed, keep them faint and warm; hairline rings keep edges crisp.

### Decorative Depth

- **Cream surface rhythm as depth**: switching from `{colors.canvas}` to `{colors.surface-soft}` or `{colors.surface-card}` creates hierarchy without darkness.
- **Coral as action depth**: coral should make a control feel actionable, not decorative.
- **Dark product chrome as contrast**: use `{colors.surface-dark}` for code/runtime panels only, where the content benefits from a developer-console metaphor.

## Shapes

### Border Radius Scale

| Token               | Value  | Use                                                                                                  |
| ------------------- | ------ | ---------------------------------------------------------------------------------------------------- |
| `{rounded.none}`    | 0px    | Full-bleed hero / footer bands.                                                                      |
| `{rounded.xs}`      | 4px    | Tightest inline pill — the `nav-cta-signup` 6-px-radius button (mapped to `xs/sm`).                  |
| `{rounded.sm}`      | 6px    | The brand's `--geist-radius` token — base UI radius for in-app buttons, form inputs, dropdown menus. |
| `{rounded.md}`      | 8px    | The brand's `--geist-marketing-radius` token — feature cards, template cards.                        |
| `{rounded.lg}`      | 12px   | Slightly larger card chrome (pricing-card variants).                                                 |
| `{rounded.xl}`      | 16px   | Largest card chrome — when a card hosts a hero image cap.                                            |
| `{rounded.pill-sm}` | 64px   | Tab-ghost pills inside the "AI Apps / Web Apps / Ecommerce / Marketing / Platforms" row.             |
| `{rounded.pill}`    | 100px  | The marketing CTA pill — `button-primary`, `button-secondary`, "Start Deploying" pill.               |
| `{rounded.full}`    | 9999px | Icon-button circular containers, nav-link ghost pills.                                               |

### Photography Geometry

- **Mesh gradient**: full-bleed 2-D atmospheric backdrop, never cropped to a frame; treated as the page's wallpaper.
- **Customer logos**: monochrome SVG, consistent 24 px height in a flex row.
- **Code editor mockup**: 16:10 dark rectangle, `{rounded.md}` corners.
- **Template thumbnails**: 16:9 landscape inside `{rounded.md}` chrome.
- **Showcase imagery**: 2:1 or 16:9 inside `{rounded.lg}` to `{rounded.xl}` chrome with a stacked shadow.

## Components

### Buttons

**`button-primary`** — the canonical coral commitment action.

- Background `{colors.primary}`, text `{colors.on-primary}`, label set in `{typography.button-lg}` or `{typography.button-md}`, padding `12px 20px`, minimum height 40 px, shape `{rounded.md}` 8 px. Use for create, confirm, and selected tool actions.

**`button-secondary`** — the cream outlined action paired with the coral primary.

- Background `{colors.canvas}`, text `{colors.ink}`, 1 px `{colors.hairline}` border, same typography + padding as `button-primary`, shape `{rounded.md}`.

**`button-primary-sm`** — the compact coral action used inside dense app chrome.

- Background `{colors.primary}`, text `{colors.on-primary}`, label set in `{typography.button-md}` (14 px / 500), minimum height 36 px, shape `{rounded.sm}` or `{rounded.md}` depending on density.

**`button-secondary-sm`** — the compact cream outlined action paired with `button-primary-sm`.

- Background `{colors.canvas}`, text `{colors.ink}`, 1 px `{colors.hairline}` border, same typography + shape as `button-primary-sm`.

**`tab-ghost`** — the centred-row tab pill ("AI Apps / Web Apps / Ecommerce / Marketing / Platforms").

- Background transparent when inactive; active background `{colors.surface-card}`, text `{colors.ink}`, label set in `{typography.body-sm}`, padding `8px {spacing.md}`, shape `{rounded.md}`.

**`icon-button-circular`** — the circular icon container (often a "?" or arrow inside).

- Background `{colors.canvas}` or transparent, ink icon, optional 1 px `{colors.hairline}` border, shape `{rounded.full}`.

**Nav CTAs:**

**`nav-cta-signup`** — the compact coral primary action in the nav row.

- Background `{colors.primary}`, text `{colors.on-primary}`, label `{typography.body-sm-strong}`, padding `0px {spacing.xs}`, height 32-36 px, shape `{rounded.sm}` or `{rounded.md}`.

**`nav-cta-login`** — the white "Log In" button in the nav.

- Background transparent or `{colors.canvas}`, text `{colors.primary}`, same typography / height / shape as `nav-cta-signup`.

**`nav-cta-ask-ai`** — the small "Ask AI" button with a faint border.

- Background `{colors.canvas}`, text `{colors.ink}`, 1 px solid `{colors.hairline}` border, same typography / height / shape.

### Cards & Containers

**`card-marketing`** — the canonical warm feature card (3-up section cards).

- Background `{colors.surface-card}` or `{colors.surface-elevated}`, text `{colors.ink}`, padding `{spacing.lg}` 24 px, shape `{rounded.md}` 8 px. Carries a hairline and at most a Level 2 subtle drop.

**`card-marketing-large`** — the larger marketing card used for "compute model" / "AI Gateway" callouts.

- Background `{colors.surface-elevated}`, text `{colors.ink}`, padding `{spacing.xl}`, shape `{rounded.lg}` 12 px. Carries a hairline and soft warm shadow only when separation is needed.

**`card-soft`** — the soft-tinted card used inside cluster groups.

- Background `{colors.surface-soft}`, text `{colors.ink}`, padding `{spacing.lg}`, shape `{rounded.md}`.

**`template-card`** — the deploy-template card in the "Deploy your first app" grid.

- Background `{colors.surface-elevated}`, text `{colors.ink}`, padding `{spacing.md}` 16 px, shape `{rounded.md}` 8 px. Hosts a 16:9 thumbnail at the top.

**`code-editor-mockup`** — the dark code-preview surface inside marketing bands.

- Background `{colors.surface-dark}`, text `{colors.on-dark}`, body in `{typography.code}` (13 px / Geist Mono), padding `{spacing.lg}` 24 px, shape `{rounded.md}` 8 px.

**`pricing-card`** — the default pricing-tier card.

- Background `{colors.surface-elevated}`, text `{colors.ink}`, padding `{spacing.xl}` 32 px, shape `{rounded.lg}` 12 px. Inside: tier name in `{typography.display-md}`, price in `{typography.display-xl}`, feature list in `{typography.body-md}` rows, CTA at the bottom.

**`pricing-card-featured`** — the highlighted tier card.

- Background `{colors.surface-dark}` with `{colors.on-dark}` text, or a full coral callout when the tier is a conversion moment. CTA should remain legible and should not create a black-button cluster.

### Inputs & Forms

**`form-input`** — the canonical text input.

- Background `{colors.canvas}`, text `{colors.ink}`, 1 px solid `{colors.hairline}` border, body in `{typography.body-sm}` (14 px), padding `0px {spacing.sm}`, height 40 px (the brand's `--geist-form-height`), shape `{rounded.sm}` 6 px.

**`form-input-sm`** — small-height variant (32 px tall) for tight forms.

- Same as `form-input` but height 32 px (the `--geist-form-small-height`).

**`form-input-lg`** — large-height variant (48 px tall) for hero CTAs.

- Same as `form-input` but height 48 px (the `--geist-form-large-height`); body in `{typography.body-md}` 16 px.

### Navigation

**`nav-bar`** — the sticky top nav.

- Background `{colors.canvas}`, text `{colors.ink}`, height 64 px (the brand's `--header-height`), padding `{spacing.sm} {spacing.lg}`. Layout: logo left, link row centre, "Ask AI / Log In / Sign Up" cluster right.

**`nav-link`** — the centred link row inside `nav-bar`.

- Text `{colors.body}`, set in `{typography.body-sm}`, padding `{spacing.xs} {spacing.sm}`, shape `{rounded.full}` (ghost pill — visible only on hover or active, but the radius is documented).

**`footer`** — the bottom 4-column nav.

- Background `{colors.canvas}`, text `{colors.body}`, padding `{spacing.4xl} {spacing.lg}`. Eyebrow column labels in `{typography.caption-mono}` (uppercase mono effect); link rows in `{typography.body-sm}`.

### Signature Components

**`hero-band`** — the cream hero or onboarding band.

- Background `{colors.canvas}` or `{colors.surface-soft}`, text `{colors.ink}`, padding `{spacing.4xl} {spacing.lg}`. Inside: a small label above the headline, the headline in `{typography.display-xl}`, a body lead in `{typography.body-lg}`, then a CTA row with `button-primary` + `button-secondary`.

**`feature-cream-band`** — the secondary section that hosts warm surface contrast with feature copy on top.

- Background `{colors.canvas}`, text `{colors.ink}`, padding `{spacing.5xl} {spacing.lg}`. Section headline in `{typography.display-lg}`; supporting body in `{typography.body-md}`.

**`showcase-band-light`** — a soft-canvas section ("Deploy your first app in seconds").

- Background `{colors.surface-soft}`, text `{colors.ink}`, padding `{spacing.5xl} {spacing.lg}`.

**`showcase-band-dark`** — a dark product-chrome band for code/runtime surfaces.

- Background `{colors.surface-dark}`, text `{colors.on-dark}`, padding `{spacing.5xl} {spacing.lg}`. Often contains a `code-editor-mockup` flush with the band.

**`logo-strip`** — the customer-logo wrapping row near the top of the page.

- Background `{colors.canvas}`, text `{colors.body}`, padding `{spacing.lg} {spacing.xl}`. Logos rendered as monochrome SVGs at consistent height.

**`badge-secondary`** — the small inline metadata pill ("New", "Beta", "Live").

- Background `{colors.surface-soft}`, text `{colors.body}`, body in `{typography.caption}`, padding `0px {spacing.xs}`, shape `{rounded.full}`.

**`banner-marketing`** — the "Introducing X" announcement pill at the top of pages.

- Background `{colors.surface-soft}`, text `{colors.body}`, body in `{typography.body-sm}`, padding `{spacing.xs} {spacing.sm}`, shape `{rounded.full}`.

**`link-inline`** — body-copy inline links.

- Text `{colors.primary}` (`#cc785c`), body in `{typography.body-md}`, underlined on press.

### Examples (illustrative)

> Auto-derived kit-mirror demonstration surfaces (`scripts/derive-examples-block.mjs`). Each `ex-*` entry references brand-native primitives so downstream consumers (`/preview-design`, `/generate-kit`) re-skin the same 10 surfaces consistently. `TO_FILL` markers indicate missing primitives — resolve in the LLM judgment pass.

**`ex-pricing-tier`** — Default Pricing tier card. Re-uses feature-card chrome with warm cream surface.

- Properties: `backgroundColor`, `textColor`, `borderColor`, `rounded`, `padding`

**`ex-pricing-tier-featured`** — Featured/highlighted tier using either dark product chrome or a coral callout surface.

- Properties: `backgroundColor`, `textColor`, `rounded`, `padding`

**`ex-product-selector`** — What's Included summary card — re-purposed for SaaS / B2B verticals (NOT a literal product gallery).

- Properties: `backgroundColor`, `rounded`, `padding`

**`ex-cart-drawer`** — Subscription summary — re-purposed for SaaS / B2B (line items per add-on, not literal cart).

- Properties: `backgroundColor`, `rounded`, `padding`, `item-divider`

**`ex-app-shell-row`** — Sidebar nav row inside the App Shell example. Active state uses brand primary as the indicator.

- Properties: `backgroundColor`, `activeIndicator`, `rounded`, `padding`

**`ex-data-table-cell`** — Default data-table th + td chrome. Header uses mono-caps eyebrow typography; body uses body-sm.

- Properties: `headerBackground`, `headerTypography`, `bodyTypography`, `cellPadding`, `rowBorder`

**`ex-auth-form-card`** — Sign-in / sign-up card. Re-uses feature-card chrome with text-input primitives inside.

- Properties: `backgroundColor`, `rounded`, `padding`

**`ex-modal-card`** — Modal dialog surface — same chrome as feature-card with elevated shadow.

- Properties: `backgroundColor`, `rounded`, `padding`

**`ex-empty-state-card`** — Empty-state illustration frame.

- Properties: `backgroundColor`, `rounded`, `padding`, `captionTypography`

**`ex-toast`** — Toast notification surface — feature-card shape + medium shadow.

- Properties: `backgroundColor`, `rounded`, `padding`, `typography`

## Do's and Don'ts

### Do

- Reserve `{colors.primary}` (`#cc785c`) for primary CTAs, selected tools, focused input borders, and text links. Coral is the conversion target; black ink is for text and icons.
- Use `{rounded.md}` 8 px for standard app buttons and `{rounded.sm}` 6 px for very dense controls. Large pill buttons are reserved for explicit marketing surfaces, not routine workbench chrome.
- Set every headline in `{typography.display-*}` weight 600, sentence-case, often period-terminated. Aggressive negative tracking is part of the voice.
- Use warm cream surface contrast and hairlines as the main decoration. Add coral sparingly where a user commits an action.
- Layer stacked shadows (multiple small offsets with inset hairline) rather than single heavy drops. The brand's elevation is calmer than Material.
- Cycle page surfaces in `{colors.canvas}` → `{colors.surface-soft}` → `{colors.surface-card}`. Dark surfaces are reserved for code/runtime product chrome, not the default library or note editor shell.
- Set every code block and technical eyebrow in `{typography.code}` / `{typography.caption-mono}`. Mono is the voice of the platform.

### Don't

- Don't use black-filled buttons for primary actions. They read too severe for the warm document-workbench system.
- Don't render headlines in all-caps. Sentence-case + negative tracking is non-negotiable.
- Don't drop a single heavy drop-shadow on cards. The brand's elevation is built from stacked small offsets + inset hairline rings.
- Don't use cool blue/cyan as the app accent. Coral is the brand action color.
- Don't promote the geometric sans to weight 700. The brand's display ceiling is 600.
- Don't fill selected navigation rows with coral. Use `{colors.surface-card}` for selected rows and reserve coral for commitment actions.
- Don't set body paragraphs in the mono face. The mono is for code + technical labels only.
