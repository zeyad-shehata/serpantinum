# ==============================================================================
# Serpantinum Pro Terminal Setup (Modified by Eng: Zeyad Shehata)
# Source this file from ~/.bashrc:
#   [ -f "$HOME/.config/serpantinum/bashrc-serpantinum.sh" ] && source "$HOME/.config/serpantinum/bashrc-serpantinum.sh"
# ==============================================================================

# Ensure ~/.local/bin is in PATH
case ":$PATH:" in
  *":$HOME/.local/bin:"*) ;;
  *) export PATH="$HOME/.local/bin:$PATH" ;;
esac

# Load ble.sh (fish-like syntax highlighting & autosuggestions) if installed
_SERP_BLE_LOADED=0
if [[ $- == *i* ]] && [[ -z "${BLE_VERSION:-}" ]] && [[ -f "$HOME/.local/share/blesh/ble.sh" ]]; then
  source "$HOME/.local/share/blesh/ble.sh" --noattach
  _SERP_BLE_LOADED=1
fi

# Modern CLI replacements (only activate when installed)
if command -v eza >/dev/null 2>&1; then
  alias ls='eza --icons=auto --group-directories-first'
  alias ll='eza -la --icons=auto --group-directories-first --git'
  alias lt='eza --tree --level=2 --icons=auto'
fi

if command -v bat >/dev/null 2>&1; then
  alias cat='bat --paging=never'
elif command -v batcat >/dev/null 2>&1; then
  alias bat='batcat'
  alias cat='batcat --paging=never'
fi

if command -v btop >/dev/null 2>&1; then
  alias sys='btop'
  alias top='btop'
fi

if command -v fastfetch >/dev/null 2>&1; then
  alias fetch='fastfetch'
fi

if command -v lazygit >/dev/null 2>&1; then
  alias lg='lazygit'
fi

# Yazi modern terminal file manager (press q to cd into last visited dir)
if command -v yazi >/dev/null 2>&1; then
  function y() {
    local tmp cwd
    tmp="$(mktemp -t "yazi-cwd.XXXXXX")"
    yazi "$@" --cwd-file="$tmp"
    IFS= read -r -d '' cwd < "$tmp"
    [ -n "$cwd" ] && [ "$cwd" != "$PWD" ] && builtin cd -- "$cwd"
    rm -f -- "$tmp"
  }
fi

# FZF with Tokyo Night palette + fd backend + live bat file preview (Ctrl+R / Ctrl+T / Alt+C)
if command -v fzf >/dev/null 2>&1; then
  export FZF_DEFAULT_OPTS="--color=bg+:#283457,bg:#1a1b26,spinner:#7dcfff,hl:#7aa2f7,fg:#c0caf5,header:#565f89,info:#bb9af7,pointer:#7dcfff,marker:#9ece6a,fg+:#c0caf5,prompt:#7aa2f7,hl+:#7dcfff,border:#292e42 --height=50% --layout=reverse --border=rounded"
  if command -v fd >/dev/null 2>&1; then
    export FZF_DEFAULT_COMMAND='fd --type f --strip-cwd-prefix --hidden --follow --exclude .git'
    export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
    export FZF_ALT_C_COMMAND='fd --type d --strip-cwd-prefix --hidden --follow --exclude .git'
  elif command -v fdfind >/dev/null 2>&1; then
    alias fd='fdfind'
    export FZF_DEFAULT_COMMAND='fdfind --type f --strip-cwd-prefix --hidden --follow --exclude .git'
    export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
    export FZF_ALT_C_COMMAND='fdfind --type d --strip-cwd-prefix --hidden --follow --exclude .git'
  fi
  if command -v bat >/dev/null 2>&1; then
    export FZF_CTRL_T_OPTS="--preview 'bat --color=always --style=numbers --line-range=:150 {}' --preview-window=right:55%:wrap"
  fi
  eval "$(fzf --bash 2>/dev/null || true)"
fi

# Zoxide smart cd (use: z <dir>)
if command -v zoxide >/dev/null 2>&1; then
  eval "$(zoxide init bash)"
fi

# Starship minimal Tokyo Night prompt
if command -v starship >/dev/null 2>&1; then
  eval "$(starship init bash)"
fi

# Serpantinum Edition shortcuts & utilities
alias keys='serp-shortcuts'
alias shortcuts='serp-shortcuts'
alias health='serp-health'
alias syscheck='serp-health'
alias perf='serp-power power-set performance'
alias balanced='serp-power power-set balanced'
alias saver='serp-power power-set power-saver'
command -v nvidia-smi >/dev/null 2>&1 && alias gpu='nvidia-smi'

# Attach ble.sh on initial interactive startup
if [[ "${_SERP_BLE_LOADED:-0}" -eq 1 ]] && [[ -n "${BLE_VERSION:-}" ]]; then
  ble-attach
fi
unset _SERP_BLE_LOADED
