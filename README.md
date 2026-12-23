# Purple Ops dotfiles

Terminal-first workstation config for Kitty, tmux, Neovim, Yazi, lazygit,
cmus, starship and bash. One palette, one keymap language, no wasted pixels.

## Layout

| Path | Installs to | What |
|---|---|---|
| `kitty/` | `~/.config/kitty` | Terminal, font toggle kitten |
| `tmux/` | `~/.config/tmux` | Workspace, workbench binds, `OPS.md` guide |
| `nvim` | `~/.config/nvim` | Submodule: [MubarakSec/nvim-config](https://github.com/MubarakSec/nvim-config) |
| `yazi/` | `~/.config/yazi` | File manager theme/keymap |
| `lazygit/` | `~/.config/lazygit` | Git TUI theme |
| `cmus/` | `~/.config/cmus` | Music player theme |
| `starship.toml` | `~/.config/starship.toml` | Prompt |
| `shell/` | `~/.config/shell` | `purple-ops.bash` + `bashrc.example` |
| `scripts/` | not linked | `bootstrap.sh`, helper scripts |
| `scripts/bin/` | `~/.local/bin` | Small launchers installed by bootstrap |

The repo is **not** meant to be cloned directly over `~/.config`. Bootstrap
clones it to `~/.dotfiles` and symlinks each top-level config into
`~/.config`, backing up anything already there.

## Install

```bash
git clone https://github.com/MubarakSec/dotfiles.git ~/.dotfiles
~/.dotfiles/scripts/bootstrap.sh
```

Options: `--no-packages` (skip apt), `--no-nvim` (skip LSP/Treesitter setup).
Override locations with `DOTFILES=...` and `REPO_URL=...`.
Set `GITHUB_TOKEN` to avoid GitHub API rate limits.

After it finishes, open a new shell (`exec bash -l`).

### Dependencies

Installed by the script: curl, git, build tools, ripgrep, fd, fzf, eza, bat,
zoxide, Kitty, tmux, btop, cmus, Neovim, Node (nvm), Go, Rust, starship,
lazygit, Yazi, ble.sh, TPM.

Not installed by the script (they come from the desktop environment):
`glow`, `wl-copy`, `ptyxis`, `ss`.

## Helper scripts

The tmux workbench helpers live in `scripts/bin/` and are installed to
`~/.local/bin` by bootstrap:

`kitty-workspace`, `tmux-fuzzy-open`, `tmux-lazygit`, `tmux-explorer-toggle`,
`tmux-explorer-pane`, `ops-dashboard`, `thm-vpn`, plus `ops-run` and
`ops-shell`.

`thm-vpn` reads a TryHackMe OpenVPN profile from
`~/Security/vpn/thm/*.ovpn` (override with `THM_OVPN`) and needs `openvpn`.
Credentials stay in the `.ovpn` file outside this repo. `ops-run` prints a
clear error if a helper is missing instead of failing silently.

## Keybindings

- tmux prefix: `Ctrl+Space` (backup `Ctrl+b`)
- `prefix + ?`: the full guide (`tmux/OPS.md`)
- `prefix + y/g/m/f/e`: files, git, monitor, find, explorer
- `prefix + v/D`: VPN toggle, ops dashboard
- Kitty: `Ctrl+Shift+0` reset font, `Ctrl+Shift+R` toggle 16.5pt

## Validating changes

CI runs `bash -n`, `shellcheck`, Python syntax checks and a tmux config parse
on every push (`.github/workflows/lint.yml`). Locally:

```bash
bash -n scripts/bootstrap.sh shell/purple-ops.bash scripts/bin/*
python3 -m py_compile kitty/font_size_toggle.py
tmux -L ci -f tmux/tmux.conf start-server \; kill-server
```
