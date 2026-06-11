# Design

Soviet Constructivist agitprop for a macOS dictation tool. The user is the Dictator; the app is the apparatus. Themed chrome over standard layouts: oxblood red carries the identity, ink on bone paper carries the text, one stroke of imperial gold marks ceremony. This file is the visual contract; `PRODUCT.md` is the strategic one.

Platform note: this is a SwiftUI/AppKit app, not web. Colors are specified in OKLCH (for rationale and future tuning) with the exact sRGB triples to paste into `Color(red:green:blue:)`. There is no CSS; the "tokens" below are intended to live in a single `Theme.swift`.

## Theme

**Adaptive, following the system appearance. The Indicator pill is always dark glass.**

The metaphor survives both schemes: a printed decree on **bone paper** in light, the same decree on **charcoal newsprint** in dark. Oxblood and gold carry the identity either way; the accents brighten in dark so they hold on charcoal. Most users run the OS dark, so dark is the surface they will actually see, it is a first-class target, not an afterthought.

- **Windows** (Settings, Onboarding, History) follow the system: bone surface in light, charcoal in dark, with text inverting (ink-on-bone / bone-on-charcoal). Implemented with adaptive tokens (`Palette.surface`, `Palette.ink`), not a forced `colorScheme`. To hard-pin a window dark regardless of system, add `.preferredColorScheme(.dark)` at its root.
- **The Indicator pill** stays **dark translucent glass** in both schemes: it floats over arbitrary, unknowable backgrounds and must hold contrast every way, so it is near-black glass with gold/red glyphs. Constant by design.

## Color

**Strategy: Committed.** Oxblood red is not a 10% accent; it carries section headers, primary actions, the recording state, and the menu-bar identity. Surface and ink do the reading work. Imperial gold is the single ceremonial accent, reserved for success, seals, and the locked state. This is a four-role palette held with discipline, not a rainbow.

Tokens are adaptive: each resolves to a light or dark sRGB triple at render time (see `adaptive()` in `Theme.swift`). Surfaces flip; accents brighten in dark so they hold on charcoal.

| Token | sRGB light | sRGB dark | Use |
|---|---|---|---|
| `surface` | `0.96, 0.95, 0.92` (bone) | `0.12, 0.11, 0.10` (charcoal) | Window background |
| `panel` | `0.91, 0.89, 0.84` | `0.17, 0.16, 0.15` | Grouped sections, rows, secondary fills |
| `ink` (primary text) | `0.13, 0.12, 0.11` | `0.93, 0.91, 0.85` | Body text, labels, outlines. Never `#000`/`#fff`. |
| `inkSoft` (secondary) | `0.36, 0.34, 0.32` | `0.64, 0.62, 0.57` | Captions, hints |
| `oxblood` (brand) | `0.60, 0.12, 0.12` | `0.80, 0.20, 0.17` | Headers, primary buttons, recording, toggles |
| `oxbloodBright` (alert) | `0.74, 0.15, 0.13` | `0.88, 0.26, 0.20` | Destructive actions, hard errors, on-dark recording |
| `gold` (ceremony) | `0.85, 0.68, 0.21` | `0.90, 0.74, 0.30` | Success, seals, locked state, laurels |
| `onAccent` (on oxblood) | `0.97, 0.96, 0.93` | *(constant)* | Text/icons sitting on an oxblood fill, light in both schemes |
| `pillInk` (pill surface) | `0.10, 0.09, 0.08` | *(constant)* | Indicator background only |

Rules:
- **`onAccent`, not `surface`, for text on an oxblood fill.** The oxblood fill is dark red in both schemes, so its label must stay light in both. Using the adaptive `surface` there would turn the label dark-on-red in dark mode.
- **Gold is decorative/large-only on light.** It fails AA as body text on bone. Gold text is allowed on the dark pill, on charcoal, or at display size as ornament. Functional text on bone is `ink` or `oxblood`.
- **Retire `matrixGreen`** (`Indicator.swift:50`) as the recording tint. Recording = **Oxblood** ("on air"), locked/Martial Law = **Imperial Gold**. Green is off-brand and, paired with gold/red, a color-blindness trap. State is also always carried by icon (mic / lock / slash) and label, never color alone.
- Toggles, steppers, focus rings tint **Oxblood**, replacing the default `Color.accentColor` currently used in Settings/Onboarding.

## Typography

System fonts only (no bundling). Personality comes from *weight, width, case, and tracking*, not from a custom face. macOS 26 SF supports compressed/condensed widths, which is the entire Constructivist display voice for free.

| Token | SwiftUI | Treatment | Use |
|---|---|---|---|
| **Banner** | `.system(size: 22, weight: .heavy, width: .compressed)` | UPPERCASE, tracking +0.5 | Window titles, onboarding hero, "STATE OF THE NATION" |
| **Decree** | `.system(size: 15, weight: .bold, width: .condensed)` | UPPERCASE, tracking +0.4 | Section headers, primary button labels |
| **Body** | `.system(size: 13, weight: .regular)` | sentence case | All readable prose, descriptions, settings rows |
| **Caption** | `.system(size: 11, weight: .medium)` | sentence case, Ink Soft | Hints, secondary labels, footnotes |
| **Ledger** | `.system(size: 13, weight: .semibold, design: .monospaced)` | tabular | Stats, WPM, counts, durations ("the quota") |

