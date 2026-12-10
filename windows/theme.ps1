<#
.SYNOPSIS
    Switch the shared theme for Windows Terminal, herdr and Neovim.

.DESCRIPTION
    Writes the chosen name to ~/.config/theme (read by Neovim at startup),
    points the Windows Terminal profile at the matching colour scheme, and sets
    [theme] name in herdr's config.toml before reloading the running server.

.EXAMPLE
    theme list
    theme gruvbox
    theme set rose-pine
#>
[CmdletBinding()]
param(
    [Parameter(Position = 0)][string]$Command = 'list',
    [Parameter(Position = 1)][string]$Name
)

$ErrorActionPreference = 'Stop'

# Canonical name -> per-tool identifiers.
# To add a theme: add it here, add a scheme with the same `terminal` name in
# windows/windows-terminal.fragment.json, and add a plugin in
# config/nvim/lua/config/theme.lua.
$themes = [ordered]@{
    'rose-pine' = @{ herdr = 'rose-pine'; terminal = 'Rose Pine' }
    'gruvbox'   = @{ herdr = 'gruvbox';   terminal = 'Gruvbox Dark Hard' }
}

$themeFile   = Join-Path $HOME '.config\theme'
$repoRoot    = Split-Path -Parent $PSScriptRoot
$fragmentSrc = Join-Path $repoRoot 'windows\windows-terminal.fragment.json'
$fragmentDir = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows Terminal\Fragments\dotfiles'
$fragmentDst = Join-Path $fragmentDir 'dotfiles.json'
$herdrConfig = Join-Path $env:APPDATA 'herdr\config.toml'
$wtSettings  = Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json'
$wtProfileGuid = '{7d1b2f8a-3c4e-5a6b-9d0e-1f2a3b4c5d6e}'

function Get-CurrentTheme {
    if (Test-Path -LiteralPath $themeFile) {
        $n = (Get-Content -LiteralPath $themeFile -TotalCount 1).Trim()
        if ($themes.Contains($n)) { return $n }
    }
    return 'rose-pine'
}

function Show-Themes {
    $current = Get-CurrentTheme
    Write-Host 'Themes:'
    foreach ($key in $themes.Keys) {
        $mark = if ($key -eq $current) { '*' } else { ' ' }
        Write-Host ("  {0} {1}" -f $mark, $key)
    }
}

