<#
.SYNOPSIS
    Remove everything windows/bootstrap.ps1 installed, restoring backups.

.DESCRIPTION
    Reverses the install journal written by bootstrap.ps1:
      - removes the managed PowerShell profile block
      - removes the Windows Terminal fragment
      - removes managed config links/copies and restores any backups
      - runs `scoop uninstall scoop -p` (all Scoop apps, user scope)
      - runs `mise implode --yes` (tools, data, CLI; keeps the config dir)
      - prunes the PATH entries bootstrap added

    The machine snapshot (snapshots/, journal) is kept unless -PurgeState.

    Do not run this while the current shell depends on tools it will delete.
    Open a plain Windows PowerShell 5.1 / pwsh session first.

.PARAMETER KeepPackages
    Only remove configs/profile/fragment. Leave mise and Scoop installed.

.PARAMETER PurgeState
    Also delete %LOCALAPPDATA%\dotfiles (journal, snapshots, backups).

.EXAMPLE
    .\windows\teardown.ps1 -WhatIf
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [switch]$KeepPackages,
    [switch]$PurgeState
)

$ErrorActionPreference = 'Continue'
. (Join-Path $PSScriptRoot 'lib\common.ps1')

$beginMarker = '# >>> dotfiles >>>'
$endMarker = '# <<< dotfiles <<<'

if (-not $WhatIfPreference) {
    Add-Journal -Event 'teardown-start' -Message 'Windows teardown started' -Data @{
        keepPackages = [bool]$KeepPackages
        purgeState   = [bool]$PurgeState
    }
}

# ---------------------------------------------------------------- configs
$entries = @(Get-InstallState)
[array]::Reverse($entries)

foreach ($entry in $entries) {
    switch ($entry.kind) {
        'block' {
            if ($PSCmdlet.ShouldProcess($entry.target, 'Remove managed profile block')) {
                Remove-ManagedBlock -Path $entry.target -Begin $beginMarker -End $endMarker
                Write-Step "removed profile block from $($entry.target)"
            }
        }
        { $_ -in 'symlink', 'copy' } {
            if ($PSCmdlet.ShouldProcess($entry.target, 'Remove managed config')) {
                if (Test-Path -LiteralPath $entry.target) {
                    Remove-Item -LiteralPath $entry.target -Recurse -Force
                    Write-Step "removed $($entry.target)"
                }
                if ($entry.backup -and (Test-Path -LiteralPath $entry.backup)) {
                    Move-Item -LiteralPath $entry.backup -Destination $entry.target -Force
                    Write-Step "restored $($entry.target) from backup"
                }
            }
        }
        'fragment' {
            if ($PSCmdlet.ShouldProcess($entry.target, 'Remove Terminal fragment')) {
                $dir = Split-Path $entry.target -Parent
                if (Test-Path -LiteralPath $dir) {
                    Remove-Item -LiteralPath $dir -Recurse -Force
                    Write-Step "removed fragment $dir"
                }
                if ($entry.backup -and (Test-Path -LiteralPath $entry.backup)) {
                    New-Item -ItemType Directory -Force -Path $dir | Out-Null
                    Move-Item -LiteralPath $entry.backup -Destination $entry.target -Force
                    Write-Step "restored fragment backup"
                }
            }
        }
        default {
            Write-Warning "unknown install-state entry kind '$($entry.kind)' for $($entry.target)"
        }
    }
}

# ---------------------------------------------------------------- packages
if (-not $KeepPackages) {
    if (Get-Command scoop -ErrorAction SilentlyContinue) {
        if ($PSCmdlet.ShouldProcess('scoop', 'Uninstall Scoop and every app (user scope, purge persist)')) {
            Write-Step 'scoop uninstall scoop -p'
            & scoop uninstall scoop -p
            Add-Journal -Event 'scoop-removed' -Message 'scoop uninstall scoop -p finished'
        }
    }

    # Scoop normally cleans these up; remove leftovers defensively.
    if ($PSCmdlet.ShouldProcess('User PATH', 'Remove Scoop entries')) {
        Remove-UserPathEntry (Join-Path $HOME 'scoop\shims')
        Remove-UserPathEntry (Join-Path $HOME 'scoop')
    }

    if (Get-Command mise -ErrorAction SilentlyContinue) {
        if ($PSCmdlet.ShouldProcess('mise', 'Remove mise CLI, tools and data (config dir kept)')) {
            Write-Step 'mise implode --yes'
            & mise implode --yes
            Add-Journal -Event 'mise-removed' -Message 'mise implode --yes finished'
        }
    }

    if ($PSCmdlet.ShouldProcess('User PATH', 'Remove mise bin entry')) {
        Remove-UserPathEntry (Join-Path $HOME '.local\bin')
    }
}

# ---------------------------------------------------------------- state
if ($PurgeState) {
    if ($PSCmdlet.ShouldProcess($script:StateDir, 'Delete dotfiles state (journal, snapshots, backups)')) {
        Remove-Item -LiteralPath $script:StateDir -Recurse -Force
        Write-Step "deleted $script:StateDir"
    }
} elseif (-not $WhatIfPreference) {
    Add-Journal -Event 'teardown-complete' -Message 'Teardown finished; state and snapshots retained'
}

# ---------------------------------------------------------------- report
Write-Host ''
Write-Step 'Remaining check'
foreach ($cmd in 'mise', 'scoop', 'node', 'pnpm', 'nvim', 'git', 'java', 'python') {
    $c = Get-Command $cmd -ErrorAction SilentlyContinue
    if ($c) { Write-Host ("  {0,-8} {1}" -f $cmd, $c.Source) } else { Write-Host ("  {0,-8} -" -f $cmd) }
}
Write-Host ''
Write-Host 'Done. Open a new terminal for the PATH changes to take effect.' -ForegroundColor Green
