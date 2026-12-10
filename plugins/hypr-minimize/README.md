# hypr-minimize

Native C++23 Hyprland plugin — **Modified by Eng: Zeyad Shehata**

## What it does
By default, Hyprland ignores Wayland `xdg_toplevel` and XWayland titlebar minimize button clicks.
`hypr-minimize` hooks both Wayland and XWayland window state change signals and seamlessly routes native minimize button clicks to `special:minimized`, integrating with `Super + Shift + H` (`hypr-ubuntu-snap restore`) and the Ubuntu Overview switcher.

## Build & Install
```bash
cd ..
make install
```
