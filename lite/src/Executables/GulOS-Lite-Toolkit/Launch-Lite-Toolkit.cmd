@echo off
REM GulOS Lite Toolkit - Fallback CLI/GUI Launcher
powershell.exe -STA -NoProfile -ExecutionPolicy Bypass -File "%~dp0GulOS-Lite-GUI.ps1"
if errorlevel 1 (
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0GulOS-Lite-CLI.ps1"
    pause
)
