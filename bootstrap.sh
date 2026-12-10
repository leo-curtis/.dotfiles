#!/bin/bash
# Dotfiles bootstrap for macOS and Linux.
# Windows uses windows/bootstrap.ps1.
#
# mise is the single control plane: toolchains and host packages both come from
# config/mise/config.toml. This script only installs mise, links configs, and
# boots the shell pieces mise does not manage (zsh plugins, fonts, Ghostty).

set -e

SKIP_PACKAGES=0
for arg in "$@"; do
    case "$arg" in
        --skip-packages) SKIP_PACKAGES=1 ;;
        -h|--help)
            echo "Usage: bootstrap.sh [--skip-packages]"
            echo "  --skip-packages  install mise tools but not host packages (no sudo)"
            exit 0
            ;;
        *)
            echo "unknown option: $arg" >&2
            echo "Usage: bootstrap.sh [--skip-packages]" >&2
            exit 1
            ;;
    esac
done

DOTFILES_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles"
mkdir -p "$STATE_DIR"

MANIFEST="$STATE_DIR/manifest.tsv"
touch "$MANIFEST"
LAST_BACKUP=""
# Append-only record of what this script created, so teardown.sh can reverse it.
# Format: kind<TAB>destination<TAB>backup (backup is "-" when there was none).
record() { printf '%s\t%s\t%s\n' "$1" "$2" "${3:--}" >> "$MANIFEST"; }

log() { printf '\033[1;36m==> %s\033[0m\n' "$*"; }

backup_file() {
    local dest="$1"
    local backup="${dest}.bak.$(date +%Y%m%d-%H%M%S)"
    local n=1
    while [ -e "$backup" ]; do
        backup="${dest}.bak.$(date +%Y%m%d-%H%M%S)-${n}"
        n=$((n + 1))
    done
    log "Backing up $dest -> $backup"
    mv "$dest" "$backup"
    LAST_BACKUP="$backup"
}

sync_file() {
    local src="$1" dest="$2"
    LAST_BACKUP=""
    mkdir -p "$(dirname "$dest")"
    if [ -e "$dest" ] && [ ! -L "$dest" ]; then
        backup_file "$dest"
    elif [ -L "$dest" ]; then
        rm -f "$dest"
    fi
    ln -s "$src" "$dest"
    record link "$dest" "$LAST_BACKUP"
    log "Linked $dest -> $src"
}

# --- 1. mise ---------------------------------------------------------------
if ! command -v mise >/dev/null 2>&1; then
    log "Installing mise"
    curl -fsSL https://mise.run | sh
fi
export PATH="$HOME/.local/bin:$PATH"

# Homebrew is a prerequisite for the macOS casks in config.toml.
if [[ "$OSTYPE" == "darwin"* ]] && ! command -v brew >/dev/null 2>&1; then
    log "Installing Homebrew"
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    eval "$(/opt/homebrew/bin/brew shellenv)" || eval "$(/usr/local/bin/brew shellenv)"
fi

# --- 2. link configs -------------------------------------------------------
log "Linking configuration"
sync_file "$DOTFILES_DIR/config/.zshrc" "$HOME/.zshrc"
sync_file "$DOTFILES_DIR/config/starship.toml" "$HOME/.config/starship.toml"
sync_file "$DOTFILES_DIR/config/mise/config.toml" "$HOME/.config/mise/config.toml"

mkdir -p "$HOME/.config"
LAST_BACKUP=""
if [ -L "$HOME/.config/nvim" ]; then
    rm -f "$HOME/.config/nvim"
elif [ -e "$HOME/.config/nvim" ]; then
    backup_file "$HOME/.config/nvim"
fi
ln -s "$DOTFILES_DIR/config/nvim" "$HOME/.config/nvim"
record link "$HOME/.config/nvim" "$LAST_BACKUP"
log "Linked $HOME/.config/nvim"

