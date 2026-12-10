#!/usr/bin/env bash
# ==============================================================================
# optimize-linux.sh — Optional Safe Linux Kernel, NVMe & Network Tuning
# Serpantinum — Modified by Eng: Zeyad Shehata
# Applies: TCP BBR congestion control, low swappiness (10), weekly TRIM, journal cap
# ==============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
source "$SCRIPT_DIR/lib.sh"

log_step "Applying safe Linux performance optimizations (TCP BBR, swappiness=10, TRIM)..."

run_sudo tee /etc/sysctl.d/99-serpantinum-tuning.conf >/dev/null <<'EOF'
# Serpantinum Linux Performance Tuning (Eng: Zeyad Shehata Edition)
vm.swappiness = 10
vm.vfs_cache_pressure = 50
net.core.default_qdisc = fq
net.ipv4.tcp_congestion_control = bbr
EOF

run_sudo sysctl --system >/dev/null 2>&1 || true
run_sudo systemctl enable --now fstrim.timer >/dev/null 2>&1 || true
run_sudo journalctl --vacuum-size=100M >/dev/null 2>&1 || true

log_ok "Applied TCP BBR ($(sysctl -n net.ipv4.tcp_congestion_control 2>/dev/null || echo N/A)), swappiness=$(sysctl -n vm.swappiness 2>/dev/null || echo N/A), fstrim.timer enabled"