function Set-HerdrTheme([string]$Theme) {
    $target = $themes[$Theme].herdr
    if (-not (Test-Path -LiteralPath $herdrConfig)) {
        Write-Host "  herdr: config not found, skipped ($herdrConfig)"
        return
    }

    $lines = [System.Collections.Generic.List[string]]::new()
    $lines.AddRange([string[]](Get-Content -LiteralPath $herdrConfig))

    $section = -1
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match '^\s*\[theme\]\s*$') { $section = $i; break }
    }

    if ($section -lt 0) {
        $lines.Add('')
        $lines.Add('[theme]')
        $lines.Add("name = `"$target`"")
    } else {
        $end = $lines.Count
        for ($i = $section + 1; $i -lt $lines.Count; $i++) {
            if ($lines[$i] -match '^\s*\[') { $end = $i; break }
        }
        $found = $false
        for ($i = $section + 1; $i -lt $end; $i++) {
            if ($lines[$i] -match '^\s*name\s*=') {
                $lines[$i] = "name = `"$target`""
                $found = $true
                break
            }
        }
        if (-not $found) {
            $lines.Insert($section + 1, "name = `"$target`"")
        }
    }

    Set-Content -LiteralPath $herdrConfig -Value $lines.ToArray() -Encoding utf8
    if (Get-Command herdr -ErrorAction SilentlyContinue) {
        try { & herdr server reload-config 2>&1 | Out-Null } catch { }
    }
}

function Set-TerminalTheme([string]$Theme) {
    if (-not (Test-Path -LiteralPath $fragmentSrc)) {
        Write-Host "  terminal: fragment template missing, skipped ($fragmentSrc)"
        return
    }

    $template = Get-Content -LiteralPath $fragmentSrc -Raw | ConvertFrom-Json
    $schemeName = $themes[$Theme].terminal

    # 1) Refresh the fragment (profile definition + fallback schemes).
    $template.profiles[0].colorScheme = $schemeName
    New-Item -ItemType Directory -Force -Path $fragmentDir | Out-Null
    $template | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $fragmentDst -Encoding utf8

    # 2) Also write the schemes and the selected scheme into settings.json.
    #    A running Windows Terminal watches settings.json, but only reads
    #    fragments at startup, so this is what makes switching take effect
    #    without restarting Terminal (new tabs pick it up).
    if (-not (Test-Path -LiteralPath $wtSettings)) {
        Write-Host "  terminal: settings.json not found, skipped ($wtSettings)"
        return
    }

    $settings = Get-Content -LiteralPath $wtSettings -Raw | ConvertFrom-Json

    $schemes = [System.Collections.Generic.List[object]]::new()
    foreach ($s in @($settings.schemes)) {
        if ($s.name -notin @($template.schemes.name)) { $schemes.Add($s) }
    }
    foreach ($s in @($template.schemes)) { $schemes.Add($s) }
    $settings.schemes = $schemes.ToArray()

    $wtProfile = @($settings.profiles.list) |
        Where-Object { $_.guid -eq $wtProfileGuid } |
        Select-Object -First 1
    if ($wtProfile) {
        if ($wtProfile.PSObject.Properties['colorScheme']) {
            $wtProfile.colorScheme = $schemeName
        } else {
            $wtProfile | Add-Member -NotePropertyName colorScheme -NotePropertyValue $schemeName
        }
    }

    $backup = "$wtSettings.dotfiles-backup"
    if (-not (Test-Path -LiteralPath $backup)) {
        Copy-Item -LiteralPath $wtSettings -Destination $backup
    }

    $json = $settings | ConvertTo-Json -Depth 100
    $null = $json | ConvertFrom-Json   # validate before replacing the live file
    $tmp = "$wtSettings.dotfiles-tmp"
    Set-Content -LiteralPath $tmp -Value $json -Encoding utf8
    Move-Item -LiteralPath $tmp -Destination $wtSettings -Force
}

function Show-Usage {
    Write-Host 'Usage:'
    Write-Host '  theme list        show available themes'
    Write-Host '  theme <name>      switch everywhere (same as: theme set <name>)'
    Write-Host '  theme current     print the active theme'
}

$cmd = $Command.ToLowerInvariant()

if ($cmd -in @('list', 'ls')) {
    Show-Themes
    Write-Host ''
    Show-Usage
    return
}

if ($cmd -in @('current', 'show')) {
    Get-CurrentTheme
    return
}

if ($cmd -in @('help', '-h', '--help')) {
    Show-Usage
    return
}

if ($cmd -in @('set', 'use')) {
    if (-not $Name) {
        Write-Host 'usage: theme set <name>' -ForegroundColor Red
        Show-Usage
        exit 1
    }
    $cmd = $Name.ToLowerInvariant()
}

if (-not $themes.Contains($cmd)) {
    Write-Host "Unknown theme: $cmd" -ForegroundColor Red
    Write-Host ''
    Show-Themes
    exit 1
}

$theme = $cmd

New-Item -ItemType Directory -Force -Path (Split-Path $themeFile -Parent) | Out-Null
Set-Content -LiteralPath $themeFile -Value $theme -Encoding utf8
Set-TerminalTheme $theme
Set-HerdrTheme $theme

Write-Host "Theme: $theme" -ForegroundColor Green
Write-Host "  Windows Terminal : $($themes[$theme].terminal)  (open a new tab)"
Write-Host "  herdr            : $($themes[$theme].herdr)"
Write-Host '  Neovim           : restart nvim (it reads ~/.config/theme at startup)'
