# Changelog

All notable changes to **Serpantinum (Modified by Eng: Zeyad Shehata)** are documented here.

## [3.0.0] — 2026-12-11
### Added
- **Universal Multi-Distro Installer (`install.sh`)**: Supports one-line `curl | bash` or local clone installation across Ubuntu 24.04/26.04 LTS, Debian, Arch Linux (CachyOS/EndeavourOS), and Fedora — with automatic timestamped config backups and clean `uninstall.sh` rollback.
- **Native C++23 Hyprland Plugin — `hypr-snapzones` v3.0.0**: Zero-latency mouse-drag bridge, minimum-width-aware compositor placement, and automatic window reflow across 8 layouts (2, 3, 3M Focus+2, 4, 6, 8, 9, and 10 partitions).
- **Native C++23 Hyprland Plugin — `hypr-minimize` v1.0.0**: Routes native Wayland (`xdg_toplevel`) and XWayland titlebar minimize button clicks straight to `special:minimized`.
- **Quickshell Module — `snap-zones`**: Visual top-bar drop dock + full-screen grid overlay + `Super+Z` Control Hub + `Super+Shift+Z` auto-tile + `Super+Alt+1..0` direct zone snapping.
- **Quickshell Module — `ubuntu-overview`**: Instant `Super`-tap live windows overview + zero-race hold-and-release `Alt+Tab` / `Super+Tab` MRU visual app switcher via `switcher.conf`.
- **Ubuntu GNOME-Style Window Management (`hypr-ubuntu-snap`)**: Smart `Super+Left/Right/Up/Down` snapping with unmaximize → restore centered → minimize cascade and direct workspace restore (`Super+Shift+H`).
- **Hardware & App Auto-Detector (`scripts/detect-hardware.sh`)**: Automatically detects Intel, AMD, NVIDIA, or Hybrid Optimus GPUs plus installed browsers/editors/file managers to generate portable `gpu.conf` and `apps.conf`.
- **Live Color Sync (`hypr-sync-colors` + `systemd --user`)**: Automatically syncs Hyprland active/inactive borders with Serpantinum's dynamic Matugen palette.
- **Unified Management CLI (`serp-ctl`)**: `health`, `keys`, `update`, `rebuild-plugins`, `detect-hardware`, `sync-colors`, `reload`, `doctor`, `backups`, and `uninstall`.
- **Bilingual English + Arabic Experience**: Out-of-the-box `us,ara` layout switching (`Alt+Shift` / `Super+Space`), English + Arabic Tesseract OCR (`Super+O`), bilingual `serp-shortcuts` cheatsheet, and full `README.ar.md`.
- **Pro Developer Terminal Suite**: Kitty (Tokyo Night Obsidian + smooth cursor trail), Starship, Fastfetch, btop, Cava, Yazi, FZF+fd+bat, Zoxide, and ble.sh.
