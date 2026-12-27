# DESIGN.md — Ceramic Coral Visual System (`kj-shell`)

Visual source of truth for `shell/` (Quickshell QML/Qt6). All design tokens live in `shell/theme/Theme.qml` and user-facing strings live in `shell/i18n/Strings.qml`.

---

## 1. Ceramic Coral Palette

100% neutral grayscale (0% blue tint) paired with **Industrial Coral** used surgically on active controls, progress indicators, input focus rings, and sidebar selection markers.

### Base Neutral Scale (`Theme.qml`)
| Token | Hex | Usage |
|---|---|---|
| `gray50` | `#FFFFFF` | Pure white (Light cards, text/thumb on accent) |
| `gray100` | `#F7F7F7` | Primary Light surface |
| `gray200` | `#E8E8E8` | Ceramic window base in Light |
| `gray300` | `#D6D6D6` | Soft strokes and separators in Light |
| `gray400` | `#A0A0A0` | Secondary text in Dark |
| `gray500` | `#858585` | Muted text in Light |
| `gray600` | `#595959` | Secondary text in Light |
| `gray700` | `#252525` | Elevated active surface in Dark |
| `gray800` | `#141414` | Ceramic window base in Dark |

### Semantic Tokens (Light / Dark)
| Token | Light Mode | Dark Mode | Role |
|---|---|---|---|
| `accent` | `#DC4538` | `#E55347` | Primary Coral (switches, sliders, `1.5 px` focus, `3 px` sidebar bar, recording) |
| `accentHover` | `#C9392C` | `#EE675C` | Hover state on Coral accent |
| `accentSubtle` | `rgba(220,69,56, 0.11)` | `rgba(229,83,71, 0.16)` | Subtle Coral active button/pill fill |
| `accentBorder` | `rgba(220,69,56, 0.28)` | `rgba(229,83,71, 0.34)` | Subtle Coral active border |
| `textOnAccent` | `#FFFFFF` | `#FFFFFF` | Text and switch thumb on Coral |
| `surfaceBase` | `#E8E8E8` | `#141414` | Level 0: bezel and standard window background |
| `surfacePrimary` | `#F7F7F7` | `#1A1A1A` | Primary content surface |
| `surfaceCard` / `railModuleBg` | `#FFFFFF` | `#1A1A1A` | Level 2: Bento cards and TopBar modules |
| `surfaceSecondary` | `#EFEFEF` | `#1F1F1F` | Level 3: inner control surfaces and inputs |
| `surfaceTrack` | `#E2E2E2` | `#111111` | Slider and progress bar track |
| `surfaceHover` | `#E4E4E4` | `#2C2C2C` | Neutral hover fill |
| `surfaceActive` | `#FFFFFF` | `#252525` | Neutral active pill (no `#181818` blocks in Light) |
| `borderActive` | `#DCDCDC` | `rgba(255,255,255, 0.13)` | Active surface border |
| `barRailBg` | `rgba(232,232,232, 0.96)` | `rgba(20,20,20, 0.96)` | High-opacity TopBar rail (no compositor blur) |
| `railBg` | `rgba(232,232,232, 0.86)` | `rgba(20,20,20, 0.88)` | Translucent outer shell for popovers and switcher |
| `borderHairline` | `rgba(0,0,0, 0.075)` | `rgba(255,255,255, 0.065)` | Fine module/card divider |
| `borderSubtle` | `rgba(0,0,0, 0.085)` | `rgba(255,255,255, 0.085)` | Standard control border |
| `borderHover` | `rgba(0,0,0, 0.18)` | `rgba(255,255,255, 0.18)` | Hovered control border |
| `textPrimary` | `#161616` | `#F2F2F2` | Primary text |
| `textSecondary` | `#595959` | `#A0A0A0` | Secondary text |
| `textMuted` | `#858585` | `#6E6E6E` | Labels, placeholders, and metadata |
| `danger` | `#C92A2A` | `#F06565` | Errors and destructive confirmations |
| `warning` | `#C26D1F` | `#F59F00` | Warnings and notices |
| `success` | `#1F7A4C` | `#52C98A` | Success / connected indicator |

---

## 2. Surfaces, Elevation, and Selective Blur

- **4-level tonal hierarchy:**
  - **Level 0 / 1 (Container):** `windowBezelBg` (100% opaque in `SettingsWindow` and `FilesWindow`) or `railBg` (translucent in popovers/overlays).
  - **Level 2 (Bento Cards):** `railModuleBg` (`#FFFFFF` Light, `#1A1A1A` Dark) separated tonally without heavy GPU drop shadows (`shadow = false`).
  - **Level 3 (Inner Controls):** `surfaceSecondary` (`#EFEFEF` / `#1F1F1F`).
  - **Level 4 (Interaction):** `StateOverlay` using `stateTint` (`#161616` Light / `#FFFFFF` Dark) at calibrated opacities (`0.06–0.08` hover, `0.11–0.14` press) for zero RGB flash.
- **Selective compositor blur (`compositor/config.toml`):**
  - **Blur enabled (`blur = true`, `blur_ignore_alpha = 0.4`):** strictly `^kj-(launcher|popover|osd|notifications|auth|switcher)$`.
  - **Blur disabled (`blur = false`, solid):** standard windows (`Configuración`, `Archivos`), `kj-bar`, and `kj-backdrop`.

---

## 3. Bento Layout and Concentric Geometry

