<#
.SYNOPSIS
    Capture the pre-bootstrap state of a Windows machine.

.DESCRIPTION
    Writes a timestamped, read-only snapshot of everything needed to audit or
    reverse the dotfiles bootstrap later: package inventories, registry
    uninstall keys, PATH and environment variables, config files we may touch,
    and a system summary.

    Nothing on the machine is modified. The only side effects are files under
    -StateDir and, when run elevated with System Restore enabled, a restore
    point.

.PARAMETER StateDir
    Persistent state root. Defaults to %LOCALAPPDATA%\dotfiles.

.PARAMETER Label
    Optional label appended to the snapshot folder name.

.PARAMETER SkipRestorePoint
    Do not attempt to create a System Restore checkpoint.

.EXAMPLE
    .\windows\snapshot.ps1

.EXAMPLE
    .\windows\snapshot.ps1 -Label pre-cleanup
#>
[CmdletBinding()]
param(
    [string]$StateDir = (Join-Path $env:LOCALAPPDATA 'dotfiles'),
    [string]$Label,
    [switch]$SkipRestorePoint
)

$ErrorActionPreference = 'Continue'
$script:Errors = [System.Collections.Generic.List[string]]::new()
$script:Utf8 = [System.Text.UTF8Encoding]::new($false)

function Write-Utf8 {
    param([string]$Path, [string]$Text)
    $dir = Split-Path -Parent $Path
    if ($dir -and -not (Test-Path -LiteralPath $dir)) {
        New-Item -ItemType Directory -Force -Path $dir | Out-Null
    }
    [System.IO.File]::WriteAllText($Path, $Text, $script:Utf8)
}

function Try-Step {
    param([string]$Name, [scriptblock]$Body)
    try {
        & $Body
    } catch {
        $msg = "$Name failed: $($_.Exception.Message)"
        $script:Errors.Add($msg)
        Write-Host "  ! $msg" -ForegroundColor Yellow
    }
}

function Invoke-Capture {
    param([scriptblock]$Body)
    # Runs a native command, merges stderr, and returns its text.
    $oldOut = $OutputEncoding
    $oldCon = [Console]::OutputEncoding
    try {
        $OutputEncoding = $script:Utf8
        [Console]::OutputEncoding = $script:Utf8
        return (& $Body 2>&1 | Out-String)
    } finally {
        $OutputEncoding = $oldOut
        [Console]::OutputEncoding = $oldCon
    }
}

function Get-ValueKind {
    param([string]$KeyPath, [string]$Name)
    try {
        return (Get-Item -LiteralPath $KeyPath -ErrorAction Stop).GetValueKind($Name).ToString()
    } catch {
        return 'missing'
    }
}

function Dump-RegistryKey {
    param([string]$Key, [string]$File)
    $out = & reg.exe export $Key $File /y 2>&1 | Out-String
    if ($LASTEXITCODE -ne 0) {
        throw "reg export $Key -> exit $LASTEXITCODE : $($out.Trim())"
    }
}

function Get-DotfileTargets {
    $home_ = $env:USERPROFILE
    $targets = [ordered]@{
        'PowerShell profile (CurrentUserAllHosts)' = $PROFILE.CurrentUserAllHosts
        'PowerShell profile (CurrentUserCurrentHost)' = $PROFILE.CurrentUserCurrentHost
        '.zshrc' = Join-Path $home_ '.zshrc'
        '.vimrc' = Join-Path $home_ '.vimrc'
        '.gitconfig' = Join-Path $home_ '.gitconfig'
        '.gitignore_global' = Join-Path $home_ '.gitignore_global'
        '.config\mise' = Join-Path $home_ '.config\mise'
        '.config\nvim' = Join-Path $home_ '.config\nvim'
        '.config\starship.toml' = Join-Path $home_ '.config\starship.toml'
        '.config\opencode' = Join-Path $home_ '.config\opencode'
        '.ssh\config' = Join-Path $home_ '.ssh\config'
        '.ssh' = Join-Path $home_ '.ssh'
    }
    $lines = foreach ($k in $targets.Keys) {
        $p = $targets[$k]
        $exists = Test-Path -LiteralPath $p
        $link = ''
        if ($exists) {
            $item = Get-Item -LiteralPath $p -Force
            if ($item.LinkType) { $link = " link=$($item.LinkType) target=$($item.Target)" }
        }
        "{0,-45} {1,-5} {2}{3}" -f $k, $exists, $p, $link
    }
    return ($lines -join "`n")
}

