#requires -Version 5.1
[CmdletBinding()]
param(
    [string]$Game = ''
)
$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSScriptRoot

# Locate mod source files: works from BOTH the git repo and an extracted release zip.
$candidates = @(
    (Join-Path $repoRoot 'mods\jv_roguelike'),
    (Join-Path $repoRoot 'JVRLMod'),
    (Join-Path $PSScriptRoot 'JVRLMod')
)
$srcDir = $candidates | Where-Object { Test-Path -LiteralPath (Join-Path $_ 'bootstrap.gd') } | Select-Object -First 1
if (!$srcDir) {
    throw "Could not find JVRLMod\bootstrap.gd next to this installer.`nMake sure you EXTRACTED the entire zip first (do not run install.bat from inside the zip!)."
}

function Find-SteamJustVolleyball {
    $steamRoots = New-Object System.Collections.Generic.List[string]
    try {
        $reg = (Get-ItemProperty -Path 'HKCU:\Software\Valve\Steam' -Name 'SteamPath' -ErrorAction SilentlyContinue).SteamPath
        if ($reg) { $steamRoots.Add($reg.Replace('/', '\')) }
    } catch {}
    $steamRoots.Add('C:\Program Files (x86)\Steam')
    $steamRoots.Add('C:\Program Files\Steam')

    $checked = @{}
    foreach ($sr in $steamRoots) {
        if (!$sr -or $checked.ContainsKey($sr.ToLower())) { continue }
        $checked[$sr.ToLower()] = $true
        $direct = Join-Path $sr 'steamapps\common\just volleyball'
        if (Test-Path -LiteralPath (Join-Path $direct 'volleyball.exe')) { return $direct }
        $vdf = Join-Path $sr 'steamapps\libraryfolders.vdf'
        if (Test-Path -LiteralPath $vdf) {
            $txt = [IO.File]::ReadAllText($vdf)
            foreach ($m in [regex]::Matches($txt, '"path"\s+"([^"]+)"')) {
                $lib = $m.Groups[1].Value -replace '\\\\', '\'
                $p = Join-Path $lib 'steamapps\common\just volleyball'
                if (Test-Path -LiteralPath (Join-Path $p 'volleyball.exe')) { return $p }
            }
        }
    }
    return ''
}

if (!$Game) {
    $detected = ''
    if (Test-Path -LiteralPath (Join-Path $repoRoot 'volleyball.exe')) {
        $detected = $repoRoot
    } elseif (Test-Path -LiteralPath (Join-Path $PSScriptRoot 'volleyball.exe')) {
        $detected = $PSScriptRoot
    } else {
        $detected = Find-SteamJustVolleyball
    }

    Write-Output '============================================'
    Write-Output '  JVRLMod Universal Installer'
    Write-Output '============================================'
    Write-Output "Source: $srcDir"
    Write-Output ''
    if ($detected) {
        Write-Output "Detected Just Volleyball at:"
        Write-Output "  $detected"
        Write-Output ''
        $ans = Read-Host 'Press ENTER to install here, or paste a different folder path'
        if ($ans.Trim()) {
            $Game = $ans.Trim().Trim('"')
        } else {
            $Game = $detected
        }
    } else {
        Write-Output 'Could not auto-detect Just Volleyball.'
        $ans = Read-Host 'Paste the full folder path containing volleyball.exe'
        $Game = $ans.Trim().Trim('"')
    }
}

if (!$Game -or !(Test-Path -LiteralPath (Join-Path $Game 'volleyball.exe'))) {
    throw "volleyball.exe not found at: $Game"
}

$Game = (Resolve-Path -LiteralPath $Game).Path
$modDir = Join-Path $Game 'JVRLMod'
$cfgPath = Join-Path $Game 'override.cfg'
$backupDir = Join-Path $Game 'JVRLMod_backups'
$utf8 = [Text.UTF8Encoding]::new($false)

New-Item -ItemType Directory -Force -Path $modDir | Out-Null

# Copy all .gd files and verify count explicitly.
$srcResolved = (Resolve-Path -LiteralPath $srcDir).Path
$dstResolved = (Resolve-Path -LiteralPath $modDir).Path
$gdFiles = @(Get-ChildItem -LiteralPath $srcResolved -Filter '*.gd' -File)
if ($gdFiles.Count -eq 0) {
    throw "No .gd files found in $srcResolved"
}
$copied = 0
if ($srcResolved.TrimEnd('\') -ine $dstResolved.TrimEnd('\')) {
    foreach ($f in $gdFiles) {
        Copy-Item -LiteralPath $f.FullName -Destination (Join-Path $dstResolved $f.Name) -Force
        $copied++
    }
} else {
    $copied = $gdFiles.Count
}

if (!(Test-Path -LiteralPath (Join-Path $dstResolved 'bootstrap.gd'))) {
    throw "Copy verification failed: bootstrap.gd missing at $dstResolved"
}

# Build override.cfg entry using an absolute forward-slash path (res:// points into the encrypted .pck).
$entry = 'JVRLMod="*' + ($dstResolved.Replace('\', '/')) + '/bootstrap.gd"'
$hadCfg = Test-Path -LiteralPath $cfgPath
$text = if ($hadCfg) { [IO.File]::ReadAllText($cfgPath, $utf8) } else { '' }

if ($hadCfg) {
    New-Item -ItemType Directory -Force -Path $backupDir | Out-Null
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    Copy-Item -LiteralPath $cfgPath -Destination (Join-Path $backupDir "override.cfg.$stamp.bak")
}

if ($text -match '(?m)^[ \t]*JVRLMod[ \t]*=') {
    $text = [regex]::Replace($text, '(?m)^[ \t]*JVRLMod[ \t]*=[^\r\n]*', $entry)
} elseif ($text -match '(?m)^[ \t]*\[autoload\][ \t]*\r?$') {
    $text = [regex]::Replace($text, '(?m)(^[ \t]*\[autoload\][ \t]*\r?\n?)', "`$1$entry`r`n", 1)
} else {
    if ($text.Length -gt 0 -and !$text.EndsWith("`n")) { $text += "`r`n" }
    $text += "[autoload]`r`n$entry`r`n"
}

[IO.File]::WriteAllText($cfgPath, $text, $utf8)

if (!(Test-Path -LiteralPath $cfgPath) -or !((Get-Content -LiteralPath $cfgPath -Raw) -match 'JVRLMod=')) {
    throw "override.cfg verification failed at $cfgPath"
}

Write-Output ''
Write-Output "SUCCESS! ($copied .gd files ready)"
Write-Output "  Game folder:  $Game"
Write-Output "  Mod folder:   $dstResolved"
Write-Output "  override.cfg: $cfgPath"
Write-Output "  Autoload:     $entry"
Write-Output ''
Write-Output 'Launch Just Volleyball normally through Steam.'
Write-Output 'Keys: [Q]=Active, [F5]=Demo, [F6]/~=Debug menu, [F8]=Dump scene tree, [F9]=Draft preview.'
