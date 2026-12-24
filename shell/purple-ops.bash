# Purple Ops shell layer (bash and zsh).
# Source this from ~/.bashrc / ~/.zshrc; bootstrap.sh maintains the block.

if command -v nvim >/dev/null 2>&1; then
    export EDITOR="${EDITOR:-nvim}"
    export VISUAL="${VISUAL:-nvim}"
fi
export PAGER="${PAGER:-less -R}"
if command -v col >/dev/null 2>&1 && command -v bat >/dev/null 2>&1; then
    export MANPAGER="sh -c 'col -bx | bat --language=man --plain'"
else
    export MANPAGER="${MANPAGER:-less -R}"
fi

# Ubuntu/Debian ship fd as fdfind.
if command -v fd >/dev/null 2>&1; then
    _ops_fd=fd
elif command -v fdfind >/dev/null 2>&1; then
    _ops_fd=fdfind
else
    _ops_fd=
fi

if [[ -n $_ops_fd ]]; then
    FZF_DEFAULT_COMMAND="$_ops_fd --type f --hidden --follow --exclude .git"
    FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
    FZF_ALT_C_COMMAND="$_ops_fd --type d --hidden --follow --exclude .git"
    export FZF_DEFAULT_COMMAND FZF_CTRL_T_COMMAND FZF_ALT_C_COMMAND
fi
unset _ops_fd

export FZF_DEFAULT_OPTS="
  --height=70%
  --layout=reverse
  --border=rounded
  --info=inline
  --prompt=' SEARCH  '
  --pointer='◆'
  --marker='●'
  --color=bg+:#251a3d,bg:#0b0812,spinner:#c099ff,hl:#ff5c8a
  --color=fg:#b5a8d5,header:#61e2ff,info:#786e91,pointer:#a277ff
  --color=marker:#6ee7b7,fg+:#e8e3f3,prompt:#c099ff,hl+:#ff5c8a
"

# fzf is only wired here when ble.sh will not own the bindings (ble.sh's
# init.sh imports fzf itself). Fall back to the distro example script when
# fzf is too old for --bash/--zsh.
_ops_fzf_init() {
    local mode="$1" init fallback
    if [[ $mode == bash ]]; then
        fallback=/usr/share/doc/fzf/examples/key-bindings.bash
    else
        fallback=/usr/share/doc/fzf/examples/key-bindings.zsh
    fi
    init=$(fzf "--$mode" 2>/dev/null || true)
    if [[ -n $init ]]; then
        eval "$init"
    elif [[ -r $fallback ]]; then
        # shellcheck disable=SC1090
        source "$fallback"
    fi
}

if [[ -n ${BASH_VERSION-} ]]; then
    command -v zoxide >/dev/null 2>&1 && eval "$(zoxide init bash)"
    if [[ -z ${BLE_VERSION-} && ! -f $HOME/.local/share/blesh/ble.sh ]] && command -v fzf >/dev/null 2>&1; then
        _ops_fzf_init bash
    fi
elif [[ -n ${ZSH_VERSION-} ]]; then
    command -v zoxide >/dev/null 2>&1 && eval "$(zoxide init zsh)"
    if command -v fzf >/dev/null 2>&1; then
        _ops_fzf_init zsh
    fi
fi
unset -f _ops_fzf_init 2>/dev/null || true

# Arabic-friendly terminal (VTE BiDi). Kitty/tmux cannot reorder mixed
# Arabic + English text; Ptyxis handles it correctly.
arabic-term() {
    command -v ptyxis >/dev/null 2>&1 || { echo 'ptyxis is not installed' >&2; return 127; }
    ptyxis --new-window -T "عربي" -d "$PWD" &>/dev/null &
}

function y() {
    command -v yazi >/dev/null 2>&1 || { echo 'yazi is not installed' >&2; return 127; }
    local tmp cwd="" rc=0
    tmp="$(mktemp -t 'yazi-cwd.XXXXXX')" || return
    command yazi "$@" --cwd-file="$tmp" || rc=$?
    IFS= read -r -d '' cwd < "$tmp" || true
    command rm -f -- "$tmp"
    if (( rc == 0 )) && [[ -n $cwd && $cwd != "$PWD" && -d $cwd ]]; then
        builtin cd -- "$cwd" || return
    fi
    return "$rc"
}

