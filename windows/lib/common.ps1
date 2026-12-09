# Shared helpers for windows/bootstrap.ps1 and windows/teardown.ps1.
# Dot-source this file; it only defines functions and paths.

$script:RepoRoot  = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$script:StateDir  = Join-Path $env:LOCALAPPDATA 'dotfiles'
$script:BackupDir = Join-Path $script:StateDir 'backups'
$script:StateFile = Join-Path $script:StateDir 'install-state.json'
$script:Utf8      = [System.Text.UTF8Encoding]::new($false)

function Write-Utf8 {
    param([string]$Path, [string]$Text)
    New-Item -ItemType Directory -Force -Path (Split-Path $Path -Parent) | Out-Null
    [System.IO.File]::WriteAllText($Path, $Text, $script:Utf8)
}

function Write-Step {
    param([string]$Message)
    Write-Host "==> $Message" -ForegroundColor Cyan
}

function Add-Journal {
    param(
        [Parameter(Mandatory)][string]$Event,
        [Parameter(Mandatory)][string]$Message,
        [hashtable]$Data = @{}
    )

    New-Item -ItemType Directory -Force -Path $script:StateDir | Out-Null
    $entry = [ordered]@{
        time    = (Get-Date -Format 'o')
        event   = $Event
        message = $Message
        host    = $env:COMPUTERNAME
        user    = $env:USERNAME
    }
    foreach ($k in $Data.Keys) { $entry[$k] = $Data[$k] }

    [System.IO.File]::AppendAllText(
        (Join-Path $script:StateDir 'journal.jsonl'),
        (($entry | ConvertTo-Json -Compress -Depth 6) + "`n"),
        $script:Utf8
    )
    [System.IO.File]::AppendAllText(
        (Join-Path $script:StateDir 'journal.md'),
        "## $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') - $Event`n`n- $Message`n`n",
        $script:Utf8
    )
}

function Get-InstallState {
    if (-not (Test-Path -LiteralPath $script:StateFile)) { return @() }
    $raw = Get-Content -LiteralPath $script:StateFile -Raw
    if (-not $raw.Trim()) { return @() }
    return @($raw | ConvertFrom-Json)
}

function Add-InstallState {
    param([hashtable]$Entry)
    $kept = @()
    foreach ($existing in @(Get-InstallState)) {
        if ($existing.target -eq $Entry.target -and $existing.kind -eq $Entry.kind) {
            if (-not $Entry.backup -and $existing.backup) { $Entry.backup = $existing.backup }
            if ($null -eq $Entry.created -and $existing.created) { $Entry.created = $existing.created }
        } else {
            $kept += $existing
        }
    }
    $kept += $Entry
    $json = ConvertTo-Json -InputObject @($kept) -Depth 6
    Write-Utf8 $script:StateFile $json
}

