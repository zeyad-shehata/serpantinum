<div align="center">

![Serpantinum — Modified by Eng: Zeyad Shehata](assets/banner.svg)

<br/>

[![English](https://img.shields.io/badge/Lang-English-7aa2f7?style=for-the-badge)](README.md)
[![العربية](https://img.shields.io/badge/اللغة-العربية-bb9af7?style=for-the-badge)](README.ar.md)
[![Edition](https://img.shields.io/badge/Modified%20by-Eng%3A%20Zeyad%20Shehata-7dcfff?style=for-the-badge)](NOTICE.md)
[![Upstream](https://img.shields.io/badge/Based%20on-ilyamiro%2Fserpantinum-9ece6a?style=for-the-badge)](https://github.com/ilyamiro/serpantinum)

[![Ubuntu](https://img.shields.io/badge/Ubuntu-24.04%20%7C%2026.04%20LTS-E95420?style=flat-square&logo=ubuntu&logoColor=white)](#quick-install)
[![Arch](https://img.shields.io/badge/Arch%20Linux-Supported-1793D1?style=flat-square&logo=archlinux&logoColor=white)](#quick-install)
[![Fedora](https://img.shields.io/badge/Fedora-Supported-51A2DA?style=flat-square&logo=fedora&logoColor=white)](#quick-install)
[![Hyprland](https://img.shields.io/badge/Hyprland-0.50%2B-00d2ff?style=flat-square)](https://hyprland.org)
[![C++23](https://img.shields.io/badge/Plugins-C%2B%2B23%20Native-f7768e?style=flat-square)](#native-c23-hyprland-plugins)
[![License: AGPL v3](https://img.shields.io/badge/License-AGPL--3.0-blue.svg?style=flat-square)](LICENSE)

**The complete, turnkey Hyprland + Quickshell + Serpantinum Linux desktop experience — with native C++23 plugins, 2–10 Multi-Zone mouse-drag screen splitting, Ubuntu GNOME-style workflow, first-class Ubuntu LTS support, and bilingual English/Arabic UX.**

[Quick Install](#-quick-install) · [What's New](#-upstream-vs-eng-zeyad-shehata-edition) · [Snap Zones (2–10)](#-multi-zone-snap-210-simultaneous-apps) · [Keybindings](#️-keybindings-cheatsheet) · [Architecture](#️-architecture) · [CLI (`serp-ctl`)](#️-management-cli-serp-ctl) · [Uninstall](#-update--uninstall)

</div>

---

## ✨ Why This Edition?

Upstream **[ilyamiro/serpantinum](https://github.com/ilyamiro/serpantinum)** is an outstanding Wayland shell built with Quickshell & Qt6 — however, by design it ships as a standalone shell without Hyprland dotfiles, and does not natively target Ubuntu/Debian.

**Serpantinum — Modified by Eng: Zeyad Shehata** transforms it into a **complete, drop-in, daily-driver Linux workstation** that anyone can install in one command without breaking their existing desktop (GNOME/KDE stays 100% intact as a separate login session):

- **First-Class Ubuntu 24.04 / 26.04 LTS & Debian Support** (+ Arch Linux & Fedora) — automatically adds Quickshell PPA, installs Hyprland + `hyprland-dev` + Qt6/QML6 + PipeWire + OCR + PAM lockscreen + Wayland login session.
- **2 Custom Native C++23 Hyprland Plugins** compiled automatically against your exact Hyprland ABI:
  - `hypr-snapzones` (**v3.0.0**, ~2,000 LoC C++23): Zero-latency mouse-drag bridge, minimum-width-aware compositor placer, and live auto-reflow engine for **2 to 10+ simultaneous apps**.
  - `hypr-minimize` (**v1.0.0**): Intercepts native Wayland (`xdg_toplevel`) & XWayland titlebar minimize buttons (which Hyprland normally ignores) and routes them straight to `special:minimized`.
- **2 Custom Quickshell QML Modules**:
  - `snap-zones`: Windows FancyZones-class visual top drop-dock, full-screen grid overlay, `Super+Z` Hub, and `Super+Shift+Z` Auto-Tile.
  - `ubuntu-overview`: Instant `Super`-tap live windows overview + zero-race hold-and-release `Alt+Tab` / `Super+Tab` MRU visual app switcher.
- **100% Portable & Hardware Auto-Detected**: Works on Intel, AMD, NVIDIA, and Hybrid Optimus laptops (`detect-hardware.sh` auto-generates `gpu.conf` & `apps.conf` — zero hardcoded paths!).
- **Bilingual English + Arabic Native Support**: `Alt+Shift` / `Super+Space` keyboard switching, English + Arabic Tesseract OCR (`Super+O`), bilingual shortcuts popup (`Super+/`), and Arabic documentation.
- **Safe Backup & Rollback**: Automatically snapshots your existing configs into `~/.local/share/serpantinum-zeyad/backups/<timestamp>/` before touching a single file.

---

## 📊 Upstream vs. Eng: Zeyad Shehata Edition

| Feature | Upstream `ilyamiro/serpantinum` | **Serpantinum (Eng: Zeyad Shehata Edition)** |
| :--- | :---: | :---: |
| Serpantinum Shell (Bar, Dock, Audio, Gamma, Lock, Launcher) | ✅ | ✅ (Auto-installed & configured with Obsidian preset) |
| Arch & Fedora Support | ✅ | ✅ |
| **Ubuntu 24.04 / 26.04 LTS & Debian Native Installer** | ❌ | ✅ Full automated installer + PAM + Wayland session |
| **Complete Portable Hyprland Config & Window Rules** | ❌ (BYO dotfiles) | ✅ Ubuntu GNOME floating/tiling UX + safe `user.conf` |
| **2–10 Multi-Zone Mouse-Drag Screen Splitter** | ❌ | ✅ C++23 `hypr-snapzones` + Quickshell `snap-zones` |
| **Native Titlebar Minimize Button Support** | ❌ | ✅ C++23 `hypr-minimize` (Wayland + XWayland) |
| **Live Super-Tap Overview & Zero-Race Alt+Tab MRU** | ❌ | ✅ Quickshell `ubuntu-overview` + `switcher.conf` |
| **Hardware Auto-Detection (Intel / AMD / NVIDIA / Hybrid)** | ❌ | ✅ Auto-generates `gpu.conf`, `apps.conf` & `prime-run` |
| **Live Wallpaper → Hyprland Border Color Sync** | ❌ | ✅ `hypr-sync-colors` + `systemd --user` `.path` watcher |
| **Pro Terminal Suite (Kitty, Starship, Yazi, FZF, ble.sh)** | ❌ | ✅ Tokyo Night Obsidian + smooth cursor trail |
| **Bilingual EN + AR Keyboard, OCR & Shortcuts Guide** | ❌ | ✅ Ready out of the box |
| **Unified CLI (`serp-ctl`), Backup & One-Step Uninstall** | ❌ | ✅ `serp-ctl health / doctor / update / uninstall` |

---

## 🚀 Quick Install

### Option 1 — One-Line Install (Recommended)

Works on **Ubuntu 24.04/26.04 LTS**, **Debian**, **Arch / CachyOS / EndeavourOS**, and **Fedora**:

```bash
curl -fsSL https://raw.githubusercontent.com/zeyad-shehata/serpantinum/main/install.sh | bash
```

### Option 2 — Clone & Run Locally

```bash
git clone https://github.com/zeyad-shehata/serpantinum.git
cd serpantinum
chmod +x install.sh
./install.sh
```

### Installer Profiles & Flags

```bash
# Non-interactive full install (accept all defaults)
./install.sh --yes

# Minimal install (Hyprland + Serpantinum + Plugins + QML, skip terminal/fonts)
./install.sh --profile minimal

# Dotfiles-only (if packages & Serpantinum are already installed)
./install.sh --profile dotfiles

# Full install + safe Linux tuning (TCP BBR, swappiness=10, weekly NVMe TRIM)
./install.sh --optimize

# Preview what will happen without modifying anything
./install.sh --dry-run
```

> **Safe Dual-Session Design:** Installing this repo does **not** remove GNOME, KDE, or your current desktop. Simply log out, click the session gear icon on your login screen, and select **`Hyprland (Serpantinum)`**!

---

## 🧩 Multi-Zone Snap (2–10 Simultaneous Apps)

<div align="center">

![Multi-Zone Snap Layouts](assets/snap-zones-showcase.svg)

</div>

Divide any display into **2, 3, 3M (Focus+2), 4, 6, 8, 9, or 10** precision zones with uniform gaps, minimum-width protection, and automatic window reflow:

1. **Top-Bar Drop Dock**: Drag any window to the top edge of the screen and drop it onto any layout slot.
2. **Shift + Drag**: Hold `Shift` while dragging any window to show the full-screen zone overlay immediately.
3. **Scroll / Right-Click While Dragging**: Cycle seamlessly between 2 → 3 → 3M → 4 → 6 → 8 → 9 → 10 layouts mid-drag!
4. **Snap Zones Hub (`Super + Z`)**: Visual layout picker & "Always Grid" toggle.
5. **Instant Auto-Tile (`Super + Shift + Z`)**: Automatically arranges every open window on your workspace into the optimal grid!
6. **Direct Keyboard Snapping (`Super + Alt + 1..9, 0`)**: Teleport the active window straight into Zone 1..10.

---

## ⌨️ Keybindings Cheatsheet

Press **`Super + /`** or **`Super + F1`** anytime inside Hyprland to open the interactive bilingual cheatsheet modal!

<details open>
<summary><strong>▸ Core Apps & Navigation</strong></summary>

| Shortcut | Action |
| :--- | :--- |
| `Super` *(tap)* | Live Open Windows Overview (`ubuntu-overview`) |
| `Alt + Tab` / `Super + Tab` | Quick flip to previous app \| Hold & release for MRU visual switcher |
| `Super + A` / `Super + D` | Application Launcher |
| `Super + U` | Quick File Search |
| `Ctrl + Alt + T` / `Super + Enter` | Kitty GPU Terminal |
| `Super + E` | File Manager (auto-detected) \| `Super + Shift + E` = Ski |
| `Super + B` | Web Browser (auto-detected) |
| `Super + Shift + C` | Code Editor (auto-detected) |
| `Super + Shift + M` | System Monitor (`btop`) |
| `Super + /` or `Super + F1` | Open Interactive Shortcuts Guide |

</details>

<details open>
<summary><strong>▸ Ubuntu-Style Windows & Multi-Zone Snap</strong></summary>

| Shortcut | Action |
| :--- | :--- |
| `Super + Q` / `Alt + F4` | Close active window (`+Shift` = force kill) |
| `Super + Up` / `Super + F` / `Alt + F10` | Toggle Maximize (`Super + Alt + F` = true fullscreen) |
| `Super + Down` | Smart cascade: Unmaximize → Restore Centered → Minimize |
| `Super + Left` / `Super + Right` | Snap window to Left / Right half |
| `Super + Z` | Open Snap Zones Hub (2..10 layouts) |
| `Super + Shift + Z` | Auto-Tile all open apps on current workspace |
| `Super + Ctrl + Z` | Cycle active Snap Zone layout |
| `Super + Alt + 1..9, 0` | Snap active window directly into Zone 1..10 |
| `Super + H` / `Super + -` | Minimize window (titlebar minimize button also works!) |
| `Super + Shift + H` | Restore most recent minimized window to current workspace |
| `Super + Ctrl + Shift + H` | Restore all minimized windows |
| `Super + \`` / `Super + Shift + -` | Toggle minimized windows tray |
| `Super + Shift + F` | Toggle Floating / Tiling mode |
| `Super + Drag LMB / RMB` | Smoothly move / resize any window |

</details>

<details>
<summary><strong>▸ Serpantinum Panels, Capture, OCR & Power</strong></summary>

| Shortcut | Action |
| :--- | :--- |
| `Print` / `Shift + Print` | Screenshot overlay / Annotate with Satty |
| `Super + Print` | Fullscreen screenshot (`+Shift` = edit) |
| `Ctrl + Alt + Shift + R` | Start / Stop screen recording (`wf-recorder`) |
| `Super + O` | **OCR Text Extractor** (English + Arabic!) |
| `Super + Shift + X` | QR Code scanner from screen |
| `Super + Shift + P` | Color Picker (hex / rgb / hsl) |
| `Super + C` / `Super + Shift + V` | Clipboard History |
| `Super + W` | Wallpaper Picker (auto-syncs window borders!) |
| `Super + M / V / N / S` | Music / Volume / Network / Calendar panels |
| `Super + Shift + K` | Notification Center |
| `Super + Shift + N` | Night Light (`serpantinum-gamma`) toggle |
| `Super + ,` | Serpantinum Settings |
| `Super + R` / `Super + Esc` | Reload Serpantinum / Close active panel |
| `Super + L` / `Ctrl + Alt + L` | Lock Screen (`Super + Shift + L` = Suspend) |
| `Super + Shift + G` | Cycle Power Profile (Power Saver / Balanced / Performance) |
| `Alt + Shift` / `Super + Space` | Switch Keyboard Language (English ↔ Arabic) |
| `Ctrl + Alt + ← / →` | Previous / Next workspace (also 3-finger touchpad swipe) |

</details>

---

## 🏗️ Architecture

<div align="center">

![Serpantinum Architecture](assets/architecture.svg)

</div>

### Native C++23 Hyprland Plugins
Both plugins live in [`plugins/`](plugins/) with a standalone [`Makefile`](plugins/Makefile):
- **[`plugins/hypr-snapzones`](plugins/hypr-snapzones/README.md)**: Compiles into `~/.local/lib/hyprland/libhypr-snapzones.so`
- **[`plugins/hypr-minimize`](plugins/hypr-minimize/README.md)**: Compiles into `~/.local/lib/hyprland/libhypr-minimize.so`

Whenever your distro upgrades Hyprland to a new ABI, simply run:
```bash
serp-ctl rebuild-plugins
```

### Safe Customization (`user.conf`)
All personal overrides (custom monitor resolutions, extra keybinds, different `kb_layout`, startup apps) belong in **`~/.config/hypr/user.conf`**, which is sourced at the end of `hyprland.conf` and **never overwritten** by updates.

---

## 🛠️ Management CLI (`serp-ctl`)

| Command | Description |
| :--- | :--- |
| `serp-ctl health` | Full system, GPU, Hyprland, plugin, Quickshell & kernel health dashboard (alias: `health`) |
| `serp-ctl keys` | Open bilingual English/Arabic shortcuts cheatsheet (alias: `keys`) |
| `serp-ctl doctor` | Verify binaries, configs, QML modules & compiled plugins |
| `serp-ctl update` | Pull latest repo, update upstream Serpantinum, rebuild plugins & live-reload |
| `serp-ctl rebuild-plugins` | Recompile `hypr-minimize` & `hypr-snapzones` for your current Hyprland version |
| `serp-ctl detect-hardware` | Re-detect Intel/AMD/NVIDIA GPUs & installed browser/editor/files |
| `serp-ctl sync-colors` | Force-sync Hyprland window borders with current Serpantinum Matugen palette |
| `serp-ctl reload` | Live-reload Hyprland, Serpantinum, Overview & Snap Zones daemons |
| `serp-ctl backups` | List all automatic timestamped config backups |
| `serp-ctl uninstall` | Cleanly remove edition files and optionally restore your backup |

---

## 🔄 Update & Uninstall

### Update Everything
```bash
serp-ctl update
# or from the cloned directory:
./update.sh
```

### Clean Uninstall (with Backup Restore)
```bash
serp-ctl uninstall
# or from the cloned directory:
./uninstall.sh
```

---

## ❓ Troubleshooting

<details>
<summary><strong>Plugins say "Version mismatch" after a Hyprland system update</strong></summary>

Hyprland plugins are ABI-locked to the exact Hyprland build. Just recompile them in 5 seconds:
```bash
serp-ctl rebuild-plugins
```
</details>

<details>
<summary><strong>Hybrid Intel/AMD + NVIDIA laptop — how do I run a game or app on the NVIDIA GPU?</strong></summary>

The compositor runs smoothly on your iGPU for max battery & 144Hz fluidity. Launch any GPU-heavy app on NVIDIA with:
```bash
prime-run <command>
```
</details>

<details>
<summary><strong>I want to change my keyboard layout from English + Arabic</strong></summary>

Add this to `~/.config/hypr/user.conf`:
```ini
input {
    kb_layout = us
}
```
</details>

---

## 🙏 Credits & License

- **Original Upstream Project:** [ilyamiro/serpantinum](https://github.com/ilyamiro/serpantinum) — huge thanks to **ilyamiro** for creating the Serpantinum Wayland shell.
- **Edition Author & Engineering:** **Eng: Zeyad Shehata** (`@zeyad-shehata`) — Ubuntu/multi-distro ecosystem, native C++23 plugins (`hypr-snapzones` & `hypr-minimize`), Quickshell `snap-zones` & `ubuntu-overview` modules, hardware auto-detection, live color sync, CLI suite, and bilingual UX.
- **License:** Distributed under the **GNU Affero General Public License v3.0 (AGPL-3.0)** — see [LICENSE](LICENSE) and [NOTICE.md](NOTICE.md).

<div align="center">
<br/>
<sub>Crafted with precision by <strong>Eng: Zeyad Shehata</strong> · Star ⭐ this repo if it upgraded your Linux setup!</sub>
</div>
