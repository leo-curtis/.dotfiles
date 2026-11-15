#!/bin/bash

# Stop script if any command fails
set -e

DOTFILES_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"

echo "📦 Step 1: Running OS-specific installations..."
if [[ "$OSTYPE" == "darwin"* ]]; then
    echo "🍎 macOS detected..."
    if ! command -v brew &> /dev/null; then
        echo "🍺 Installing Homebrew..."
        /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
        
        # Add brew to path for the rest of the script
        eval "$(/opt/homebrew/bin/brew shellenv)" || eval "$(/usr/local/bin/brew shellenv)"
    fi
    echo "🍺 Installing apps from Brewfile (Ghostty, OpenCode, etc.)..."
    brew bundle --file="$DOTFILES_DIR/mac/Brewfile"

elif [[ "$OSTYPE" == "linux-gnu"* ]]; then
    echo "🐧 Linux detected..."
    
    # Check for Debian/Ubuntu (apt)
    if command -v apt-get &> /dev/null; then
        echo "📦 Debian/Ubuntu environment detected (apt)"
        sudo apt-get update
        xargs sudo apt-get install -y < "$DOTFILES_DIR/linux/apt_packages.txt"
        
        echo "🤖 Installing OpenCode via curl..."
        curl -fsSL https://opencode.ai/install | bash

        echo "🔤 Installing JetBrainsMono Nerd Font..."
        NERD_FONTS_VERSION="v3.5.1"
        FONT_DIR="$HOME/.local/share/fonts"
        mkdir -p "$FONT_DIR"
        if [ ! -f "$FONT_DIR/JetBrainsMonoNerdFont-Regular.ttf" ]; then
            for variant in Regular Bold Italic BoldItalic; do
                curl -fsSL -o "$FONT_DIR/JetBrainsMonoNerdFont-${variant}.ttf" \
                    "https://raw.githubusercontent.com/ryanoasis/nerd-fonts/${NERD_FONTS_VERSION}/patched-fonts/JetBrainsMono/Ligatures/JetBrainsMonoNerdFont-${variant}.ttf"
            done
            fc-cache -f "$FONT_DIR" >/dev/null 2>&1 || true
            echo "✅ JetBrainsMono Nerd Font installed to $FONT_DIR"
        else
            echo "✅ JetBrainsMono Nerd Font already present, skipping"
        fi

    # Check for Arch Linux (pacman)
    elif command -v pacman &> /dev/null; then
        echo "🏹 Arch Linux environment detected (pacman)"
        sudo pacman -Syu --noconfirm
        
        # Install base packages
        echo "⚙️  Installing base packages..."
        sudo pacman -S --needed --noconfirm - < "$DOTFILES_DIR/linux/pacman_packages.txt"
        
        echo "🤖 Installing OpenCode..."
        curl -fsSL https://opencode.ai/install | bash
    else
        echo "⚠️  Unknown Linux distribution. Skipping system package installation."
    fi
fi

echo "🚀 Step 2: Setting up Zsh & Plugins..."
if [ ! -d "$HOME/.oh-my-zsh" ]; then
    echo "✨ Installing Oh My Zsh..."
    sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended
fi

ZSH_CUSTOM="$HOME/.oh-my-zsh/custom"

if [ ! -d "$ZSH_CUSTOM/plugins/zsh-autosuggestions" ]; then
    echo "✨ Installing zsh-autosuggestions..."
    git clone https://github.com/zsh-users/zsh-autosuggestions "$ZSH_CUSTOM/plugins/zsh-autosuggestions"
fi

if [ ! -d "$ZSH_CUSTOM/plugins/zsh-syntax-highlighting" ]; then
    echo "🎨 Installing zsh-syntax-highlighting..."
    git clone https://github.com/zsh-users/zsh-syntax-highlighting.git "$ZSH_CUSTOM/plugins/zsh-syntax-highlighting"
fi

echo "🔗 Step 3: Symlinking configuration files..."

# Function to safely symlink files
sync_file() {
    local src="$1"
    local dest="$2"
    
    if [ -e "$dest" ] && [ ! -L "$dest" ]; then
        echo "Backing up $dest to $dest.bak"
        mv "$dest" "$dest.bak"
    fi
    
    ln -sf "$src" "$dest"
}

sync_file "$DOTFILES_DIR/config/.zshrc" ~/.zshrc
sync_file "$DOTFILES_DIR/config/.vimrc" ~/.vimrc

mkdir -p ~/.config/ghostty
# Ghostty requires an absolute `command =` path, which differs by OS
# (/bin/zsh on macOS, /usr/bin/zsh on Linux, /opt/homebrew/bin/zsh, etc.).
# Render a copy instead of symlinking so the installed config always matches
# this machine, while keeping `command = ...` in the repo file as a default/template.
ZSH_PATH="$(command -v zsh)"
if [ -z "$ZSH_PATH" ]; then
    echo "⚠️  zsh not found in PATH, falling back to OS default"
    if [[ "$OSTYPE" == "darwin"* ]]; then
        ZSH_PATH="/bin/zsh"
    else
        ZSH_PATH="/usr/bin/zsh"
    fi
fi
if [ -L "$HOME/.config/ghostty/config" ]; then
    rm "$HOME/.config/ghostty/config"
elif [ -e "$HOME/.config/ghostty/config" ]; then
    echo "Backing up $HOME/.config/ghostty/config to $HOME/.config/ghostty/config.bak"
    mv "$HOME/.config/ghostty/config" "$HOME/.config/ghostty/config.bak"
fi
sed "s|^command *=.*|command = $ZSH_PATH|" "$DOTFILES_DIR/config/ghostty.conf" > "$HOME/.config/ghostty/config"
echo "👻 Ghostty config generated with command = $ZSH_PATH"

echo "Finished! Please restart your shell."
