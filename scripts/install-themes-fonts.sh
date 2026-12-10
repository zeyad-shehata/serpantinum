#!/usr/bin/env bash
# ==============================================================================
# install-themes-fonts.sh — Nerd Fonts, Bibata Cursor, Starship, ble.sh & AR OCR
# Serpantinum — Modified by Eng: Zeyad Shehata
# ==============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
source "$SCRIPT_DIR/lib.sh"

mkdir -p "$HOME/.local/share/fonts" "$HOME/.local/share/icons" "$HOME/.local/bin"

# 1. JetBrainsMono Nerd Font
if ! fc-list 2>/dev/null | grep -qi "JetBrainsMono Nerd Font"; then
    log_step "Installing JetBrainsMono Nerd Font..."
    TMP_FONT="$(mktemp -d)"
    if curl -fsSL "https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.zip" -o "$TMP_FONT/JetBrainsMono.zip"; then
        unzip -oq "$TMP_FONT/JetBrainsMono.zip" -d "$HOME/.local/share/fonts/JetBrainsMonoNerdFont"
        fc-cache -f "$HOME/.local/share/fonts" >/dev/null 2>&1 || true
        log_ok "JetBrainsMono Nerd Font installed"
    else
        log_warn "Could not download JetBrainsMono Nerd Font; continuing."
    fi
    rm -rf "$TMP_FONT"
else
    log_ok "JetBrainsMono Nerd Font already installed"
fi

# 2. Bibata-Modern-Classic Cursor
if [[ ! -d "$HOME/.local/share/icons/Bibata-Modern-Classic" && ! -d "/usr/share/icons/Bibata-Modern-Classic" ]]; then
    log_step "Installing Bibata-Modern-Classic cursor theme..."
    TMP_CUR="$(mktemp -d)"
    if curl -fsSL "https://github.com/ful1e5/Bibata_Cursor/releases/latest/download/Bibata-Modern-Classic.tar.xz" -o "$TMP_CUR/bibata.tar.xz"; then
        tar -xf "$TMP_CUR/bibata.tar.xz" -C "$HOME/.local/share/icons"
        log_ok "Bibata-Modern-Classic cursor installed"
    else
        log_warn "Could not download Bibata cursor; continuing."
    fi
    rm -rf "$TMP_CUR"
else
    log_ok "Bibata-Modern-Classic cursor already installed"
fi

# 3. Starship prompt (if not provided by distro package)
if ! command -v starship >/dev/null 2>&1; then
    log_step "Installing Starship prompt into ~/.local/bin..."
    curl -fsSL https://starship.rs/install.sh | sh -s -- -y -b "$HOME/.local/bin" >/dev/null 2>&1 \
        && log_ok "Starship installed" \
        || log_warn "Starship install skipped"
else
    log_ok "Starship already installed"
fi

# 4. Arabic + English OCR traineddata for Serpantinum OCR (Super + O)
TESS_DIR="$HOME/.local/share/serpantinum/tessdata"
mkdir -p "$TESS_DIR"
for lang in eng ara; do
    if [[ ! -f "$TESS_DIR/${lang}.traineddata" ]]; then
        if [[ -f "/usr/share/tesseract-ocr/5/tessdata/${lang}.traineddata" ]]; then
            cp "/usr/share/tesseract-ocr/5/tessdata/${lang}.traineddata" "$TESS_DIR/"
            log_ok "Linked system OCR model: ${lang}"
        elif [[ -f "/usr/share/tessdata/${lang}.traineddata" ]]; then
            cp "/usr/share/tessdata/${lang}.traineddata" "$TESS_DIR/"
            log_ok "Linked system OCR model: ${lang}"
        else
            curl -fsSL "https://github.com/tesseract-ocr/tessdata_fast/raw/main/${lang}.traineddata" \
                -o "$TESS_DIR/${lang}.traineddata" 2>/dev/null \
                && log_ok "Downloaded OCR model: ${lang}" \
                || log_warn "Could not fetch OCR model: ${lang}"
        fi
    fi
done

# 5. Optional ble.sh (fish-like Bash live syntax highlighting & autosuggestions)
if [[ ! -f "$HOME/.local/share/blesh/ble.sh" ]] && command -v make >/dev/null 2>&1; then
    log_step "Installing ble.sh (live Bash autosuggestions & syntax highlighting)..."
    TMP_BLE="$(mktemp -d)"
    if git clone --recursive --depth 1 --shallow-submodules https://github.com/akinomyoga/ble.sh.git "$TMP_BLE/ble.sh" >/dev/null 2>&1; then
        make -C "$TMP_BLE/ble.sh" install PREFIX="$HOME/.local" >/dev/null 2>&1 \
            && log_ok "ble.sh installed" \
            || log_warn "ble.sh build skipped"
    fi
    rm -rf "$TMP_BLE"
fi
