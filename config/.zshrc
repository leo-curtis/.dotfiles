# Shared zsh config for macOS and Linux. Windows uses PowerShell 7.
# No oh-my-zsh: only plain setopt + two cloned plugins + Starship.

export EDITOR=nvim
export VISUAL=nvim
export PAGER=less

# User-scope install locations first: mise lives here, and the prompt/zoxide
# blocks below need the tool bins mise adds when it activates.
export PATH="$HOME/bin:$HOME/.local/bin:$PATH"

# --- history ---------------------------------------------------------------
HISTFILE="$HOME/.zsh_history"
HISTSIZE=10000
SAVEHIST=10000
setopt APPEND_HISTORY SHARE_HISTORY HIST_IGNORE_DUPS HIST_IGNORE_SPACE
setopt EXTENDED_HISTORY

# --- behaviour -------------------------------------------------------------
setopt AUTO_CD AUTO_PUSHD PUSHD_IGNORE_DUPS INTERACTIVE_COMMENTS PROMPT_SUBST
setopt NO_BEEP

# --- completion ------------------------------------------------------------
mkdir -p "${XDG_CACHE_HOME:-$HOME/.cache}/zsh"
autoload -Uz compinit
compinit -d "${XDG_CACHE_HOME:-$HOME/.cache}/zsh/zcompdump"
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}' 'r:|=*' 'l:|=* r:|=*'
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"

# --- line editor -----------------------------------------------------------
bindkey -e
bindkey '^p' history-search-backward
bindkey '^n' history-search-forward

# --- plugins (cloned by bootstrap.sh; syntax highlighting must load last) ---
ZSH_PLUGINS="${XDG_DATA_HOME:-$HOME/.local/share}/zsh/plugins"
if [ -f "$ZSH_PLUGINS/zsh-autosuggestions/zsh-autosuggestions.zsh" ]; then
    source "$ZSH_PLUGINS/zsh-autosuggestions/zsh-autosuggestions.zsh"
fi

# --- toolchains ------------------------------------------------------------
# First, so the prompt and zoxide blocks can find the mise-managed binaries.
if command -v mise >/dev/null 2>&1; then
    eval "$(mise activate zsh)"
fi

# --- prompt ----------------------------------------------------------------
if command -v starship >/dev/null 2>&1; then
    export STARSHIP_CONFIG="$HOME/.config/starship.toml"
    eval "$(starship init zsh)"
fi

# --- zoxide -----------------------------------------------------------------
if command -v zoxide >/dev/null 2>&1; then
    eval "$(zoxide init zsh)"
fi

# --- aliases ---------------------------------------------------------------
if command -v eza >/dev/null 2>&1; then
    alias ls='eza --group-directories-first'
    alias ll='eza --long --all --git --group-directories-first'
    alias la='eza --all --group-directories-first'
    alias lt='eza --tree --level=2'
else
    alias ls='ls --color=auto'
    alias ll='ls -lah'
    alias la='ls -A'
fi
alias ..='cd ..'
alias ...='cd ../..'
alias g='git'
alias lg='lazygit'
alias v='nvim'
# Neovim only: keep the old vim/vi muscle memory working.
alias vim='nvim'
alias vi='nvim'

# --- terminal integration --------------------------------------------------
if [ -n "$GHOSTTY_RESOURCES_DIR" ]; then
    source "$GHOSTTY_RESOURCES_DIR/shell-integration/zsh/ghostty-integration"
fi

# Homebrew (macOS) for interactive shells
if [ -x /opt/homebrew/bin/brew ]; then
    eval "$(/opt/homebrew/bin/brew shellenv)"
elif [ -x /usr/local/bin/brew ]; then
    eval "$(/usr/local/bin/brew shellenv)"
fi

if [ -f "$ZSH_PLUGINS/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh" ]; then
    source "$ZSH_PLUGINS/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"
fi
