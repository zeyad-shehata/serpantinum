# hypr-snapzones

Native C++23 Hyprland plugin — **Modified by Eng: Zeyad Shehata**

## What it does
Provides the zero-latency compositor-level engine behind Serpantinum's **Multi-Zone Screen Splitter (2..10+ partitions)**:
- Native mouse-drag detection & IPC bridge to the Quickshell `snap-zones` overlay
- Minimum-width-aware compositor placement (prevents Electron/Qt/GTK apps from breaking adjacent grid slots)
- Live auto-reflow when snapped windows close, detach, or minimize
- Custom dispatchers: `snapzone:place`, `snapzone:snap`, `snapzone:unlock`, `snapzone:detach`
- Supports 8 built-in layouts: `2`, `3`, `3m` (Focus+2), `4` (2×2), `6` (3×2), `8` (4×2), `9` (3×3), `10` (5×2)

## Build & Install
```bash
cd ..
make install
```
