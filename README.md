# Cross-platform dotfiles

Shell, editor, toolchain and host-package setup for **Windows 11**, **macOS**, and **Debian/Ubuntu/Arch**.

[mise](https://mise.jdx.dev) is the single control plane: `config/mise/config.toml` declares toolchains (`[tools]`) and host packages (`[bootstrap.packages]`). Windows uses Scoop underneath mise; macOS and Linux use Homebrew, apt, and pacman.

## Quick start

### Windows 11 (PowerShell 7)

```powershell
git clone https://github.com/leo-curtis/.dotfiles.git $HOME\.dotfiles
cd $HOME\.dotfiles

.\windows\snapshot.ps1 -Label pre-bootstrap   # record the machine first (read-only)
.\windows\bootstrap.ps1
```

`bootstrap.ps1` is re-runnable: existing files are backed up into `%LOCALAPPDATA%\dotfiles\backups` and recorded in an install journal, and the PowerShell profile gets a marked block.

### macOS / Linux

```bash
git clone https://github.com/leo-curtis/.dotfiles.git ~/.dotfiles
~/.dotfiles/bootstrap.sh
```

`--skip-packages` installs mise tools without host packages (no sudo).

## What gets installed

| Kind | Tools |
| :--- | :--- |
| Runtimes | Node 24, pnpm, Python 3.13, uv, Go 1.27, Temurin 25 (JDK) |
| Editors / agents | Neovim, Herdr, OpenCode |
| CLI | ripgrep, fd, fzf, jq, bat, eza, zoxide, starship, delta, lazygit, GitHub CLI |

Host packages use explicit manager prefixes:

- **Windows:** `scoop:git`, `scoop:nerd-fonts/JetBrainsMono-NF`
- **macOS:** `brew-cask:ghostty`, `brew-cask:font-jetbrains-mono-nerd-font`
- **Debian/Ubuntu:** git, zsh, curl, build-essential, fontconfig
- **Arch:** git, zsh, curl, base-devel, ghostty, ttf-jetbrains-mono-nerd

Neovim uses its bundled Tree-sitter parsers. Maven and Gradle are per-project (`mise use maven`).

Machine-specific extras go in `~/.config/mise/config.local.toml` (untracked), which mise merges over the shared config.

## Theme

`theme <name>` switches Windows Terminal, herdr and Neovim together; `theme list` shows the options. The choice is stored in `~/.config/theme`.

## Layout

```
bootstrap.sh                     macOS/Linux installer
teardown.sh                      macOS/Linux uninstaller
theme.sh                         macOS/Linux theme switch
config/mise/config.toml          shared toolchains + host packages
config/nvim/                     Neovim (lazy.nvim)
config/powershell/profile.ps1    PowerShell 7 profile payload
config/starship.toml             shared prompt
config/.zshrc                    shared zsh config
config/ghostty.conf              Ghostty template (zsh path rendered at install)
windows/bootstrap.ps1            Windows installer
windows/teardown.ps1             Windows uninstaller
windows/theme.ps1                Windows theme switch
windows/snapshot.ps1             machine snapshot
windows/windows-terminal.fragment.json
windows/lib/common.ps1           shared helpers (backup, journal, profile block)
```

## Undo

Windows:

```powershell
.\windows\teardown.ps1 -WhatIf   # preview
.\windows\teardown.ps1
```

Removes the managed profile block, Terminal fragment, config links (restoring backups), Scoop apps, mise and PATH entries. State is kept for inspection; `-PurgeState` deletes it.

macOS / Linux:

```bash
./teardown.sh --what-if   # preview
./teardown.sh
```

Reverses the install manifest, restoring backups and removing tools. Host packages stay with the system package manager.

## Design notes

- **Guest-safe:** the repo declares nothing machine-wide that needs a license, WSL, Docker, or an IDE. Extras stay local.
- **Backups are moves, not copies.** Every replaced file is moved into the state directory with an append-only journal entry, so teardown can put the original back.
- **Windows symlinks fall back to copies.** Without Developer Mode, bootstrap copies config files; teardown removes the copy and restores the backup.
- **Windows Terminal is extended with a fragment.** Set the "PowerShell 7 (dotfiles)" profile as default if you want it.
