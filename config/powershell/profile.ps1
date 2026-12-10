# PowerShell 7 profile payload, dot-sourced by windows/bootstrap.ps1.

$env:EDITOR = 'nvim'
$env:VISUAL = 'nvim'
$env:FZF_DEFAULT_OPTS = '--height 50% --layout=reverse --border'

# User-scope install locations first: mise and Scoop live here, and a shell
# started before those PATH entries were registered still needs to find them.
$env:PATH = "$HOME\.local\bin;$HOME\scoop\shims;$env:PATH"

# mise must run first so starship and zoxide below can find their binaries.
if (Get-Command mise -ErrorAction SilentlyContinue) {
    (& mise activate pwsh) | Out-String | Invoke-Expression
}

if (Get-Command starship -ErrorAction SilentlyContinue) {
    $env:STARSHIP_CONFIG = Join-Path $HOME '.config\starship.toml'
    (& starship init powershell) | Out-String | Invoke-Expression
}

if (Get-Command zoxide -ErrorAction SilentlyContinue) {
    (& zoxide init powershell) | Out-String | Invoke-Expression
}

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

$global:DotfilesRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
function theme {
    & (Join-Path $global:DotfilesRoot 'windows\theme.ps1') @args
}

function ll { eza --long --all --git --group-directories-first @args }
function la { eza --all --group-directories-first @args }
function lt { eza --tree --level=2 @args }
function .. { Set-Location .. }
function ... { Set-Location ..\.. }
function g { git @args }
function lg { lazygit @args }
function v { nvim @args }

Set-Alias -Name vim -Value nvim -Scope Global
Set-Alias -Name vi  -Value nvim -Scope Global
Set-Alias -Name which -Value Get-Command
$PSDefaultParameterValues['Out-File:Encoding'] = 'utf8'