if command -v eza >/dev/null 2>&1; then
    alias ls='eza --icons=auto --group-directories-first'
    alias ll='eza -lah --icons=auto --group-directories-first --git'
    alias la='eza -a --icons=auto --group-directories-first'
    alias lt='eza --tree --level=2 --icons=auto --group-directories-first'
fi
command -v bat >/dev/null 2>&1 && alias b='bat --paging=auto --style=numbers,changes,header'
command -v lazygit >/dev/null 2>&1 && alias lg='lazygit'
command -v btop >/dev/null 2>&1 && alias bt='btop'
command -v nvim >/dev/null 2>&1 && alias vim='nvim'
command -v cmus >/dev/null 2>&1 && alias music='cmus'
command -v opsfetch >/dev/null 2>&1 && alias fetch='opsfetch'
alias ports='ss -tulpn'
alias listening='ss -lntup'
alias ..='cd ..'
alias ...='cd ../..'

public-ip() {
    command -v curl >/dev/null 2>&1 || { echo 'curl is not installed' >&2; return 127; }
    curl -fsS https://ifconfig.me && printf '\n'
}

# Terminal workbench entry points. They mirror the tmux shortcuts and keep
# the tools useful when invoked directly from a shell.
files() {
    y "$@"
}

ff() {
    if [[ -x $HOME/.local/bin/ops-run ]]; then
        "$HOME/.local/bin/ops-run" tmux-fuzzy-open "$@"
    else
        echo 'ops-run is not installed; run scripts/bootstrap.sh' >&2
        return 127
    fi
}

terminal-help() {
    local guide="${DOTFILES:-$HOME/.config}/tmux/OPS.md"
    [[ -r $guide ]] || guide="${XDG_CONFIG_HOME:-$HOME/.config}/tmux/OPS.md"
    if [[ ! -r $guide ]]; then
        echo "tmux guide not found (looked in ${DOTFILES:-$HOME/.config}/tmux/OPS.md)" >&2
        return 1
    fi
    if command -v glow >/dev/null 2>&1; then
        glow -p "$guide"
    else
        less -R "$guide"
    fi
}

keys() {
    local body
    body=$(cat <<'EOF'
# 🟣 Purple Ops Desktop Shortcuts

## Windows
  Super + Q          Close the active window
  Super + H          Minimize
  Super + F          Maximize / restore
  Super + T          Auto-tile all windows
  Super + C          Center the window
  Super + Y          Toggle always-on-top
  Super + Alt + R    Restore the last tiled layout

## Tiling
  Super + ← / →      Snap left / right half
  Super + Alt + ↑/↓  Snap top / bottom half
  Super + Alt + U/I  Top-left / top-right quarter
  Super + Alt + J/K  Bottom-left / bottom-right quarter
  Super + Alt + 1..3 Activate saved layout

## Workspaces & Displays
  Super + PgUp/PgDn  Previous / next workspace
  Super + Home/End   First / last workspace
  Super + Alt + ←/→  Move to workspace left / right
  Super + Shift + ←/→ Move window to the other monitor
  Super + P          Display switcher

## System
  Super + Return     Terminal (Kitty)
  Super + K          Terminal (alternate binding)
  Super + S          Quick settings
  Super + V          Clipboard history
  Super + M          Notifications
  Super + N          Focus the active notification
  Super + B          Toggle the top bar
  Super + D          App menu / grid
  Super + Space      Switch input source (US / Arabic)
  Super + L          Lock the screen
  Super + /          This shortcuts HUD

## Terminal
  Ctrl + Space       tmux prefix (Ctrl + b backup)
  music              Launch cmus
EOF
)
    if command -v bat >/dev/null 2>&1; then
        printf '%s\n' "$body" | bat --paging=never --language=markdown --plain
    else
        printf '%s\n' "$body"
    fi
}
