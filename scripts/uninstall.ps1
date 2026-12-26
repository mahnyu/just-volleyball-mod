#requires -Version 5.1
[CmdletBinding()]
param(
    [string]$Game = 'E:\Games\steamapps\common\just volleyball'
)
$ErrorActionPreference = 'Stop'

$modDir = Join-Path $Game 'JVRLMod'
$cfgPath = Join-Path $Game 'override.cfg'
$utf8 = [Text.UTF8Encoding]::new($false)

if (Test-Path -LiteralPath $cfgPath) {
    $text = [IO.File]::ReadAllText($cfgPath, $utf8)
    $text = [regex]::Replace($text, '(?m)^[ \t]*JVRLMod[ \t]*=[^\r\n]*(?:\r?\n)?', '')
    # Remove empty [autoload] section if nothing else is under it
    $text = [regex]::Replace($text, '(?m)^[ \t]*\[autoload\][ \t]*\r?\n(?=\s*(?:\[|\z))', '')
    if ($text.Trim().Length -eq 0) {
        Remove-Item -LiteralPath $cfgPath -Force
        Write-Output "Removed empty $cfgPath"
    } else {
        [IO.File]::WriteAllText($cfgPath, $text, $utf8)
        Write-Output "Removed JVRLMod entry from $cfgPath"
    }
}

if (Test-Path -LiteralPath $modDir) {
    Remove-Item -LiteralPath $modDir -Recurse -Force
    Write-Output "Removed $modDir"
}

Write-Output "JVRLMod uninstalled."