- Scale ratio ~1.2 between Caption → Body → Decree → Banner. Tight, because product UI has many type elements.
- **Caps and condensed are for headers, buttons, and stats only.** Body and any multi-line reading text stay sentence-case system regular. (Guardrail: no all-caps walls.)
- Monospace `Ledger` for every number, throughput stat reads like a five-year-plan quota and aligns in columns.
- Body prose capped at 65–75ch (History comparison view, onboarding copy).

## Layout

Standard SwiftUI structure, reskinned. Do not reinvent controls.

- **Spacing scale (pt):** 4, 8, 12, 16, 24, 32. Vary it for rhythm; sections breathe at 24/32, rows pack at 8/12.
- **Corner radius:** small and angular. 4pt for buttons, fields, panels (Constructivist is hard-edged, not pill-soft). The **Indicator keeps its capsule** (it's a floating status object, and the shape is functional).
- **Sections over cards.** Use grouped `Form`/`List` sections with a 1pt Ink-Soft border and Bone-Dim fill. No nested cards. No identical card grids.
- **Section headers are banners, not labels:** a `Decree`-styled caps title in Oxblood, optionally preceded by a `star.fill` ornament or followed by a thin full-width Oxblood rule. (Note: a banner is a full bar or a leading ornament, *not* a thick colored left-border on a card, that side-stripe pattern is banned.)
- Settings tabs keep their themed names (Regime / Scribes / Censorship), now rendered in `Decree` caps.

## Components

Every interactive component ships all states: default, hover, focus, active, disabled. Themed, but behaviorally standard.

- **Primary button ("Decree"):** Oxblood fill, Bone text, `Decree` caps label, 4pt radius. Hover darkens ~6%, active darkens ~12%, disabled drops to Ink-Soft fill at 0.4. Focus ring Oxblood.
- **Secondary button:** Bone fill, 1pt Ink border, Ink `Decree` label. For non-primary actions.
- **Destructive button:** Oxblood Bright fill (delete model, reset). Always paired with an icon + explicit verb, never color alone.
- **Toggle / Stepper / Picker:** tint Oxblood. Otherwise native.
- **Text field:** Bone-Dim fill, 1pt Ink-Soft border, 4pt radius, Oxblood focus ring.
- **Section seal:** the success/ceremony unit, a centered `laurel.leading` + caps text + `laurel.trailing` in Imperial Gold (the pattern already prototyped in `Indicator.swift:86-94`). Reuse it for success states and the History stats header.
- **Empty states teach, in character:** History empty = a stamped "NO DECREES ON RECORD" with a one-line instruction in Body underneath (literal meaning always legible). Never a bare "Nothing here."
- **Menu-bar identity:** keep `crown.fill` for idle (`AppDelegate.swift:288`), `waveform` recording, `hourglass` processing. The crown *is* the logo until there's an app icon.

### Motif kit (accents, zero friction)
- `star.fill` as bullet/ornament and divider mark.
- Laurel pair (`laurel.leading`/`laurel.trailing`) framing seals and ceremony.
- Full-width Oxblood hairline rules under banner headers.
- Angled rubber-stamp text ("ENACTED", "CLASSIFIED", "ON RECORD") for transient success and empty states, ~ -8° rotation, Oxblood or Gold outline.
- Optional sunburst rays behind the onboarding crown hero.
- **Banned motifs (guardrail):** hammer-and-sickle, real flags, any real insignia. Stars/laurels/crowns/seals/banners only.

## Motion

- 150–250ms, ease-out (quart/quint). No bounce, no elastic. Motion conveys state, not decoration.
- **The stamp:** success feedback is a quick scale 1.06 → 1.0 "thunk" (~180ms ease-out) on the seal, reading as a stamp impact, plus the propaganda line fade-in. This is the one signature motion; it conveys "decree enacted," so it earns its place.
- Live waveform amplitude animation stays (it's state).
- `reduce-motion`: stamp degrades to a 150ms opacity fade; waveform holds at mid amplitude. No layout-property animation, ever.

## Voice & copy

The copy *is* half the design. Deadpan regime register; flattery aimed at the user.

- Established propaganda success lines live in `AppDelegate.swift:262` ("Glorious.", "History will remember this.", "The Five-Year Plan advances."). That list is the canonical tone reference; extend it in the same key.
- Labels: prefer the regime noun with the plain meaning adjacent or obvious. "SCRIBES" (models), "CENSORSHIP" (dictionary), "REGIME" (general settings), "MARTIAL LAW" (locked hands-free), "DECREE" (a dictation).
- Errors stay literal under the flavor: "DIDN'T CATCH THAT" (empty transcription), "DECREE TOO BRIEF" (under 0.5s) over the literal hint. Never a joke that hides what went wrong.
- No em dashes (use commas, colons, periods). Keep lines short; a decree is terse.

## Implementation note

Land this as a single `Sources/Dictator/Theme.swift` exposing `Palette` (the sRGB colors above), `Font` extensions (the five tokens), `Spacing`, and reusable view modifiers (`.decreeButton()`, `.bannerHeader()`, `.sectionSeal()`). Then migrate surfaces in order of visibility: Indicator (retire matrixGreen) → Onboarding hero → Settings tabs → History. Each surface keeps its existing structure; only color, type, and accents change. The build/verify loop is unchanged: `pkill -x Dictator; ./scripts/build-app.sh && open build/Dictator.app`.
