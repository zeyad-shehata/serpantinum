# Attribution & Modification Notice

This repository (**Serpantinum — Modified by Eng: Zeyad Shehata**) builds upon and integrates with the open-source **Serpantinum** Wayland desktop shell created by **ilyamiro**:

- **Original Upstream Project:** [ilyamiro/serpantinum](https://github.com/ilyamiro/serpantinum)
- **Original Website:** [serpantinum.dev](https://serpantinum.dev)
- **License:** GNU Affero General Public License v3.0 (AGPL-3.0) — see [LICENSE](LICENSE)

## Additions & Modifications by Eng: Zeyad Shehata

While upstream Serpantinum focuses on providing the standalone Quickshell desktop shell (officially supporting Arch, Fedora, Void, Gentoo, and NixOS without compositor dotfiles), this edition adds a complete, turnkey Ubuntu/Linux desktop ecosystem on top of it:

1. **First-Class Ubuntu 24.04 / 26.04 LTS & Debian Installer** (`scripts/install-deps-ubuntu.sh`) alongside Arch & Fedora installers, keeping GNOME / existing sessions untouched.
2. **Native C++23 Hyprland Plugins** (`plugins/hypr-snapzones` v3.0.0 and `plugins/hypr-minimize` v1.0.0) with automated ABI-matched compilation.
3. **Custom Quickshell QML Modules** (`quickshell/snap-zones` for 2–10 partition drag-and-drop snapping, and `quickshell/ubuntu-overview` for instant GNOME-style live windows overview + zero-race Alt+Tab / Super+Tab MRU switcher).
4. **Hardware-Agnostic Auto-Configuration** (`scripts/detect-hardware.sh`) supporting Intel, AMD, NVIDIA, and Hybrid Optimus laptops automatically.
5. **Live Wallpaper-to-Border Color Synchronization** (`bin/hypr-sync-colors` + systemd user `.path` unit).
6. **Unified Management CLI & Bilingual Support** (`serp-ctl`, `serp-health`, `serp-shortcuts` EN/AR, `serp-power`, Arabic+English keyboard & OCR).
7. **Complete Pro Terminal & Desktop Suite** (Kitty, Starship, Fastfetch, btop, Cava, Yazi, FZF, Zoxide, ble.sh, GTK3/4, Qt5/6).
