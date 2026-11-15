# Path to your oh-my-zsh installation.
export ZSH="$HOME/.oh-my-zsh"

# Set your preferred theme
ZSH_THEME="robbyrussell"

# Activate your plugins (Syntax highlighting must be last)
plugins=(
  git
  zsh-autosuggestions
  zsh-syntax-highlighting
)

source $ZSH/oh-my-zsh.sh

# Ghostty Shell Integration
if [ -n "$GHOSTTY_RESOURCES_DIR" ]; then
    source "$GHOSTTY_RESOURCES_DIR/shell-integration/zsh/ghostty-integration"
fi

# Custom Aliases
alias ll="ls -la"
alias ..="cd .."

# Editor
export EDITOR='vim'

# Homebrew (macOS): make brew available in new shells
if [ -x /opt/homebrew/bin/brew ]; then
    eval "$(/opt/homebrew/bin/brew shellenv)"
elif [ -x /usr/local/bin/brew ]; then
    eval "$(/usr/local/bin/brew shellenv)"
fi

# Path
export PATH="$HOME/bin:/usr/local/bin:$PATH"