function Backup-Existing {
    param([Parameter(Mandatory)][string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { return $null }
    New-Item -ItemType Directory -Force -Path $script:BackupDir | Out-Null
    $safe = ($Path -replace '^[A-Za-z]:\\', '') -replace '[\\/:*?"<>|]', '_'
    $dest = Join-Path $script:BackupDir ("$safe." + (Get-Date -Format 'yyyyMMdd-HHmmss'))
    $n = 1
    while (Test-Path -LiteralPath $dest) {
        $dest = Join-Path $script:BackupDir ("$safe." + (Get-Date -Format 'yyyyMMdd-HHmmss') + "-$n")
        $n++
    }
    Move-Item -LiteralPath $Path -Destination $dest -Force
    return $dest
}

function Test-CanCreateSymlink {
    $probeDir = Join-Path $env:TEMP ("dotfiles-link-probe-" + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Force -Path $probeDir | Out-Null
    $target = Join-Path $probeDir 'target.txt'
    $link = Join-Path $probeDir 'link.txt'
    Set-Content -LiteralPath $target -Value 'probe'
    try {
        New-Item -ItemType SymbolicLink -Path $link -Target $target -ErrorAction Stop | Out-Null
        return $true
    } catch {
        return $false
    } finally {
        Remove-Item -LiteralPath $probeDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}

function Test-ContentEqual {
    param(
        [Parameter(Mandatory)][string]$Source,
        [Parameter(Mandatory)][string]$Destination
    )

    $src = Get-Item -LiteralPath $Source -Force
    $dst = Get-Item -LiteralPath $Destination -Force
    if ($src.PSIsContainer -ne $dst.PSIsContainer) { return $false }

    if (-not $src.PSIsContainer) {
        return (Get-FileHash -LiteralPath $Source -Algorithm SHA256).Hash -eq
               (Get-FileHash -LiteralPath $Destination -Algorithm SHA256).Hash
    }

    $srcFiles = @(Get-ChildItem -LiteralPath $Source -Recurse -File -Force)
    $dstFiles = @(Get-ChildItem -LiteralPath $Destination -Recurse -File -Force)
    if ($srcFiles.Count -ne $dstFiles.Count) { return $false }

    foreach ($file in $srcFiles) {
        $relative = $file.FullName.Substring($Source.Length).TrimStart('\')
        $other = Join-Path $Destination $relative
        if (-not (Test-Path -LiteralPath $other)) { return $false }
        if ((Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash -ne
            (Get-FileHash -LiteralPath $other -Algorithm SHA256).Hash) { return $false }
    }
    return $true
}

function Install-ConfigLink {
    param(
        [Parameter(Mandatory)][string]$Source,
        [Parameter(Mandatory)][string]$Destination
    )

    if (-not (Test-Path -LiteralPath $Source)) {
        throw "source does not exist: $Source"
    }

    $managed = @(Get-InstallState) |
        Where-Object { $_.target -eq $Destination } |
        Select-Object -Last 1

    $backup = $null
    if (Test-Path -LiteralPath $Destination) {
        $item = Get-Item -LiteralPath $Destination -Force
        $targets = @($item.Target)
        if ($item.LinkType -and ($targets -contains $Source)) {
            Write-Step "already linked: $Destination"
            return @{ target = $Destination; source = $Source; kind = 'symlink'; backup = $null; unchanged = $true }
        }
        if (Test-ContentEqual -Source $Source -Destination $Destination) {
            Write-Step "already up to date: $Destination"
            $kind = if ($managed) { $managed.kind } else { 'copy' }
            return @{ target = $Destination; source = $Source; kind = $kind; backup = $managed.backup; unchanged = $true }
        }
        if ($managed) {
            # This is a copy bootstrap made earlier; keep the ORIGINAL pre-bootstrap
            # backup and just refresh the copy.
            $backup = $managed.backup
            Remove-Item -LiteralPath $Destination -Recurse -Force
        } else {
            $backup = Backup-Existing -Path $Destination
            Write-Step "backed up $Destination -> $backup"
        }
    }

    New-Item -ItemType Directory -Force -Path (Split-Path $Destination -Parent) | Out-Null

    $kind = 'copy'
    try {
        New-Item -ItemType SymbolicLink -Path $Destination -Target $Source -ErrorAction Stop | Out-Null
        $kind = 'symlink'
    } catch {
        if (Test-Path -LiteralPath $Source -PathType Container) {
            Copy-Item -LiteralPath $Source -Destination $Destination -Recurse -Force
        } else {
            Copy-Item -LiteralPath $Source -Destination $Destination -Force
        }
    }

    Write-Step "$kind $Destination -> $Source"
    return @{ target = $Destination; source = $Source; kind = $kind; backup = $backup; unchanged = $false }
}

function Set-ManagedBlock {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][string]$Begin,
        [Parameter(Mandatory)][string]$End,
        [Parameter(Mandatory)][string]$Content
    )

    $existed = Test-Path -LiteralPath $Path
    $existing = if ($existed) { Get-Content -LiteralPath $Path -Raw } else { '' }
    $block = "$Begin`n$Content`n$End"
    $pattern = [regex]::Escape($Begin) + '(?s).*?' + [regex]::Escape($End)

    if ($existing -match $pattern) {
        $new = [regex]::Replace($existing, $pattern, $block)
    } elseif ($existing.Trim()) {
        $new = $existing.TrimEnd() + "`n`n" + $block + "`n"
    } else {
        $new = $block + "`n"
    }

    New-Item -ItemType Directory -Force -Path (Split-Path $Path -Parent) | Out-Null
    [System.IO.File]::WriteAllText($Path, $new, $script:Utf8)

    return @{ target = $Path; kind = 'block'; created = (-not $existed); begin = $Begin; end = $End }
}

function Remove-ManagedBlock {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][string]$Begin,
        [Parameter(Mandatory)][string]$End
    )

    if (-not (Test-Path -LiteralPath $Path)) { return }
    $existing = Get-Content -LiteralPath $Path -Raw
    $pattern = [regex]::Escape($Begin) + '(?s).*?' + [regex]::Escape($End)
    $new = [regex]::Replace($existing, $pattern, '').Trim()

    if ($new) {
        [System.IO.File]::WriteAllText($Path, "$new`n", $script:Utf8)
    } else {
        Remove-Item -LiteralPath $Path -Force
    }
}

function Add-UserPathEntry {
    param([Parameter(Mandatory)][string]$Directory)
    $current = [Environment]::GetEnvironmentVariable('PATH', 'User')
    $entries = @(($current -split ';') | Where-Object { $_ })
    if ($entries -notcontains $Directory) {
        $entries += $Directory
        [Environment]::SetEnvironmentVariable('PATH', ($entries -join ';'), 'User')
        Add-Journal -Event 'path-add' -Message "Added $Directory to user PATH"
    }
}

function Remove-UserPathEntry {
    param([Parameter(Mandatory)][string]$Directory)
    $current = [Environment]::GetEnvironmentVariable('PATH', 'User')
    if ($null -eq $current) { return }
    $entries = @(($current -split ';') | Where-Object { $_ -and ($_ -ne $Directory) })
    [Environment]::SetEnvironmentVariable('PATH', ($entries -join ';'), 'User')
    Add-Journal -Event 'path-remove' -Message "Removed $Directory from user PATH"
}
