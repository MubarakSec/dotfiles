#!/usr/bin/env bash
# shellcheck source-path=SCRIPTDIR
set -euo pipefail

# ── Purple Ops bootstrap ────────────────────────────────────────────
# Installs the workstation tools, clones the dotfiles, links them into
# ~/.config and wires up the shell.
#
# Usage:
#   ./scripts/bootstrap.sh [--no-packages] [--no-nvim] [--config-only]
#   REPO_URL=git@github.com:MubarakSec/dotfiles.git ./scripts/bootstrap.sh
#
#   --config-only  only clone/link configs, install helpers and shell blocks
#
# Versions are pinned in scripts/versions.env.
# Nothing is written outside $HOME except apt packages.

SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=versions.env
source "$SCRIPT_DIR/versions.env"

REPO_URL="${REPO_URL:-https://github.com/MubarakSec/dotfiles.git}"
DOTFILES="${DOTFILES:-$HOME/.dotfiles}"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}"
LOCAL_BIN="$HOME/.local/bin"
LOCAL_SHARE="$HOME/.local/share"
INSTALL_PACKAGES=1
SETUP_NVIM=1
CONFIG_ONLY=0

for arg in "$@"; do
  case "$arg" in
    --no-packages) INSTALL_PACKAGES=0 ;;
    --no-nvim) SETUP_NVIM=0 ;;
    --config-only) CONFIG_ONLY=1; INSTALL_PACKAGES=0; SETUP_NVIM=0 ;;
    -h|--help) sed -n '4,20p' "$0"; exit 0 ;;
    *) echo "unknown option: $arg" >&2; exit 2 ;;
  esac
done

log()  { printf '  ■ %s\n' "$*"; }
warn() { printf '  ! %s\n' "$*" >&2; }
have() { command -v "$1" >/dev/null 2>&1; }

require_platform() {
  [[ $(uname -s) == Linux ]] || { echo "This bootstrap supports Linux only." >&2; exit 1; }
  case "$(uname -m)" in
    x86_64|aarch64) ;;
    *) echo "Unsupported architecture: $(uname -m)" >&2; exit 1 ;;
  esac
}

sudo_cmd() {
  if [[ $(id -u) -eq 0 ]]; then "$@"; else sudo "$@"; fi
}

install_nerd_font() {
  local dest="$HOME/.local/share/fonts/JetBrainsMonoNerdFont" tmp
  if [[ -d $dest && -n $(ls -A "$dest" 2>/dev/null) ]]; then
    return
  fi
  log "JetBrainsMono Nerd Font"
  tmp=$(mktemp -d)
  curl -fsSL "https://github.com/ryanoasis/nerd-fonts/releases/download/$NERD_FONTS_VERSION/JetBrainsMono.zip" \
    -o "$tmp/font.zip"
  mkdir -p "$dest"
  unzip -q -o "$tmp/font.zip" -d "$dest"
  rm -rf "$tmp"
  if have fc-cache; then
    fc-cache -f "$HOME/.local/share/fonts" >/dev/null 2>&1 || true
  fi
}

install_packages() {
  log "system packages"
  sudo_cmd apt-get update -qq
  sudo_cmd apt-get install -y -qq \
    curl git ca-certificates build-essential pkg-config unzip \
    ripgrep kitty tmux
  local pkg
  for pkg in fd-find fzf eza bat zoxide btop cmus zsh \
             wl-clipboard openvpn glow fonts-noto-core; do
    sudo_cmd apt-get install -y -qq "$pkg" || warn "apt package unavailable: $pkg"
  done
  mkdir -p "$LOCAL_BIN"
  # Ubuntu/Debian install fd as fdfind.
  if ! have fd && have fdfind; then
    ln -sfn "$(command -v fdfind)" "$LOCAL_BIN/fd"
    log "linked fdfind -> $LOCAL_BIN/fd"
  fi
  install_nerd_font
}

install_nvim() {
  log "neovim $NVIM_VERSION"
  local nvim_arch tmp
  case "$(uname -m)" in
    x86_64) nvim_arch=x86_64 ;;
    aarch64) nvim_arch=arm64 ;;
  esac
  tmp=$(mktemp -d)
  curl -fsSL "https://github.com/neovim/neovim/releases/download/$NVIM_VERSION/nvim-linux-$nvim_arch.tar.gz" \
    | tar xzf - -C "$tmp"
  mkdir -p "$HOME/.local"
  rm -rf "$HOME/.local/bin/nvim" "$HOME/.local/lib/nvim" "$HOME/.local/share/nvim/runtime"
  cp -a "$tmp/nvim-linux-$nvim_arch/." "$HOME/.local/"
  rm -rf "$tmp"
}