# Ghostty needs an absolute zsh path, so render instead of symlinking.
if [[ "$OSTYPE" == "darwin"* || "$OSTYPE" == "linux-gnu"* ]]; then
    mkdir -p "$HOME/.config/ghostty"
    ZSH_PATH="$(command -v zsh || true)"
    if [ -z "$ZSH_PATH" ]; then
        if [[ "$OSTYPE" == "darwin"* ]]; then ZSH_PATH=/bin/zsh; else ZSH_PATH=/usr/bin/zsh; fi
    fi
    CURRENT_THEME=""
    if [ -f "$HOME/.config/theme" ]; then
        CURRENT_THEME=$(head -n1 "$HOME/.config/theme" | tr -d '[:space:]')
    fi
    case "$CURRENT_THEME" in
        gruvbox) GHOSTTY_THEME="Gruvbox Dark Hard" ;;
        *)       GHOSTTY_THEME="Rose Pine" ;;
    esac
    GHOSTTY_DEST="$HOME/.config/ghostty/config"
    GHOSTTY_RENDERED="$(mktemp)"
    sed -e "s|^command *=.*|command = $ZSH_PATH|" \
        -e "s|^theme *=.*|theme = $GHOSTTY_THEME|" \
        "$DOTFILES_DIR/config/ghostty.conf" > "$GHOSTTY_RENDERED"
    if [ -e "$GHOSTTY_DEST" ] && cmp -s "$GHOSTTY_RENDERED" "$GHOSTTY_DEST"; then
        rm -f "$GHOSTTY_RENDERED"
        log "Ghostty config up to date (command = $ZSH_PATH, theme = $GHOSTTY_THEME)"
    else
        LAST_BACKUP=""
        if [ -L "$GHOSTTY_DEST" ]; then
            rm -f "$GHOSTTY_DEST"
        elif [ -e "$GHOSTTY_DEST" ]; then
            backup_file "$GHOSTTY_DEST"
        fi
        mv "$GHOSTTY_RENDERED" "$GHOSTTY_DEST"
        record file "$GHOSTTY_DEST" "$LAST_BACKUP"
        log "Ghostty config rendered (command = $ZSH_PATH, theme = $GHOSTTY_THEME)"
    fi
fi

# Theme switcher, exposed as `theme` on PATH.
log "Installing theme switcher"
mkdir -p "$HOME/.local/bin"
LAST_BACKUP=""
if [ -L "$HOME/.local/bin/theme" ]; then
    rm -f "$HOME/.local/bin/theme"
elif [ -e "$HOME/.local/bin/theme" ]; then
    backup_file "$HOME/.local/bin/theme"
fi
install -m 0755 "$DOTFILES_DIR/theme.sh" "$HOME/.local/bin/theme"
record bin "$HOME/.local/bin/theme" "$LAST_BACKUP"
log "Installed $HOME/.local/bin/theme"

# --- 3. zsh plugins --------------------------------------------------------
ZSH_PLUGINS="${XDG_DATA_HOME:-$HOME/.local/share}/zsh/plugins"
mkdir -p "$ZSH_PLUGINS"
if [ ! -d "$ZSH_PLUGINS/zsh-autosuggestions" ]; then
    git clone --depth=1 https://github.com/zsh-users/zsh-autosuggestions \
        "$ZSH_PLUGINS/zsh-autosuggestions"
    record dir "$ZSH_PLUGINS/zsh-autosuggestions" -
fi
if [ ! -d "$ZSH_PLUGINS/zsh-syntax-highlighting" ]; then
    git clone --depth=1 https://github.com/zsh-users/zsh-syntax-highlighting \
        "$ZSH_PLUGINS/zsh-syntax-highlighting"
    record dir "$ZSH_PLUGINS/zsh-syntax-highlighting" -
fi

# --- 4. fonts (Linux only; the cask handles macOS) -------------------------
if [[ "$OSTYPE" == "linux-gnu"* ]]; then
    FONT_DIR="$HOME/.local/share/fonts"
    mkdir -p "$FONT_DIR"
    if [ ! -f "$FONT_DIR/JetBrainsMonoNerdFont-Regular.ttf" ]; then
        log "Installing JetBrainsMono Nerd Font"
        for variant in Regular Bold Italic BoldItalic; do
            curl -fsSL -o "$FONT_DIR/JetBrainsMonoNerdFont-${variant}.ttf" \
                "https://raw.githubusercontent.com/ryanoasis/nerd-fonts/v3.5.1/patched-fonts/JetBrainsMono/Ligatures/JetBrainsMonoNerdFont-${variant}.ttf"
            record font "$FONT_DIR/JetBrainsMonoNerdFont-${variant}.ttf" -
        done
        fc-cache -f "$FONT_DIR" >/dev/null 2>&1 || true
    fi
fi

# --- 5. packages + tools ---------------------------------------------------
if [ "$SKIP_PACKAGES" = 1 ]; then
    log "mise install (tools only; --skip-packages)"
    mise trust "$HOME/.config/mise/config.toml" >/dev/null 2>&1 || true
    mise install --yes
else
    log "mise bootstrap (host packages, then toolchains)"
    mise trust "$HOME/.config/mise/config.toml" >/dev/null 2>&1 || true
    mise bootstrap --yes
fi

# Old oh-my-zsh is intentionally not deleted; remove it yourself if present:
if [ -d "$HOME/.oh-my-zsh" ]; then
    log "Note: ~/.oh-my-zsh still exists and is no longer used."
fi

log "Done. Restart your shell."
