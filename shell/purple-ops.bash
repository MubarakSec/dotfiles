# Purple Ops shell layer.
# Source this from ~/.bashrc; see shell/bashrc.example for the full block.

export EDITOR="nvim"
export VISUAL="nvim"
export PAGER="less -R"
export MANPAGER="sh -c 'col -bx | bat --language=man --plain'"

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

if [[ -n ${BASH_VERSION-} ]]; then
    command -v zoxide >/dev/null 2>&1 && eval "$(zoxide init bash)"
    # ble.sh brings its own fzf integration; don't load both.
    if [[ -z ${BLE_VERSION-} ]] && command -v fzf >/dev/null 2>&1; then
        eval "$(fzf --bash 2>/dev/null)"
    fi
fi

# Arabic-friendly terminal (VTE BiDi). Kitty/tmux cannot reorder mixed
# Arabic + English text; Ptyxis handles it correctly.
arabic-term() {
    command -v ptyxis >/dev/null 2>&1 || { echo 'ptyxis is not installed' >&2; return 127; }
    ptyxis --new-window -T "عربي" -d "$PWD" &>/dev/null &
}

function y() {
    command -v yazi >/dev/null 2>&1 || { echo 'yazi is not installed' >&2; return 127; }
    local tmp cwd=
    tmp="$(mktemp -t 'yazi-cwd.XXXXXX')" || return
    command yazi "$@" --cwd-file="$tmp"
    IFS= read -r -d '' cwd < "$tmp"
    if [[ -n $cwd && $cwd != "$PWD" && -d $cwd ]]; then
        builtin cd -- "$cwd" || return
    fi
    command rm -f -- "$tmp"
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
alias ports='ss -tulpn'
alias listening='ss -lntup'
alias public-ip='curl -fsS https://ifconfig.me; printf "\n"'
alias ..='cd ..'
alias ...='cd ../..'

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
    if command -v glow >/dev/null 2>&1; then
        glow -p "$guide"
    else
        less -R "$guide"
    fi
}

keys() {
    cat << 'EOF' | bat --paging=never --language=markdown --plain
# 🟣 Purple Ops Desktop Shortcuts

## Window Management (1-Letter Mnemonics)
  Super + Q        Quit / Close active window
  Super + F        Fullscreen / Toggle maximize
  Super + T        Tile / Auto-tile all windows into grid
  Super + C        Center active floating window
  Super + Y        Pin window always on top (Sticky)

## Snapping (Arrow Snapping)
  Super + ← / →    Snap Left / Right Half
  Then Super + ↑   Push to Top Corner (Top-Left / Top-Right)
  Then Super + ↓   Push to Bottom Corner (Bottom-Left / Bottom-Right)
  Super + ↑ / ↓    Maximize / Restore window size

## System & Tools
  Super + K        Launch Kitty Terminal
  Super + V        Clipboard History Manager
  Super + B        Toggle Top Bar (Bar)
  Super + P        Display Switcher (Mirror / Extend)
  Super + /        Show GUI Shortcuts HUD
  music            Launch cmus terminal music player
EOF
}