- **Spatial scale:** multiples of `4 px` (`space1: 4`, `space2: 8`, `space3: 12`, `space4: 16`, `space6: 24`).
- **Formula-derived concentric radii:**
  - Outer panel/rail (`radiusPanel`, `radiusRail`): `16 px` (`radiusIsland`: `14 px`).
  - Bento padding/spacing (`bentoPadding`, `bentoSpacing`): `6 px`.
  - Bento card (`BentoCard`, `bentoCardRadius`): `10 px` (`16 - 6`), inner padding `8 px` (`bentoCardCompactPadding: 6 px`).
  - Inner row/control (`bentoRowRadius`): `6 px`; standard control (`radiusControl`): `8 px`.
- **No nested boxes or duplicate borders:** `BentoCard` defaults to `bordered: false` inside popovers and panels. Never stack bordered boxes inside bordered boxes; rely on tonal separation (`railModuleBg` over `railBg` or `surfaceBase`) and `1 px` `borderHairline` dividers.

---

## 4. Active States and Inputs

- **No black `#181818` blocks in Light Mode:** never use dark blocks for active selections in Light Mode. Use `surfaceActive` (`#FFFFFF` + `borderActive: #DCDCDC` in Light; `#252525` in Dark) or `accentSubtle` + `accentBorder` for Coral active states.
- **Sidebars (`SettingsWindow` and `FilesWindow`):** active item uses a neutral pill (`surfaceActive` + `borderActive`) with a **`3 px × 16 px` vertical Coral marker** (`radius: 1.5`, `leftMargin: 2`, `color: Theme.accent`) and a Coral-tinted icon (`Theme.accent`).
- **Inputs (`TextField.qml`):** `surfaceSecondary` fill, `radius: Theme.radiusControl` (`8 px`), `1 px` `borderSubtle` at rest, and a **`1.5 px` Coral focus ring (`Theme.accent`)** when `input.activeFocus` is true (`dangerBorder` on `error`).

---

## 5. Top Bar (`TopBar.qml`)

- **Geometry:** `barHeight: 44 px`, `barTopMargin: 8 px`, `barSideMargin: 14 px`, `barModuleHeight: 32 px`, `barControlHeight: 26 px`, `popoverTopOffset: 60 px`.
- **Quick Utilities Capsule (right):** groups four controls inside one `quickAppsBlock` capsule (`radiusRailModule: 10`, `implicitWidth: quickAppsRow.implicitWidth + 12`, `spacing: 6`) with uniform spacing:
  1. **Files** (`folder`, `24 × 22 px`),
  2. **Settings** (`settings`, `24 × 22 px`),
  3. **Reload Shell & Umbriel** (`refresh-cw`, `24 × 22 px`),
  4. **Theme Switcher** (`ThemeTogglerButton { compactInline: true }`).
  Active states use `accentSubtle` + `accentBorder` + `Theme.accent` icon tint.
- **Center Pill (active windows):** `.desktop` icon (`16 × 16 px`) + app name (`DemiBold`, `textOnActive` focused / `textPrimary` unfocused / `textMuted` minimized) + `·` separator and distinct window title with progressive elision (`leftMargin: 7`, `rightMargin: 7`, `spacing: 6`), preserving high contrast and clean breathing room around the badge/icon in both themes.

---

## 6. Unified Components, Typography, and Icons

- **Unified Switch (`KjSwitch.qml`):** all switches use `KjSwitch` (`CeramicSwitch` and `ToggleSwitch` are direct aliases). Circular pill track (`34 × 20 px`, `compact: 30 × 18 px`, `radius: height / 2`), `Theme.accent` when checked / `#2C2C2C` (Dark) or `#D4D4D4` (Light) when unchecked, and a circular white thumb (`14 px` / `12 px`).
- **Buttons (`ActionButton.qml`):** `primary` (`Theme.accent` fill, `#FFFFFF` fg), `secondary` (`surfaceSecondary` + `borderSubtle`), `ghost` (transparent), and `dangerConfirm` (`dangerSubtle` + `dangerBorder` + `danger` fg).
- **Icons (`Icon.qml`):** Lucide SVGs cached in `SvgCache`, rasterized 1:1 to physical pixels (`size * dpr`), and loaded lazily only when `visible`.
- **Typography (`UiText.qml`):** `IBM Plex Sans` (UI) and `JetBrains Mono` (monospace), fine-grained pixel sizes (`uiFontSize: 9–18 px` default `12`, `titleFontSize: 10–20 px` default `13`, `monoFontSize: 9–18 px` default `12`, `displayFontSize: 28–52 px` default `36`), defaulting to `Text.NativeRendering` (`Theme.fontRenderType`).

---

## 7. Motion and Animations

- Respects `Theme.motionLevel` (`"spring"` | `"reduced"` | `"off"`).
- Short, crisp durations (`150–180 ms` with `Easing.OutCubic` for standard transitions):
  - `animFast`: `100 ms` · `animPress`: `85 ms` · `animThumb`: `120 ms`
  - `animTabSwitch`: `150 ms` · `animTheme`: `160 ms` · `animPopoverIn`: `170 ms` · `animPillSlide`: `175 ms`
  - Faster exits (`animPopoverOut`: `110 ms`, `animOpacityIn`: `120 ms`).
- **`PanelWindow` open/close rule (Two-Phase Peel):** animate strictly `opacity` and `Translate` (never fractional `scale` on `Text.NativeRendering` popovers, and **never** animate `implicitHeight` during initial open). On open, the ceramic outer shell glides in (`-10 → 0 px`, `170 ms`) followed `40 ms` later by inner Bento content; on close, inner content peels out fast (`65 ms`) before the outer shell retracts (`125 ms`).
