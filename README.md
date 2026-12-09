# Cross-platform dotfiles

One place to manage shells, editors, toolchains, and host packages on **Windows 11 (native)**, **macOS**, and **Debian/Ubuntu/Arch**.

[mise](https://mise.jdx.dev) is the single control plane: `config/mise/config.toml` declares both toolchains (`[tools]`) and machine packages (`[bootstrap.packages]`). On Windows, Scoop is the package manager underneath mise. On macOS and Linux, mise drives Homebrew, apt, and pacman.

No oh-my-zsh, no chezmoi, no vim — custom zsh, our own bootstrap scripts, and Neovim everywhere.

---

## Quick start

### Windows 11 (PowerShell 7)

```powershell
git clone https://github.com/leo-curtis/.dotfiles.git $HOME\dotfiles
cd $HOME\dotfiles

# 1. Record what is already on the machine (read-only)
.\windows\snapshot.ps1 -Label pre-bootstrap

# 2. Install mise, Scoop, configs, then everything in config.toml
.\windows\bootstrap.ps1
```

`bootstrap.ps1` is re-runnable. Existing files are backed up into `%LOCALAPPDATA%\dotfiles\backups` and recorded in an install journal; the PowerShell profile gets a marked block instead of being overwritten.

### macOS / Linux

```bash
git clone https://github.com/leo-curtis/.dotfiles.git ~/.dotfiles
chmod +x ~/.dotfiles/bootstrap.sh
~/.dotfiles/bootstrap.sh
```

---

## What gets installed

| Kind | Tools |
| :--- | :--- |
| Runtimes | Node 24, pnpm, Python 3.13, uv, Go 1.27, Temurin 25 (JDK) |
| Editors / agents | Neovim, Herdr, OpenCode |
| CLI | ripgrep, fd, fzf, jq, bat, eza, zoxide, starship, delta, lazygit, GitHub CLI |

Host packages are declared with explicit manager prefixes so mise never silently falls back to winget:

- **Windows:** `scoop:git`, `scoop:nerd-fonts/JetBrainsMono-NF`
- **macOS:** `brew-cask:ghostty`, `brew-cask:font-jetbrains-mono-nerd-font`
- **Debian/Ubuntu:** git, zsh, curl, build-essential, fontconfig
- **Arch:** git, zsh, curl, base-devel, ghostty, ttf-jetbrains-mono-nerd

No cmake, ninja, or C/C++ compiler is installed. Neovim uses its bundled prebuilt Tree-sitter parsers; `nvim-treesitter` is intentionally absent because it compiles parsers locally. Maven and Gradle are per-project (`mise use maven`).

Machine-specific extras belong in `~/.config/mise/config.local.toml` (untracked), which mise merges over the shared config.

---

## Layout

```
bootstrap.sh                     macOS/Linux installer
config/mise/config.toml          shared toolchains + host packages
config/nvim/init.lua             Neovim (lazy.nvim)
config/powershell/profile.ps1    PowerShell 7 profile payload
config/starship.toml             shared prompt
config/.zshrc                    shared zsh config
config/ghostty.conf              Ghostty template (zsh path rendered at install)
windows/bootstrap.ps1            Windows installer
windows/teardown.ps1             Windows uninstaller
windows/snapshot.ps1             pre-install machine snapshot
windows/windows-terminal.fragment.json
windows/lib/common.ps1           shared helpers (backup, journal, profile block)
```

---

## Undo

Windows:

```powershell
.\windows\teardown.ps1 -WhatIf   # preview
.\windows\teardown.ps1           # remove configs, Scoop apps, mise, PATH entries
```

This removes the managed profile block, the Terminal fragment, the config links (restoring backups), runs `scoop uninstall scoop -p` and `mise implode --yes`, and keeps the state directory for inspection. `-PurgeState` deletes that too.

Unix is best-effort by nature (apt/pacman cannot be reversed declaratively): remove the symlinks, then `mise implode --yes`, and uninstall host packages with the system package manager.

---

## Design notes

- **Guest-safe:** nothing in the repo declares machine-wide dev tools that need a license, WSL, Docker, or an IDE. Extras stay local.
- **Backups are moves, not copies.** Every replaced file is moved into the state directory with an append-only journal entry, so teardown can put the original back.
- **Windows symlinks fall back to copies.** When Developer Mode is off, bootstrap copies `config.toml` instead of linking it; teardown still removes the copy and restores the backup.
- **Windows Terminal is extended with a fragment**, never rewritten. Set the new "PowerShell 7 (dotfiles)" profile as default manually if you want it.