# ---------------------------------------------------------------- prepare
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$name = if ($Label) { "$stamp-$Label" } else { $stamp }
$snap = Join-Path $StateDir "snapshots\$name"
$filesDir = Join-Path $snap 'files'
New-Item -ItemType Directory -Force -Path $snap, $filesDir | Out-Null

$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = [Security.Principal.WindowsPrincipal]::new($identity)
$elevated = $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

Write-Host "Snapshot: $snap"

# ---------------------------------------------------------------- system
Try-Step 'system-info' {
    $os = Get-CimInstance Win32_OperatingSystem
    $cs = try { Get-CimInstance Win32_ComputerSystem } catch { $null }
    $cpu = try { Get-CimInstance Win32_Processor | Select-Object -First 1 } catch { $null }
    $disks = Get-PSDrive -PSProvider FileSystem | ForEach-Object {
        "{0}: used={1:N1}GB free={2:N1}GB" -f $_.Name, ($_.Used / 1GB), ($_.Free / 1GB)
    }

    $pending = (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending') -or
               (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired') -or
               ((Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager' -Name PendingFileRenameOperations -ErrorAction SilentlyContinue).PendingFileRenameOperations -ne $null)

    $text = @(
        "captured-at      : $(Get-Date -Format 'o')",
        "host             : $env:COMPUTERNAME",
        "user             : $($identity.Name)",
        "elevated         : $elevated",
        "powershell       : $($PSVersionTable.PSVersion)",
        "edition          : $($PSVersionTable.PSEdition)",
        "os               : $($os.Caption)",
        "version          : $($os.Version)",
        "build            : $($os.BuildNumber)",
        "architecture     : $($os.OSArchitecture)",
        "manufacturer     : $($cs.Manufacturer)",
        "model            : $($cs.Model)",
        "cpu              : $($cpu.Name)",
        "logical-cpus     : $($cpu.NumberOfLogicalProcessors)",
        "ram-gb           : $([math]::Round(($cs.TotalPhysicalMemory) / 1GB, 1))",
        "pending-reboot   : $pending",
        "ps-module-path   : $($env:PSModulePath)",
        '',
        'disks:'
    ) + ($disks | ForEach-Object { "  $_" })
    Write-Utf8 (Join-Path $snap 'system-info.txt') ($text -join "`n")
}

# ---------------------------------------------------------------- packages
Try-Step 'winget-list' {
    $t = Invoke-Capture { winget list --accept-source-agreements }
    Write-Utf8 (Join-Path $snap 'winget-list.txt') $t
}

Try-Step 'winget-export' {
    $exportPath = Join-Path $snap 'winget-export.json'
    $out = Invoke-Capture { winget export --include-versions --accept-source-agreements -o $exportPath }
    if (-not (Test-Path -LiteralPath $exportPath)) {
        # older winget builds lack --include-versions
        $out = Invoke-Capture { winget export --accept-source-agreements -o $exportPath }
    }
    if (-not (Test-Path -LiteralPath $exportPath)) {
        Write-Utf8 (Join-Path $snap 'winget-export.log') $out
        throw "winget export produced no file. Output:`n$out"
    }
}

Try-Step 'winget-upgrades' {
    $t = Invoke-Capture { winget upgrade --accept-source-agreements }
    Write-Utf8 (Join-Path $snap 'winget-upgrades.txt') $t
}

Try-Step 'choco-list' {
    if (-not (Get-Command choco.exe -ErrorAction SilentlyContinue)) {
        Write-Utf8 (Join-Path $snap 'choco-list.txt') "chocolatey not installed`n"
        return
    }
    $t = Invoke-Capture { choco list }
    Write-Utf8 (Join-Path $snap 'choco-list.txt') $t
}

Try-Step 'installed-programs' {
    $roots = @(
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
    )
    $rows = Get-ItemProperty $roots -ErrorAction SilentlyContinue |
        Where-Object { $_.DisplayName } |
        Sort-Object DisplayName -Unique |
        ForEach-Object {
            "{0}`t{1}`t{2}`t{3}" -f $_.DisplayName, $_.DisplayVersion, $_.Publisher, $_.InstallLocation
        }
    Write-Utf8 (Join-Path $snap 'installed-programs.tsv') ("Name`tVersion`tPublisher`tInstallLocation`n" + ($rows -join "`n"))
}

# ---------------------------------------------------------------- registry
Try-Step 'registry-uninstall' {
    Dump-RegistryKey 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall' (Join-Path $snap 'registry-uninstall-hklm.reg')
    Dump-RegistryKey 'HKLM\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall' (Join-Path $snap 'registry-uninstall-wow6432.reg')
    Dump-RegistryKey 'HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall' (Join-Path $snap 'registry-uninstall-hkcu.reg')
}

Try-Step 'registry-environment' {
    Dump-RegistryKey 'HKCU\Environment' (Join-Path $snap 'registry-env-hkcu.reg')
    Dump-RegistryKey 'HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Environment' (Join-Path $snap 'registry-env-hklm.reg')
}

# ---------------------------------------------------------------- environment
Try-Step 'path-and-env' {
    $userPath = [Environment]::GetEnvironmentVariable('PATH', 'User')
    $machinePath = [Environment]::GetEnvironmentVariable('PATH', 'Machine')

    $userKind = Get-ValueKind 'HKCU:\Environment' 'Path'
    $machineKind = Get-ValueKind 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Environment' 'Path'

    $userText = @(
        "kind=$userKind",
        "raw=$userPath",
        '',
        'entries:'
    ) + @(($userPath -split ';') | Where-Object { $_ } | ForEach-Object { "  $_" })
    Write-Utf8 (Join-Path $snap 'path-user.txt') ($userText -join "`n")

    $machineText = @(
        "kind=$machineKind",
        "raw=$machinePath",
        '',
        'entries:'
    ) + @(($machinePath -split ';') | Where-Object { $_ } | ForEach-Object { "  $_" })
    Write-Utf8 (Join-Path $snap 'path-machine.txt') ($machineText -join "`n")

    $dump = {
        param($scope)
        [Environment]::GetEnvironmentVariables($scope).GetEnumerator() |
            Sort-Object Name |
            ForEach-Object { "{0}={1}" -f $_.Name, $_.Value }
    }
    Write-Utf8 (Join-Path $snap 'env-user.txt') ((& $dump 'User') -join "`n")
    Write-Utf8 (Join-Path $snap 'env-machine.txt') ((& $dump 'Machine') -join "`n")
}

Try-Step 'commands' {
    $names = 'python','python3','py','node','npm','pnpm','yarn','corepack','go','java','javac','dotnet',
             'git','nvim','vim','php','rustc','cargo','rustup','cl','cmake','ninja','mise','scoop',
             'code','cursor','idea64','gradle','mvn','gh','herdr','opencode'
    $rows = foreach ($n in $names) {
        $c = Get-Command $n -ErrorAction SilentlyContinue
        if ($c) {
            "{0,-10} {1}" -f $n, (($c | ForEach-Object { $_.Source } | Select-Object -Unique) -join ' | ')
        } else {
            "{0,-10} -" -f $n
        }
    }
    Write-Utf8 (Join-Path $snap 'commands.txt') (($rows -join "`n"))
}

Try-Step 'startup' {
    $t = Get-CimInstance Win32_StartupCommand -ErrorAction SilentlyContinue |
        Select-Object Name, Command, Location, User |
        Format-Table -AutoSize | Out-String -Width 300
    Write-Utf8 (Join-Path $snap 'startup.txt') $t
}

# ---------------------------------------------------------------- config files
Try-Step 'config-targets' {
    Write-Utf8 (Join-Path $snap 'dotfile-targets.txt') (Get-DotfileTargets)
}

Try-Step 'config-file-copies' {
    $copies = [ordered]@{
        'powershell-profile.ps1' = $PROFILE.CurrentUserAllHosts
        'gitconfig' = Join-Path $env:USERPROFILE '.gitconfig'
        'zshrc' = Join-Path $env:USERPROFILE '.zshrc'
        'vimrc' = Join-Path $env:USERPROFILE '.vimrc'
    }
    foreach ($p in Get-ChildItem "$env:LOCALAPPDATA\Packages" -Directory -Filter 'Microsoft.WindowsTerminal*' -ErrorAction SilentlyContinue) {
        $s = Join-Path $p.FullName 'LocalState\settings.json'
        if (Test-Path -LiteralPath $s) {
            $copies["windows-terminal-$($p.Name).json"] = $s
        }
    }
    foreach ($k in $copies.Keys) {
        $src = $copies[$k]
        if ($src -and (Test-Path -LiteralPath $src)) {
            Copy-Item -LiteralPath $src -Destination (Join-Path $filesDir $k) -Force
        }
    }
    # snapshot of the whole ~/.config tree, one level, for reference
    $cfg = Join-Path $env:USERPROFILE '.config'
    if (Test-Path -LiteralPath $cfg) {
        $lines = Get-ChildItem -LiteralPath $cfg -Force | ForEach-Object { "{0}`t{1}" -f $_.Mode, $_.Name }
        Write-Utf8 (Join-Path $snap 'config-dir.txt') ($lines -join "`n")
    }
}

# ---------------------------------------------------------------- restore point
Try-Step 'restore-point' {
    $status = @(
        "attempted-at : $(Get-Date -Format 'o')",
        "elevated     : $elevated"
    )
    if ($SkipRestorePoint) {
        $status += 'result       : skipped (-SkipRestorePoint)'
    } elseif (-not $elevated) {
        $status += 'result       : skipped (not elevated)'
        $status += 'note         : run an elevated PowerShell and execute:'
        $status += '               Checkpoint-Computer -Description "Pre-dotfiles-bootstrap" -RestorePointType MODIFY_SETTINGS'
    } else {
        try {
            Checkpoint-Computer -Description 'Pre-dotfiles-bootstrap' -RestorePointType MODIFY_SETTINGS -ErrorAction Stop
            $status += 'result       : created'
        } catch {
            $status += "result       : failed - $($_.Exception.Message)"
        }
    }
    try {
        $sr = Get-ComputerRestorePoint -ErrorAction Stop
        $status += "existing points: $(@($sr).Count)"
    } catch {
        $status += "existing points: unavailable ($($_.Exception.Message))"
    }
    Write-Utf8 (Join-Path $snap 'restore-point.txt') ($status -join "`n")
}

# ---------------------------------------------------------------- journal
Try-Step 'journal' {
    $journalJsonl = Join-Path $StateDir 'journal.jsonl'
    $journalMd = Join-Path $StateDir 'journal.md'
    $entry = [ordered]@{
        time = (Get-Date -Format 'o')
        event = 'snapshot'
        snapshot = $snap
        host = $env:COMPUTERNAME
        user = $identity.Name
        elevated = $elevated
        label = $Label
        errors = $script:Errors.Count
        stateDir = $StateDir
    }
    $json = ($entry | ConvertTo-Json -Compress)
    if (-not (Test-Path -LiteralPath $journalJsonl)) {
        Write-Utf8 $journalJsonl "$json`n"
    } else {
        [System.IO.File]::AppendAllText($journalJsonl, "$json`n", $script:Utf8)
    }

    if (-not (Test-Path -LiteralPath $journalMd)) {
        Write-Utf8 $journalMd "# Dotfiles state journal`n`nAppend-only log of bootstrap/teardown actions.`n`n"
    }
    $md = @(
        "## $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') - snapshot",
        '',
        "- snapshot: ``$snap``",
        "- host: $env:COMPUTERNAME / $($identity.Name), elevated=$elevated",
        "- label: $Label",
        "- errors: $($script:Errors.Count)",
        ''
    ) -join "`n"
    [System.IO.File]::AppendAllText($journalMd, "$md`n", $script:Utf8)

    # Reminder that must happen before opencode is replaced.
    $tasks = Join-Path $StateDir 'PENDING-TASKS.md'
    if (-not (Test-Path -LiteralPath $tasks)) {
        Write-Utf8 $tasks @'
# Pending tasks

- [ ] **Before removing/replacing opencode**: write `Desktop\opencode-dotfiles-notes-<date>.md`
      with anything decided after the last chat export (see
      `Desktop\opencode-dotfiles-chat-2026-12-08.md`), so a fresh session can pick up.
- [ ] Prune dead/duplicate PATH entries (after package changes).
- [ ] Reboot (Chocolatey reported a pending reboot at 2026-12-08).
- [ ] Run `mise doctor` and compare `winget list` / `where` against the snapshot.
'@
    }
}

# ---------------------------------------------------------------- errors + summary
if ($script:Errors.Count) {
    Write-Utf8 (Join-Path $snap 'errors.txt') (($script:Errors -join "`n") + "`n")
}

$summary = Get-ChildItem -LiteralPath $snap -Recurse -File |
    Sort-Object FullName |
    ForEach-Object { "{0,10:N0}  {1}" -f $_.Length, $_.FullName.Substring($snap.Length + 1) }

Write-Host ''
Write-Host "Snapshot written to $snap"
Write-Host ($summary -join "`n")
if ($script:Errors.Count) {
    Write-Host ''
    Write-Host "$($script:Errors.Count) step(s) failed - see errors.txt" -ForegroundColor Yellow
}
