#requires -Version 5.1
[CmdletBinding()]
param(
    [string]$Game = 'E:\Games\steamapps\common\just volleyball'
)
$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSScriptRoot
$srcDir = Join-Path $repoRoot 'mods\jv_roguelike'
$exe = Join-Path $Game 'volleyball.exe'
if (!(Test-Path -LiteralPath $exe)) {
    throw "volleyball.exe not found at $Game"
}

$modDir = Join-Path $Game 'JVRLMod'
$cfgPath = Join-Path $Game 'override.cfg'
$backupDir = Join-Path $repoRoot 'backups'
$utf8 = [Text.UTF8Encoding]::new($false)

New-Item -ItemType Directory -Force -Path $modDir | Out-Null
New-Item -ItemType Directory -Force -Path $backupDir | Out-Null

# Copy mod scripts
Get-ChildItem -Path $srcDir -Filter '*.gd' | ForEach-Object {
    Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $modDir $_.Name) -Force
}

# Build override.cfg entry
$entry = 'JVRLMod="*' + ($modDir.Replace('\', '/')) + '/bootstrap.gd"'
$hadCfg = Test-Path -LiteralPath $cfgPath
$text = if ($hadCfg) { [IO.File]::ReadAllText($cfgPath, $utf8) } else { '' }

if ($hadCfg) {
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
Write-Output "Installed JVRLMod to $modDir"
Write-Output "Updated $cfgPath with: $entry"
Write-Output "Launch Just Volleyball normally through Steam. Keys: F8=Dump scene tree, F9=Draft preview, F10=Auto-dump."
