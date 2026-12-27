---
name: kj-audit
description: Technical, performance (RAM/CPU), security, and visual consistency (DESIGN.md) audit for kj-shell. Activate obligatorily after completing a new feature or refactor, before making a commit, or whenever the user requests a performance, security, or visual audit.
---

# `kj-audit` Skill — Comprehensive Audit for `kj-shell`

Run all 4 blocks below against the modified files (or the entire repository when a full audit is requested). Do not consider a feature complete or recommend a commit while any **Critical** finding remains unresolved.

---

## Block 1 — RAM & CPU Audit
Inspect `shell/` and `scripts/` for idle overhead and leaks:

1. **Timers and polling:**
   - Search all `Timer` declarations (`grep -rn "Timer" shell/`).
   - Ensure no `Timer` with `repeat: true` runs at idle or at short intervals (`< 1000 ms`), except bounded single-shot debounces (`repeat: false`) or active user-triggered animations.
   - Confirm reactive services use events (`dbus-monitor`, `umbriel subscribe`, Qt signals) instead of polling.
2. **`Process` concurrency and backoff:**
   - Check every new or modified `Process`: must have a concurrency guard (`if (proc.running) return;`) or explicit controlled restart/backoff, never an unguarded restart loop in `onExited`.
   - Confirm Python helpers (`scripts/kj-*`) use timeouts on subprocess calls and exit promptly.
3. **Lazy mounting (`Loader`):**
   - Verify heavy windows, popovers, overlays, and tabs mount inside a `Loader` with `active: false` when closed so memory is freed at rest.
4. **Bindings, layout, and blur:**
   - Flag expensive bindings inside `ListView`/`Repeater` delegates that re-evaluate on scroll or every frame.
   - Verify there is **no** `Behavior on implicitHeight` (or height animation) during the initial open of a `PanelWindow`.
   - Verify compositor blur (`compositor/config.toml`) and heavy effects apply only to popovers/overlays (`^kj-(launcher|popover|osd|notifications|auth|switcher)$`) and never to standard windows (`SettingsWindow`, `FilesWindow`) or `TopBar`.

---

## Block 2 — Security, Privacy & Hygiene Audit
1. **Personal paths and secrets:**
   - Search for hardcoded user paths (`/home/`, `/Users/`), tokens, passwords, API keys, or personal MAC/IP addresses across `shell/`, `scripts/`, `compositor/`, and `install.sh`.
2. **Safe external execution:**
   - In `scripts/kj-*`: verify `shell=False` (argument lists only; never `os.system` or `subprocess(..., shell=True)`), strict input validation (regex/whitelist), and atomic writes (`tempfile` + `os.replace`) for config files.
   - In QML: verify `Quickshell.execDetached` and `Process.command` pass literal argument arrays and never interpolate unsanitized input into a shell command.
3. **Language, hardcoding, and stray files:**
   - Verify all code comments, commit messages, and technical docs are in **English**.
   - Detect hardcoded hex colors outside `Theme.qml` (and documented exceptions like `KjSwitch` off-track / `WeatherIcon`), and hardcoded visible UI strings outside `Strings.qml`.
   - Check `git status` for stray temp files, `.bak`, `__pycache__`, or personal changes in `compositor/config.toml`.

---

## Block 3 — Visual Audit (`DESIGN.md`)
Verify directly against `DESIGN.md` and `shell/theme/Theme.qml`:

1. **Light and Dark Mode parity:**
   - Ensure all new controls use `Theme.*` tokens and maintain readable contrast in both themes.
   - Confirm **no `#181818` dark active blocks in Light Mode** (use `Theme.surfaceActive` or `Theme.accentSubtle` + `Theme.accentBorder`).
2. **Unified components and Bento rules:**
   - Confirm all switches use `KjSwitch` (or its aliases `CeramicSwitch` / `ToggleSwitch`) and never an ad-hoc custom switch.
   - Verify there are no duplicate borders or nested bordered boxes inside `BentoCard`.
   - Verify `1.5 px` Coral input focus (`TextField`), `3 px` Coral sidebar marker, and crisp short animation durations (`150–180 ms`, `Easing.OutCubic`) respecting `Theme.motionEnabled`.
3. **Popover smoothness:**
   - Confirm popover open/close animates only `opacity`, `scale`, and `Translate` (with `animBlurOpacityFloor`) with no layout jumps.

---

## Block 4 — Output Report & Runtime Validation
1. **Syntax and runtime checks:**
   - Verify Python syntax (`python3 -B -m py_compile ...`) and shell syntax (`bash -n install.sh`).
   - Verify Quickshell (`qs -c kj-shell`) starts and toggles between **Light Mode** and **Dark Mode** without new console warnings or errors (no missing properties or broken bindings).
2. **Mandatory report format:**
   Always present findings grouped into three exact sections, citing file and line for each item:
   - **Critical (blocks completion):** functional bugs, new Quickshell warnings, RAM/CPU leaks, security issues, or major `DESIGN.md` violations.
   - **Recommended improvement:** minor optimizations, refactors, or non-blocking visual polish.
   - **OK:** audited areas with no issues found.
