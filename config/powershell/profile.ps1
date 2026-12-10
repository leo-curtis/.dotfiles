# Dotfiles PowerShell profile.
# Installed by windows/bootstrap.ps1 as a dot-source block inside
# $PROFILE.CurrentUserAllHosts, so an existing profile is never overwritten.

$env:EDITOR = 'nvim'
$env:VISUAL = 'nvim'
$env:FZF_DEFAULT_OPTS = '--height 50% --layout=reverse --border'

# User-scope install locations first: mise and Scoop live here, and a shell
# started before those PATH entries were registered still needs to find them.
$env:PATH = "$HOME\.local\bin;$HOME\scoop\shims;$env:PATH"

# --- toolchain activation ---------------------------------------------------
# Run first: mise puts the selected tools (starship, zoxide, nvim, ...) on PATH,
# so the prompt and zoxide blocks below can actually find them in a fresh shell.
# mise reads ~/.config/mise/config.toml.
if (Get-Command mise -ErrorAction SilentlyContinue) {
    (& mise activate pwsh) | Out-String | Invoke-Expression
}

# --- prompt -----------------------------------------------------------------
if (Get-Command starship -ErrorAction SilentlyContinue) {
    $env:STARSHIP_CONFIG = Join-Path $HOME '.config\starship.toml'
    (& starship init powershell) | Out-String | Invoke-Expression
}

# --- zoxide -----------------------------------------------------------------
if (Get-Command zoxide -ErrorAction SilentlyContinue) {
    (& zoxide init powershell) | Out-String | Invoke-Expression
}

# --- readline ---------------------------------------------------------------
if (Get-Module -ListAvailable PSReadLine) {
    try {
        Set-PSReadLineOption -PredictionSource History
        Set-PSReadLineOption -HistorySearchCursorMovesToEnd
        Set-PSReadLineKeyHandler -Key UpArrow -Function HistorySearchBackward
        Set-PSReadLineKeyHandler -Key DownArrow -Function HistorySearchForward
    } catch {
        # older PSReadLine builds do not support every option
    }
}

# --- theme switcher ---------------------------------------------------------
# One switch for Windows Terminal, herdr and Neovim. See windows/theme.ps1.
$global:DotfilesRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
function theme {
    & (Join-Path $global:DotfilesRoot 'windows\theme.ps1') @args
}

# --- navigation -------------------------------------------------------------
function ll { eza --long --all --git --group-directories-first @args }
function la { eza --all --group-directories-first @args }
function lt { eza --tree --level=2 @args }
function .. { Set-Location .. }
function ... { Set-Location ..\.. }
function g { git @args }
function lg { lazygit @args }
function v { nvim @args }

# Neovim only: keep the old vim/vi muscle memory working.
Set-Alias -Name vim -Value nvim -Scope Global
Set-Alias -Name vi  -Value nvim -Scope Global

# --- quality of life --------------------------------------------------------
Set-Alias -Name which -Value Get-Command
$PSDefaultParameterValues['Out-File:Encoding'] = 'utf8'
