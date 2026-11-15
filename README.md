# Cross-Platform Dotfiles & Development Environment

An automated, unified configuration script for managing shell preferences, system settings, and development tools across **macOS** and **Linux** 

Inspired by other dotfile repos from Mathias Bynens and Adam Elmore, this setup uses a central bootstrap script to auto-detect the operating system, symlink configuration files, and install a set of development tools.

---

## Installation

To set up a brand new machine from scratch, open your terminal and run the following command. It will clone the repository to your home directory and execute the installer:

```bash
git clone https://github.com/leo-curtis/.dotfiles ~/.dotfiles \
  && chmod +x ~/.dotfiles/bootstrap.sh \
  && ~/.dotfiles/bootstrap.sh
```

Existing configuration files are backed up to `<file>.bak.<YYYYMMDD-HHMMSS>` before being replaced; earlier backups are never overwritten.

---

## Included Stack & Applications

The bootstrap script automatically configures your workspace and provisions the following software stack based on your runtime environment:

### Core Configuration
* **Shell Framework:** [Oh My Zsh](https://github.com/ohmyzsh/ohmyzsh/) (managed via unattended installation).
* **Zsh Plugins:** `zsh-autosuggestions` and `zsh-syntax-highlighting` auto-cloned into custom plugin directories.
* **Vim Setup:** A lightweight, portable, plugin-free vim configuration. See [config/vim-keybindings.md](config/vim-keybindings.md) for the full keymap reference.
* **Ghostty Terminal:** `config/ghostty.conf` is a template; the installer renders it into `~/.config/ghostty/config` with the local `zsh` path, so the same file works on macOS and Linux.

### Operating System Provisions

| Application / Package | macOS (Homebrew) | Debian/Ubuntu (apt) | Arch Linux (pacman) |
| :--- | :---: | :---: | :---: |
| **Git** & **Zsh** | ✅ (preinstalled) | ✅ (`git`, `zsh`) | ✅ (`git`, `zsh`) |
| **Curl** & **Build Tools** | ✅ (preinstalled) | ✅ (`build-essential`) | ✅ (`base-devel`) |
| **Vim** | ✅ (Homebrew) | ✅ (`vim`) | ✅ (`vim`) |
| **Ghostty Terminal** | ✅ (Homebrew Cask) | ⚠️ Debian 13+ only | ✅ (Extra Repo) |
| **JetBrainsMono Nerd Font** | ✅ (Homebrew Cask) | ✅ (downloaded to `~/.local/share/fonts`) | ✅ (`ttf-jetbrains-mono-nerd`) |
| **OpenCode AI IDE** | ✅ (`anomalyco/tap`) | ✅ (Curl Script) | ✅ (Curl Script) |

> **Note:** Ghostty is not packaged in Ubuntu's official repositories. On Ubuntu the installer skips it and reports it at the end; install Ghostty from [ghostty.org](https://ghostty.org/docs/install/binary#ubuntu) (PPA) and re-run the installer. Any package that fails to install is reported instead of aborting the whole setup.

---
