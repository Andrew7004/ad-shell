# kj-shell

Minimal **Ceramic Coral** desktop shell built on **Umbriel** and **Quickshell** for a clean Arch Linux setup.

## Requirements
- Clean Arch Linux installation with `pacman` and `sudo` (official repositories).
- Optional for GPU screen recording (`--with-recorder`): AUR helper (`paru` or `yay`) for `gpu-screen-recorder`.

## Installation
```bash
./install.sh --dry-run                       # Preview actions without modifying the system
./install.sh                                 # Core desktop (Umbriel, Quickshell, Network, BT, PipeWire, greetd)
./install.sh --with-kitty                    # Include optional kitty terminal config
./install.sh --with-archives --with-recorder # Optional: 7zip/unrar and screen recorder
```
## Services & Recovery
- Enables `NetworkManager.service`, `bluetooth.service`, user `pipewire`/`wireplumber`, and optionally `greetd.service` (prompts before enabling).
- **TTY recovery** (`Ctrl+Alt+F2`): `sudo systemctl disable --now greetd.service`

> **AI Disclaimer:** This project was created and refined with the assistance of AI tools. Review the scripts and configuration files before running them on your system.
