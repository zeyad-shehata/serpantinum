#!/usr/bin/env bash
# ==============================================================================
# uninstall.sh — Clean Uninstaller & Backup Restorer
# Serpantinum — Modified by Eng: Zeyad Shehata
# ==============================================================================
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib.sh
source "$REPO_ROOT/scripts/lib.sh"

print_banner
log_warn "This will remove Serpantinum Edition dotfiles, Quickshell modules, scripts & C++ plugins."
log_info "System packages (Hyprland, Quickshell, etc.) and your GNOME/other DE will NOT be uninstalled."
echo ""

if [[ -t 0 ]]; then
    read -r -p "Continue with uninstall? [y/N] " ans
    [[ "${ans:-N}" =~ ^[Yy]$ ]] || { echo "Cancelled."; exit 0; }
fi

log_step "Stopping user daemons & disabling color-sync watcher..."
pkill -f "quickshell -c snap-zones" >/dev/null 2>&1 || true
pkill -f "quickshell -c ubuntu-overview" >/dev/null 2>&1 || true
systemctl --user disable --now hypr-sync-colors.path >/dev/null 2>&1 || true
rm -f "$HOME/.config/systemd/user/hypr-sync-colors.path" \
      "$HOME/.config/systemd/user/hypr-sync-colors.service"
systemctl --user daemon-reload >/dev/null 2>&1 || true

log_step "Removing installed scripts & compiled plugins..."
for b in hypr-ubuntu-snap hypr-snap-zones hypr-ubuntu-overview hypr-sync-colors \
         serp-health serp-shortcuts serp-power serp-polkit-start serp-ctl prime-run; do
    rm -f "$HOME/.local/bin/$b"
done
rm -f "$HOME/.local/lib/hyprland/libhypr-minimize.so" \
      "$HOME/.local/lib/hyprland/libhypr-snapzones.so"
rm -rf "$HOME/.config/quickshell/snap-zones" \
       "$HOME/.config/quickshell/ubuntu-overview"

# Remove bashrc source block cleanly
if [[ -f "$HOME/.bashrc" ]]; then
    sed -i '/# >>> SERPANTINUM ZEYAD EDITION >>>/,/# <<< SERPANTINUM ZEYAD EDITION <<</d' "$HOME/.bashrc"
fi

# Offer backup restore if backups exist
if [[ -d "$SERP_BACKUP_ROOT" ]]; then
    LATEST_BK="$(ls -1dt "$SERP_BACKUP_ROOT"/* 2>/dev/null | head -n 1 || true)"
    if [[ -n "$LATEST_BK" && -t 0 ]]; then
        echo ""
        log_info "Latest config backup found: $LATEST_BK"
        read -r -p "Restore your previous configs from this backup? [Y/n] " rest
        case "${rest:-Y}" in
            [Yy]*|"")
                cp -a "$LATEST_BK"/. "$HOME/"
                log_ok "Restored previous configs from $LATEST_BK"
                ;;
        esac
    fi
fi

log_ok "Uninstall complete!"