install_node() {
  log "node $NODE_VERSION (nvm $NVM_VERSION)"
  export NVM_DIR="$HOME/.nvm"
  if [[ ! -s $NVM_DIR/nvm.sh ]]; then
    curl -fsSL "https://raw.githubusercontent.com/nvm-sh/nvm/$NVM_VERSION/install.sh" | bash
  fi
  # shellcheck disable=SC1091
  . "$NVM_DIR/nvm.sh"
  nvm install "$NODE_VERSION"
  nvm use "$NODE_VERSION"
  npm install -g neovim prettier
}

install_go() {
  log "go $GO_VERSION"
  local go_arch
  case "$(uname -m)" in
    x86_64) go_arch=amd64 ;;
    aarch64) go_arch=arm64 ;;
  esac
  rm -rf "$HOME/.local/go"
  mkdir -p "$HOME/.local/go"
  curl -fsSL "https://go.dev/dl/${GO_VERSION}.linux-${go_arch}.tar.gz" \
    | tar xzf - -C "$HOME/.local/go" --strip-components=1
  export PATH="$HOME/.local/go/bin:$PATH"
}

install_rust() {
  log "rust $RUST_VERSION"
  if [[ ! -x $HOME/.cargo/bin/rustup ]]; then
    curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --default-toolchain "$RUST_VERSION" --profile minimal
  else
    # shellcheck disable=SC1091
    . "$HOME/.cargo/env"
    rustup toolchain install "$RUST_VERSION" --profile minimal
    rustup default "$RUST_VERSION"
  fi
  # shellcheck disable=SC1091
  . "$HOME/.cargo/env"
}

install_starship() {
  log "starship $STARSHIP_VERSION"
  local ship_arch tmp
  case "$(uname -m)" in
    x86_64) ship_arch=x86_64-unknown-linux-musl ;;
    aarch64) ship_arch=aarch64-unknown-linux-musl ;;
  esac
  tmp=$(mktemp -d)
  curl -fsSL "https://github.com/starship/starship/releases/download/$STARSHIP_VERSION/starship-$ship_arch.tar.gz" \
    | tar xzf - -C "$tmp"
  install -m755 "$tmp/starship" "$LOCAL_BIN/starship"
  rm -rf "$tmp"
}

install_lazygit() {
  log "lazygit $LAZYGIT_VERSION"
  local lg_arch
  case "$(uname -m)" in
    x86_64) lg_arch=x86_64 ;;
    aarch64) lg_arch=arm64 ;;
  esac
  curl -fsSL "https://github.com/jesseduffield/lazygit/releases/download/$LAZYGIT_VERSION/lazygit_${LAZYGIT_VERSION#v}_Linux_${lg_arch}.tar.gz" \
    | tar xzf - -C "$LOCAL_BIN" lazygit
}

install_yazi() {
  log "yazi $YAZI_VERSION"
  local yz_arch tmp
  case "$(uname -m)" in
    x86_64) yz_arch=x86_64-unknown-linux-gnu ;;
    aarch64) yz_arch=aarch64-unknown-linux-gnu ;;
  esac
  tmp=$(mktemp -d)
  curl -fsSL "https://github.com/sxyazi/yazi/releases/download/$YAZI_VERSION/yazi-$yz_arch.zip" -o "$tmp/yazi.zip"
  unzip -q "$tmp/yazi.zip" -d "$tmp"
  install -m755 "$tmp/yazi-$yz_arch/yazi" "$LOCAL_BIN/yazi"
  install -m755 "$tmp/yazi-$yz_arch/ya" "$LOCAL_BIN/ya"
  rm -rf "$tmp"
}

install_ble() {
  log "ble.sh $BLE_VERSION"
  local dest="$LOCAL_SHARE/blesh"
  if [[ ! -d $dest/.git ]]; then
    git clone --recursive --branch "$BLE_VERSION" --depth 1 https://github.com/akinomyoga/ble.sh "$dest"
  fi
  make -C "$dest" install PREFIX="$HOME/.local"
}

install_dotfiles() {
  log "dotfiles -> $DOTFILES"
  if [[ -d $DOTFILES/.git ]]; then
    git -C "$DOTFILES" pull --ff-only || warn "could not fast-forward $DOTFILES"
  else
    git clone "$REPO_URL" "$DOTFILES"
  fi
  if [[ $CONFIG_ONLY -eq 0 ]]; then
    # Use HTTPS for submodules even if .gitmodules says SSH, so a fresh clone
    # works without keys. Push access is unaffected.
    git -C "$DOTFILES" -c 'url.https://github.com/.insteadOf=git@github.com:' \
      submodule update --init --recursive \
      || warn "submodule update failed; check access to the nvim config repo"
  fi
}

