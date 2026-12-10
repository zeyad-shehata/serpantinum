#!/usr/bin/env bash
# ==============================================================================
# update.sh — Seamless Updater for Serpantinum (Modified by Eng: Zeyad Shehata)
# Pulls latest changes, updates upstream Serpantinum, rebuilds C++ plugins,
# preserves ~/.config/hypr/user.conf, and reloads your active desktop!
# ==============================================================================
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib.sh
source "$REPO_ROOT/scripts/lib.sh"

print_banner
log_step "Updating Serpantinum (Modified by Eng: Zeyad Shehata)..."

if [[ -d "$REPO_ROOT/.git" ]]; then
    log_step "Pulling latest updates from Git repository..."
    git -C "$REPO_ROOT" pull --ff-only || log_warn "Git pull skipped (local modifications or offline)."
fi

if command -v serpantinum >/dev/null 2>&1; then
    log_step "Checking upstream Serpantinum Shell updates..."
    serpantinum update || log_warn "Upstream serpantinum update skipped."
fi

log_step "Refreshing dotfiles, scripts, QML modules & rebuilding native C++ plugins..."
bash "$REPO_ROOT/install.sh" --yes --skip-deps --skip-serpantinum --skip-themes

if [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
    log_step "Reloading active Hyprland + Quickshell session..."
    "$HOME/.local/bin/serp-ctl" reload || true
fi

log_ok "Update complete! Your ~/.config/hypr/user.conf was preserved."
