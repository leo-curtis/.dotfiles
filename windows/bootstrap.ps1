<#
.SYNOPSIS
    Install the dotfiles stack on native Windows.

.DESCRIPTION
    Installs mise (official PowerShell installer), Scoop (user scope), links the
    shared configs, adds the PowerShell profile block and the Windows Terminal
    fragment, then runs `mise bootstrap --yes` to install packages and tools.

    Re-running is safe: existing managed links are detected, existing files are
    backed up once, and the managed profile block is replaced in place.

.PARAMETER SkipTools
    Link configs and install mise/Scoop, but do not run `mise bootstrap`.

.PARAMETER DryRun
    Print what would happen without changing anything.

.EXAMPLE
    .\windows\bootstrap.ps1

.EXAMPLE
    .\windows\bootstrap.ps1 -SkipTools
#>
[CmdletBinding()]
param(
    [switch]$SkipTools,
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'lib\common.ps1')

# A fresh shell inherits whatever PATH its parent had. Put the user-scope
# install locations first so `Get-Command mise/scoop` sees installs from a
# previous run, and re-running bootstrap never invokes the installers again.
$env:PATH = "$HOME\scoop\shims;$HOME\.local\bin;$env:PATH"

$beginMarker = '# >>> dotfiles >>>'
$endMarker = '# <<< dotfiles <<<'

function Invoke-IfNotDry {
    param([scriptblock]$Body)
    if ($DryRun) {
        Write-Host "  [dry-run] $Body"
    } else {
        & $Body
    }
}

if ($DryRun) {
    Write-Step 'DRY RUN - nothing will be changed'
}

Write-Step "snapshot first, if you have not already: .\windows\snapshot.ps1"
Add-Journal -Event 'bootstrap-start' -Message 'Windows bootstrap started' -Data @{
    dryRun     = [bool]$DryRun
    skipTools  = [bool]$SkipTools
    repo       = $script:RepoRoot
    powershell = $PSVersionTable.PSVersion.ToString()
}