link_configs() {
  log "linking configs into $CONFIG_DIR"
  mkdir -p "$CONFIG_DIR"
  local entry name target backup
  for entry in "$DOTFILES"/*; do
    name=$(basename "$entry")
    case "$name" in
      scripts|README.md|LICENSE|.github) continue ;;
    esac
    target="$CONFIG_DIR/$name"
    if [[ -e $target && ! -L $target ]]; then
      backup="$target.bak-$(date +%Y%m%d%H%M%S)"
      mv "$target" "$backup"
      log "backed up $target -> $backup"
    fi
    ln -sfn "$entry" "$target"
  done
}

install_helpers() {
  log "helper scripts -> $LOCAL_BIN"
  mkdir -p "$LOCAL_BIN"
  local f
  for f in "$DOTFILES"/scripts/bin/*; do
    [[ -f $f ]] || continue
    install -m755 "$f" "$LOCAL_BIN/$(basename "$f")"
  done
}

rebuild_bat_cache() {
  # bat caches theme metadata; a new .tmTheme is invisible until this runs.
  if have bat; then
    bat cache --build >/dev/null 2>&1 || true
  elif have batcat; then
    batcat cache --build >/dev/null 2>&1 || true
  fi
}

check_helpers() {
  local name missing=()
  for name in kitty-workspace tmux-fuzzy-open tmux-lazygit tmux-explorer-toggle tmux-explorer-pane ops-dashboard thm-vpn; do
    [[ -x $LOCAL_BIN/$name ]] || missing+=("$name")
  done
  if ((${#missing[@]})); then
    warn "not installed: ${missing[*]}"
    warn "re-run scripts/bootstrap.sh (or copy scripts/bin/* into ~/.local/bin)"
  fi
}

install_shell() {
  local marker="# >>> purple-ops >>>" bashrc="$HOME/.bashrc" zshrc="$HOME/.zshrc"

  if ! grep -qF "$marker" "$bashrc" 2>/dev/null; then
    log "adding Purple Ops block to $bashrc"
    # shellcheck disable=SC2016
    {
      printf '\n%s\n' "$marker"
      printf 'export DOTFILES="${DOTFILES:-%s}"\n' "$DOTFILES"
      printf '[[ -d "$HOME/.local/go/bin" ]] && PATH="$HOME/.local/go/bin:$PATH"\n'
      printf '[[ -f "$DOTFILES/shell/purple-ops.bash" ]] && source "$DOTFILES/shell/purple-ops.bash"\n'
      printf 'command -v starship >/dev/null 2>&1 && eval "$(starship init bash)"\n'
      printf '[[ -f "$HOME/.local/share/blesh/ble.sh" && -z "${BLE_VERSION-}" ]] && source "$HOME/.local/share/blesh/ble.sh"\n'
      printf '%s\n' "# <<< purple-ops <<<"
    } >> "$bashrc"
  fi

  if ! grep -qF "$marker" "$zshrc" 2>/dev/null; then
    log "adding Purple Ops block to $zshrc"
    # shellcheck disable=SC2016
    {
      printf '\n%s\n' "$marker"
      printf 'export DOTFILES="${DOTFILES:-%s}"\n' "$DOTFILES"
      printf '[[ -d "$HOME/.local/go/bin" ]] && PATH="$HOME/.local/go/bin:$PATH"\n'
      printf '[[ -f "$DOTFILES/shell/welcome.zsh" ]] && source "$DOTFILES/shell/welcome.zsh"\n'
      printf 'command -v starship >/dev/null 2>&1 && eval "$(starship init zsh)"\n'
      printf 'command -v zoxide >/dev/null 2>&1 && eval "$(zoxide init zsh)"\n'
      printf 'command -v fzf >/dev/null 2>&1 && source <(fzf --zsh 2>/dev/null)\n'
      printf '%s\n' "# <<< purple-ops <<<"
    } >> "$zshrc"
  fi
}

setup_nvim() {
  log "neovim plugins + LSPs (headless)"
  if ! have nvim; then
    warn "nvim not installed; skipping"
    return
  fi
  timeout 300 nvim --headless "+Lazy! sync" +qa 2>/dev/null || warn "Lazy sync failed; run :Lazy sync in nvim"
  timeout 300 nvim --headless "+MasonInstall lua-language-server stylua eslint-lsp typescript-language-server" +qa 2>/dev/null \
    || warn "Mason install failed; run :Mason in nvim"
  timeout 300 nvim --headless "+TSUpdateSync" +qa 2>/dev/null || warn "Treesitter update failed; run :TSUpdate in nvim"
}

require_platform
mkdir -p "$LOCAL_BIN"

echo "◆ Purple Ops bootstrap"
if [[ $CONFIG_ONLY -eq 0 ]]; then
  [[ $INSTALL_PACKAGES -eq 1 ]] && install_packages
  install_nvim
  install_node
  install_go
  install_rust
  install_starship
  install_lazygit
  install_yazi
  install_ble
fi
install_dotfiles
link_configs
install_helpers
rebuild_bat_cache
check_helpers
install_shell
[[ $SETUP_NVIM -eq 1 ]] && setup_nvim

echo "✔ Purple Ops bootstrap complete. Open a new shell (or: exec bash -l)."
