#!/usr/bin/env bash
# shellcheck source-path=SCRIPTDIR
set -euo pipefail

# ── Purple Ops bootstrap ────────────────────────────────────────────
# Installs the workstation tools, clones the dotfiles, links them into
# ~/.config and wires up the shell.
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

usage() {
  cat <<'EOF'
Usage: ./scripts/bootstrap.sh [--no-packages] [--no-nvim] [--config-only]
       REPO_URL=git@github.com:MubarakSec/dotfiles.git ./scripts/bootstrap.sh

  --no-packages  skip apt installs and Nerd Font
  --no-nvim      skip headless Lazy/Mason/Treesitter setup
  --config-only  only clone/link configs, install helpers and shell blocks

Versions are pinned in scripts/versions.env.
EOF
}

for arg in "$@"; do
  case "$arg" in
    --no-packages) INSTALL_PACKAGES=0 ;;
    --no-nvim) SETUP_NVIM=0 ;;
    --config-only) CONFIG_ONLY=1; INSTALL_PACKAGES=0; SETUP_NVIM=0 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "unknown option: $arg" >&2; usage >&2; exit 2 ;;
  esac
done

log()  { printf '  ■ %s\n' "$*"; }
warn() { printf '  ! %s\n' "$*" >&2; }
die()  { printf 'bootstrap: %s\n' "$*" >&2; exit 1; }
have() { command -v "$1" >/dev/null 2>&1; }

trap 'printf "bootstrap: failed at line %s: %s\n" "$LINENO" "$BASH_COMMAND" >&2' ERR

resolve_path() {
  if command -v realpath >/dev/null 2>&1; then
    realpath -m -- "$1"
  else
    python3 -c 'import os,sys; print(os.path.realpath(os.path.abspath(sys.argv[1])))' "$1"
  fi
}

# Linking a config repo that lives at ~/.config would replace each config
# directory with a symlink back to itself.
[[ $(resolve_path "$DOTFILES") != "$(resolve_path "$CONFIG_DIR")" ]] || die \
  "DOTFILES and XDG_CONFIG_HOME resolve to the same directory: $DOTFILES. Clone the repo somewhere else (e.g. ~/.dotfiles)."

require_platform() {
  [[ $(uname -s) == Linux ]] || die "This bootstrap supports Linux only."
  case "$(uname -m)" in
    x86_64|aarch64) ;;
    *) die "Unsupported architecture: $(uname -m)" ;;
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
  if ! have apt-get; then
    warn "apt-get not found; skipping system packages"
    return 0
  fi
  if [[ $(id -u) -ne 0 ]] && ! have sudo; then
    warn "sudo not available; skipping system packages"
    return 0
  fi
  log "system packages"
  if ! sudo_cmd apt-get update -qq; then
    warn "apt-get update failed; continuing with existing package lists"
  fi
  local pkg
  for pkg in curl git ca-certificates build-essential pkg-config unzip \
             ripgrep kitty tmux fd-find fzf eza bat zoxide btop cmus zsh \
             wl-clipboard openvpn glow fonts-noto-core fonts-hosny-amiri fonts-dejavu-core; do
    sudo_cmd apt-get install -y -qq "$pkg" || warn "apt package unavailable: $pkg"
  done
  install_nerd_font
}

# Ubuntu/Debian install fd as fdfind and bat as batcat.
link_ubuntu_binaries() {
  mkdir -p "$LOCAL_BIN"
  if ! have fd && have fdfind; then
    ln -sfn "$(command -v fdfind)" "$LOCAL_BIN/fd"
    log "linked fdfind -> $LOCAL_BIN/fd"
  fi
  if ! have bat && have batcat; then
    ln -sfn "$(command -v batcat)" "$LOCAL_BIN/bat"
    log "linked batcat -> $LOCAL_BIN/bat"
  fi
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
    # Keep nvm's installer from editing shell startup files; bootstrap owns
    # the managed shell block instead.
    curl -fsSL "https://raw.githubusercontent.com/nvm-sh/nvm/$NVM_VERSION/install.sh" | PROFILE=/dev/null bash
  fi
  set +u
  # shellcheck disable=SC1091
  . "$NVM_DIR/nvm.sh"
  nvm install "$NODE_VERSION"
  nvm use "$NODE_VERSION"
  nvm alias default "$NODE_VERSION"
  npm install -g neovim prettier
  set -u
}