# ---------------------------------------------------------------- mise
if (-not (Get-Command mise -ErrorAction SilentlyContinue)) {
    Write-Step 'Installing mise (https://mise.run/powershell)'
    Invoke-IfNotDry { Invoke-RestMethod https://mise.run/powershell | Invoke-Expression }
} else {
    Write-Step "mise already installed: $((Get-Command mise).Source)"
}
$env:PATH = "$HOME\.local\bin;$env:PATH"

# ---------------------------------------------------------------- scoop
if (-not (Get-Command scoop -ErrorAction SilentlyContinue)) {
    Write-Step 'Installing Scoop (user scope)'
    Invoke-IfNotDry { Invoke-RestMethod https://get.scoop.sh | Invoke-Expression }
} else {
    Write-Step "Scoop already installed: $((Get-Command scoop).Source)"
}
$env:PATH = "$HOME\scoop\shims;$env:PATH"

if (-not $DryRun -and -not (Get-Command mise -ErrorAction SilentlyContinue)) {
    throw 'mise is still not on PATH; open a new terminal and re-run.'
}
if (-not $DryRun -and -not (Get-Command scoop -ErrorAction SilentlyContinue)) {
    throw 'scoop is still not on PATH; open a new terminal and re-run.'
}

# ---------------------------------------------------------------- configs
$links = @(
    @{ source = Join-Path $script:RepoRoot 'config\mise\config.toml';    dest = Join-Path $HOME '.config\mise\config.toml' },
    @{ source = Join-Path $script:RepoRoot 'config\nvim';                 dest = Join-Path $env:LOCALAPPDATA 'nvim' },
    @{ source = Join-Path $script:RepoRoot 'config\starship.toml';        dest = Join-Path $HOME '.config\starship.toml' }
)

foreach ($link in $links) {
    Write-Step "Linking $($link.dest)"
    if ($DryRun) {
        Write-Host "  [dry-run] $($link.source) -> $($link.dest)"
        continue
    }
    $entry = Install-ConfigLink -Source $link.source -Destination $link.dest
    Add-InstallState -Entry $entry
}

# ---------------------------------------------------------------- profile
$profilePath = $PROFILE.CurrentUserAllHosts
$profileSource = Join-Path $script:RepoRoot 'config\powershell\profile.ps1'
Write-Step "Adding managed block to $profilePath"
if ($DryRun) {
    Write-Host "  [dry-run] dot-source $profileSource"
} else {
    $entry = Set-ManagedBlock -Path $profilePath -Begin $beginMarker -End $endMarker -Content @"
. "$profileSource"
"@
    Add-InstallState -Entry $entry
    Add-Journal -Event 'profile-block' -Message "Managed block written to $profilePath"
}

# ---------------------------------------------------------------- terminal
$fragmentDir = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows Terminal\Fragments\dotfiles'
$fragmentDest = Join-Path $fragmentDir 'dotfiles.json'
$fragmentSource = Join-Path $script:RepoRoot 'windows\windows-terminal.fragment.json'
Write-Step "Installing Terminal fragment $fragmentDest"
if ($DryRun) {
    Write-Host "  [dry-run] copy $fragmentSource"
} elseif (Test-Path -LiteralPath $fragmentDir) {
    $backup = Backup-Existing -Path $fragmentDir
    New-Item -ItemType Directory -Force -Path $fragmentDir | Out-Null
    Copy-Item -LiteralPath $fragmentSource -Destination $fragmentDest -Force
    Add-InstallState -Entry @{ target = $fragmentDest; kind = 'fragment'; source = $fragmentSource; backup = $backup }
} else {
    New-Item -ItemType Directory -Force -Path $fragmentDir | Out-Null
    Copy-Item -LiteralPath $fragmentSource -Destination $fragmentDest -Force
    Add-InstallState -Entry @{ target = $fragmentDest; kind = 'fragment'; source = $fragmentSource; backup = $null }
}

# ---------------------------------------------------------------- bootstrap
if (-not $SkipTools) {
    Write-Step 'mise bootstrap --yes (packages, then tools)'
    if ($DryRun) {
        Write-Host '  [dry-run] mise bootstrap --yes'
    } else {
        $miseConfig = Join-Path $HOME '.config\mise\config.toml'
        & mise trust $miseConfig 2>$null | Out-Null
        & mise bootstrap --yes
        if ($LASTEXITCODE -ne 0) {
            throw "mise bootstrap failed with exit $LASTEXITCODE"
        }
        Add-Journal -Event 'mise-bootstrap' -Message 'mise bootstrap completed'
    }
}

# ---------------------------------------------------------------- verify
if (-not $DryRun) {
    Write-Step 'Verifying'
    # Non-interactive sessions have not run the profile yet; activate mise so
    # the tools that were just installed are on PATH for these checks.
    if (Get-Command mise -ErrorAction SilentlyContinue) {
        (& mise activate pwsh) | Out-String | Invoke-Expression
    }
    $checks = [ordered]@{
        'mise'    = 'mise --version'
        'node'    = 'node -v'
        'pnpm'    = 'pnpm -v'
        'python'  = 'python -V'
        'go'      = 'go version'
        'java'    = 'java -version'
        'nvim'    = 'nvim --version'
        'git'     = 'git --version'
        'rg'      = 'rg --version'
        'starship'= 'starship --version'
        'herdr'   = 'herdr --version'
        'opencode'= 'opencode --version'
    }
    $report = foreach ($name in $checks.Keys) {
        $cmd = $checks[$name]
        try {
            $out = Invoke-Expression "$cmd 2>&1" | Select-Object -First 1
            "{0,-9} {1}" -f $name, $out
        } catch {
            "{0,-9} MISSING ({1})" -f $name, $_.Exception.Message
        }
    }
    $report | ForEach-Object { Write-Host "  $_" }
    Write-Utf8 (Join-Path $script:StateDir 'last-verify.txt') ($report -join "`n")

    Write-Step 'mise doctor'
    & mise doctor 2>&1 | Tee-Object -FilePath (Join-Path $script:StateDir 'mise-doctor.txt') | Out-Host

    Add-Journal -Event 'bootstrap-complete' -Message 'Windows bootstrap finished'
}

Write-Host ''
Write-Host 'Done. Open a new terminal (or run `. $PROFILE`) before cleaning up anything.' -ForegroundColor Green
