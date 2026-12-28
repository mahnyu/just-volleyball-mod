@echo off
setlocal
cd /d "%~dp0"
if exist "%~dp0scripts\install.ps1" (
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\install.ps1"
) else if exist "%~dp0install.ps1" (
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1"
) else (
    echo ERROR: install.ps1 not found next to this file.
)
echo.
pause