install_go() {
  log "go $GO_VERSION"
  local go_arch tmp prev="$HOME/.local/go.prev"
  case "$(uname -m)" in
    x86_64) go_arch=amd64 ;;
    aarch64) go_arch=arm64 ;;
  esac
  tmp=$(mktemp -d)
  # Download and extract completely before touching the installed Go.
  curl -fsSL "https://go.dev/dl/${GO_VERSION}.linux-${go_arch}.tar.gz" -o "$tmp/go.tar.gz"
  tar xzf "$tmp/go.tar.gz" -C "$tmp"
  mkdir -p "$HOME/.local"
  rm -rf -- "$prev"
  if [[ -e $HOME/.local/go ]]; then mv "$HOME/.local/go" "$prev"; fi
  if ! mv "$tmp/go" "$HOME/.local/go"; then
    [[ -e $prev ]] && mv "$prev" "$HOME/.local/go"
    rm -rf -- "$tmp"
    die "could not install Go into $HOME/.local/go"
  fi
  rm -rf -- "$prev" "$tmp"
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
  local lg_arch tmp
  case "$(uname -m)" in
    x86_64) lg_arch=x86_64 ;;
    aarch64) lg_arch=arm64 ;;
  esac
  tmp=$(mktemp -d)
  curl -fsSL "https://github.com/jesseduffield/lazygit/releases/download/$LAZYGIT_VERSION/lazygit_${LAZYGIT_VERSION#v}_Linux_${lg_arch}.tar.gz" \
    | tar xzf - -C "$tmp" lazygit
  install -m755 "$tmp/lazygit" "$LOCAL_BIN/lazygit"
  rm -rf "$tmp"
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
  mkdir -p "$LOCAL_SHARE"
  if [[ ! -d $dest/.git ]]; then
    # Replace an unmanaged/nightly copy with the pinned checkout.
    if [[ -e $dest ]]; then
      mv "$dest" "$dest.bak-$(date +%Y%m%d%H%M%S)"
    fi
    git clone --recursive --branch "$BLE_VERSION" --depth 1 https://github.com/akinomyoga/ble.sh "$dest"
  else
    local current
    current=$(git -C "$dest" describe --tags --exact-match 2>/dev/null || true)
    if [[ $current != "$BLE_VERSION" ]]; then
      log "updating ble.sh ($current -> $BLE_VERSION)"
      git -C "$dest" fetch --tags --force origin "refs/tags/$BLE_VERSION:refs/tags/$BLE_VERSION" || git -C "$dest" fetch --tags --force
      git -C "$dest" checkout -q -f --detach "$BLE_VERSION"
      git -C "$dest" submodule update --init --recursive --depth 1
    fi
  fi
  make -C "$dest" install PREFIX="$HOME/.local"
}

install_dotfiles() {
  log "dotfiles -> $DOTFILES"
  if [[ -d $DOTFILES/.git ]]; then
    if git -C "$DOTFILES" symbolic-ref -q HEAD >/dev/null; then
      git -C "$DOTFILES" pull --ff-only || die "could not fast-forward $DOTFILES; fix it before linking stale configs"
    else
      warn "detached HEAD in $DOTFILES; skipping pull"
    fi
  else
    mkdir -p "$(dirname -- "$DOTFILES")"
    git clone "$REPO_URL" "$DOTFILES"
  fi
  if [[ $CONFIG_ONLY -eq 0 && ${SKIP_SUBMODULE:-0} != 1 ]]; then
    # Use HTTPS for submodules even if .gitmodules says SSH, so a fresh clone
    # works without keys. Push access is unaffected.
    git -C "$DOTFILES" -c 'url.https://github.com/.insteadOf=git@github.com:' \
      submodule update --init --recursive || die "submodule update failed; check access to the nvim config repo"
  fi
}

