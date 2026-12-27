# AGENTS.md — kj-shell

## Repository Context
- **kj-shell** is a minimalist Wayland desktop shell built with **Quickshell** (QML/Qt6) and **Umbriel** for Arch Linux, backed by stdlib-only Python helpers (`scripts/kj-*`).
- Visual aesthetic: **Ceramic Coral** (100% neutral monochrome with zero blue tint + surgical Coral accent), UI strings centralized in `shell/i18n/Strings.qml`, and tokens in `shell/theme/Theme.qml`.

## Mandatory References
1. **Visual design:** every visual or interaction change must follow [`DESIGN.md`](DESIGN.md).
2. **Pre-completion audit:** every new feature, refactor, or pre-commit change must pass [`.agent/skills/kj-audit/SKILL.md`](.agent/skills/kj-audit/SKILL.md) before completion.

## Permanent Engineering Rules
- **Minimal RAM and CPU first:**
  - Prefer event-driven sources (persistent streaming `Process`, D-Bus, IPC, Qt signals) over `Timer` polling. No `Timer` may remain running at idle without a real need.
  - Every `Process` triggered by UI or events must have a concurrency guard (`if (proc.running) return;`) or controlled cancellation/backoff.
  - Heavy windows, popovers, and tabs (`SettingsWindow`, `FilesWindow`, `AppLauncher`, `ControlCenterPopover`, etc.) must be mounted under a `Loader` with `active: false` at rest.
  - Never use `Behavior on implicitHeight` (or height animations) during the initial open of a `PanelWindow` (prevents Wayland geometry jumps and costly re-layouts).
- **Selective blur:**
  - Compositor blur (`compositor/config.toml`) is reserved **exclusively** for popovers and overlays (`^kj-(launcher|popover|osd|notifications|auth|switcher)$`).
  - Standard windows (`SettingsWindow`, `FilesWindow`) and the top bar (`kj-bar`) are always solid (`blur = false`).
- **Hygiene, security, and language:**
  - All code comments, commit messages, and technical documentation must be written in **English** (only user-facing UI strings in `shell/i18n/Strings.qml` are localized).
  - Zero hardcoded colors (use `Theme.*`), zero hardcoded visible UI strings (use `Strings.*`), zero personal paths (`/home/<user>/...`), zero credentials/secrets in the repo, and zero unnecessary external dependencies.
  - In Python (`scripts/kj-*`): stdlib only, `shell=False` always, atomic writes (`tempfile` + `os.replace`), and strict input validation.
- **Scoped verification:**
  - Keep changes minimal and strictly focused on the request.
  - Verify zero new Quickshell warnings in both **Light Mode** and **Dark Mode** before closing.
  - Always ask for explicit user confirmation before running `git push`.
