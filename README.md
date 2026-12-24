# Purple Ops dotfiles

Terminal-first workstation config for Kitty, tmux, Neovim, Yazi, lazygit,
cmus, starship, bash and zsh. One palette, one keymap language, no wasted
pixels.

## Layout

| Path | Installs to | What |
|---|---|---|
| `kitty/` | `~/.config/kitty` | Terminal, font toggle kitten |
| `tmux/` | `~/.config/tmux` | Workspace, workbench binds, `OPS.md` guide |
| `nvim` | `~/.config/nvim` | Submodule: [MubarakSec/nvim-config](https://github.com/MubarakSec/nvim-config) |
| `yazi/` | `~/.config/yazi` | File manager theme/keymap/plugin |
| `lazygit/` | `~/.config/lazygit` | Git TUI theme |
| `cmus/` | `~/.config/cmus/{rc,purple-ops.theme}` | Music player config/theme (runtime state stays out of the repo) |
| `starship.toml` | `~/.config/starship.toml` | Prompt |
| `bat/` | `~/.config/bat` | Syntax-highlighting theme for `bat`/man/fzf previews |
| `btop/` | `~/.config/btop` | System monitor config/theme (purple-ops) |
| `shell/` | `~/.config/shell` | Shared bash/zsh layer `purple-ops.bash`, `welcome.zsh`, `tips.txt`, `bashrc.example` |
| `blesh/` | `~/.config/blesh` | ble.sh integration (fzf via ble, catppuccin faces) |
| `terminal-art/` | `~/.config/terminal-art` | Shell welcome art rotation |
| `environment.d/` | `~/.config/environment.d` | Login environment (Qt, GTK) |
| `mpv/` | `~/.config/mpv` | Video player defaults |
| `scripts/` | not linked | `bootstrap.sh`, `versions.env`, helper scripts |
| `scripts/bin/` | `~/.local/bin` | tmux/Kitty workbench helpers |

The repo is **not** meant to be cloned directly over `~/.config`. Bootstrap
clones it to `~/.dotfiles` and symlinks each top-level config into
`~/.config`, backing up anything already there.

GNOME/desktop settings live in the companion repo
[MubarakSec/purple-ops-desktop](https://github.com/MubarakSec/purple-ops-desktop).

## Install

```bash
git clone https://github.com/MubarakSec/dotfiles.git ~/.dotfiles
~/.dotfiles/scripts/bootstrap.sh
```

Options:

| Flag | Effect |
|---|---|
| `--no-packages` | Skip apt and fonts |
| `--no-nvim` | Skip LSP/Treesitter setup |
| `--config-only` | Only link configs, install helpers and write shell blocks |

Override locations with `DOTFILES=...` and `REPO_URL=...`. Tool versions are
pinned in `scripts/versions.env`; override a single one from the environment
for a one-off install. After it finishes, open a new shell
(`exec bash -l` or `exec zsh -l`).

### Dependencies

Installed by the script: curl, git, build tools, ripgrep, fd, fzf, eza, bat,
zoxide, Kitty, tmux, btop, cmus, zsh, wl-clipboard, openvpn, glow, Noto
fonts, JetBrainsMono Nerd Font, Neovim, Node (nvm), Go, Rust, starship,
lazygit, Yazi, ble.sh.

Not installed: `ptyxis` (Arabic-terminal helper, guarded), `gsettings`/GNOME
for parts of the ops dashboard.

## Reproducibility

What is pinned:

- Every downloaded tool has an exact version in `scripts/versions.env`.
- The Neovim config is a submodule commit.
- Yazi's `smart-enter` plugin is vendored with provenance in `VENDORED`.
- Bootstrap is idempotent: CI runs `--config-only` twice on a clean HOME,
  including backup of pre-existing config paths.
- Configs are linted (`bash -n`, shellcheck on all helpers, Python syntax,
  tmux 3.2 parse check).

Known limits:

- apt package versions come from the distro, not this repo.
- Neovim plugins/LSPs and npm globals install from their own upstream
  lockfiles at setup time.
- Machine-specific pieces stay local: Yazi's personal `g-*` shortcuts (add a
  local override), the TryHackMe `.ovpn` profile (`THM_OVPN`), display config.
- Release assets are pinned by version, not checksum.
- fzf versions without `--bash/--zsh` fall back to the distro example scripts.
- tmux config requires tmux 3.2+; no TPM/plugins are used.

## Helper scripts

`scripts/bin/` (installed to `~/.local/bin`):

`kitty-workspace`, `tmux-fuzzy-open`, `tmux-lazygit`, `tmux-explorer-toggle`,
`tmux-explorer-pane`, `ops-dashboard`, `thm-vpn`, `opsfetch` (system summary),
plus `ops-run` (missing-helper feedback) and `ops-shell` (Kitty shell with
fallback).

`thm-vpn` finds the first `*.ovpn` under `~/Security/vpn/thm/` (override with
`THM_OVPN`) and needs `openvpn`. Credentials stay in that `.ovpn` file
outside this repo.

## Keybindings

- tmux prefix: `Ctrl+Space` (backup `Ctrl+b`); guide at `prefix + ?`
- `prefix + y/g/m/f/e`: files, git, monitor, find, explorer
- `prefix + v/D`: VPN toggle, ops dashboard
- In Neovim, `Ctrl+h/j/k/l` moves across splits and tmux panes; shells keep
  those keys (fzf/readline/Yazi work normally)
- Kitty: `Ctrl+Shift+0` reset font, `Ctrl+Shift+R` toggle 16.5pt
- The same shell functions (`y`, `ff`, `terminal-help`, `keys`, aliases) load
  in both bash and zsh

## Validating changes

CI (`.github/workflows/lint.yml`) runs the linters and a two-pass
`--config-only` bootstrap on a clean HOME. Locally:

```bash
bash -n scripts/bootstrap.sh shell/purple-ops.bash scripts/bin/*
python3 -m py_compile kitty/font_size_toggle.py
tmux -L ci -f tmux/tmux.conf start-server \; kill-server
HOME=$(mktemp -d) DOTFILES=$PWD bash scripts/bootstrap.sh --config-only
```