# ~/.config/cmus holds runtime state (autosave, library, playlists), so link
# only the tracked config files instead of the whole directory.
link_cmus() {
  local src="$DOTFILES/cmus" dest="$CONFIG_DIR/cmus" file
  [[ -d $src ]] || return 0
  if [[ -L $dest ]]; then
    rm -f -- "$dest"
  elif [[ -e $dest && ! -d $dest ]]; then
    mv "$dest" "$dest.bak-$(date +%Y%m%d%H%M%S)"
  fi
  mkdir -p "$dest"
  local name link backup
  for file in "$src"/*; do
    [[ -f $file ]] || continue
    name=$(basename -- "$file")
    link="$dest/$name"
    if [[ -L $link ]]; then
      rm -f -- "$link"
    elif [[ -e $link ]]; then
      backup="$link.bak-$(date +%Y%m%d%H%M%S)"
      mv "$link" "$backup"
      log "backed up $link -> $backup"
    fi
    ln -sfn "$file" "$link"
  done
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
    if [[ $name == nvim && ! -e $entry/init.lua ]]; then
      warn "nvim submodule is empty; skipping $target"
      continue
    fi
    [[ $name == cmus ]] && { link_cmus; continue; }
    if [[ -L $target ]]; then
      if [[ $(resolve_path "$target") == "$(resolve_path "$entry")" ]]; then
        continue
      fi
      backup="$target.bak-$(date +%Y%m%d%H%M%S)"
      mv "$target" "$backup"
      log "backed up $target -> $backup"
    elif [[ -e $target ]]; then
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
  local bat_bin=
  if have bat; then bat_bin=bat; elif have batcat; then bat_bin=batcat; fi
  [[ -n $bat_bin ]] || { warn "bat not installed; skipping theme cache"; return 0; }
  if ! "$bat_bin" cache --build >/dev/null 2>&1; then
    warn "bat cache build failed; purple-ops theme is unavailable"
    return 1
  fi
  if ! "$bat_bin" --list-themes 2>/dev/null | grep -qx purple-ops; then
    warn "purple-ops bat theme is not in the cache after rebuild"
    return 1
  fi
}

check_helpers() {
  local name missing=()
  for name in kitty-workspace tmux-fuzzy-open tmux-lazygit tmux-explorer-toggle \
              tmux-explorer-pane ops-dashboard thm-vpn opsfetch ops-run ops-shell; do
    [[ -x $LOCAL_BIN/$name ]] || missing+=("$name")
  done
  if ((${#missing[@]})); then
    die "helper scripts missing from $LOCAL_BIN: ${missing[*]}"
  fi
}

# Replace the managed block between markers (or append it on first run).
write_rc_block() {
  local rc="$1" body="$2" tmp
  touch "$rc"
  tmp=$(mktemp)
  awk -v start="# >>> purple-ops >>>" -v end="# <<< purple-ops <<<" '
    $0 == start { skip = 1; next }
    $0 == end { skip = 0; next }
    !skip { print }
  ' "$rc" > "$tmp"
  {
    printf '\n# >>> purple-ops >>>\n'
    printf '%s\n' "$body"
    printf '# <<< purple-ops <<<\n'
  } >> "$tmp"
  if [[ -e $rc ]]; then
    chmod --reference="$rc" "$tmp"
  else
    chmod 0644 "$tmp"
  fi
  mv "$tmp" "$rc"
}

install_shell() {
  local marker="# >>> purple-ops >>>" bashrc="$HOME/.bashrc" zshrc="$HOME/.zshrc"
  local bash_body zsh_body
  # shellcheck disable=SC2016
  bash_body=$(cat <<EOF
export DOTFILES="\${DOTFILES:-$DOTFILES}"
[[ -d "\$HOME/.local/bin" ]] && case ":\$PATH:" in *":\$HOME/.local/bin:"*) ;; *) PATH="\$HOME/.local/bin:\$PATH" ;; esac
[[ -d "\$HOME/.local/go/bin" ]] && case ":\$PATH:" in *":\$HOME/.local/go/bin:"*) ;; *) PATH="\$HOME/.local/go/bin:\$PATH" ;; esac
if [[ -s "\$HOME/.nvm/nvm.sh" ]]; then export NVM_DIR="\$HOME/.nvm"; source "\$NVM_DIR/nvm.sh"; fi
if [[ -f "\$HOME/.local/share/blesh/ble.sh" && -z "\${BLE_VERSION-}" ]]; then source -- "\$HOME/.local/share/blesh/ble.sh" --attach=none; fi
[[ -f "\$DOTFILES/shell/purple-ops.bash" ]] && source "\$DOTFILES/shell/purple-ops.bash"
command -v starship >/dev/null 2>&1 && eval "\$(starship init bash)"
if [[ -n "\${BLE_VERSION-}" ]]; then
    [[ -r "\$HOME/.config/blesh/init.sh" ]] && source "\$HOME/.config/blesh/init.sh"
    [[ -z "\${BLE_ATTACHED-}" ]] && ble-attach
fi
EOF
)
  # shellcheck disable=SC2016
  zsh_body=$(cat <<EOF
export DOTFILES="\${DOTFILES:-$DOTFILES}"
[[ -d "\$HOME/.local/bin" ]] && case ":\$PATH:" in *":\$HOME/.local/bin:"*) ;; *) PATH="\$HOME/.local/bin:\$PATH" ;; esac
[[ -d "\$HOME/.local/go/bin" ]] && case ":\$PATH:" in *":\$HOME/.local/go/bin:"*) ;; *) PATH="\$HOME/.local/go/bin:\$PATH" ;; esac
[[ -s "\$HOME/.nvm/nvm.sh" ]] && export NVM_DIR="\$HOME/.nvm" && source "\$NVM_DIR/nvm.sh"
autoload -Uz compinit && compinit -i
[[ -f "\$DOTFILES/shell/purple-ops.bash" ]] && source "\$DOTFILES/shell/purple-ops.bash"
[[ -f "\$DOTFILES/shell/welcome.zsh" ]] && source "\$DOTFILES/shell/welcome.zsh"
command -v starship >/dev/null 2>&1 && eval "\$(starship init zsh)"
EOF
)
  if ! grep -qF "$marker" "$bashrc" 2>/dev/null; then
    log "adding Purple Ops block to $bashrc"
  else
    log "refreshing Purple Ops block in $bashrc"
  fi
  write_rc_block "$bashrc" "$bash_body"

  if ! grep -qF "$marker" "$zshrc" 2>/dev/null; then
    log "adding Purple Ops block to $zshrc"
  else
    log "refreshing Purple Ops block in $zshrc"
  fi
  write_rc_block "$zshrc" "$zsh_body"
}

setup_nvim() {
  log "neovim plugins + LSPs (headless)"
  if ! have nvim; then
    warn "nvim not installed; skipping"
    return
  fi
  timeout 300 nvim --headless "+Lazy! sync" +qa 2>/dev/null || warn "Lazy sync failed; run :Lazy sync in nvim"
  timeout 300 nvim --headless "+MasonToolsInstall" +qa 2>/dev/null \
    || warn "Mason tool install failed; run :MasonToolsInstall in nvim"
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
link_ubuntu_binaries
rebuild_bat_cache
check_helpers
install_shell
[[ $SETUP_NVIM -eq 1 ]] && setup_nvim

echo "✔ Purple Ops bootstrap complete. Open a new shell (or: exec bash -l)."
