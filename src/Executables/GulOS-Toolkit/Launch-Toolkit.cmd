@echo off
setlocal
set "TOOLKIT_DIR=%~dp0"

:: Check Administrator rights and relaunch elevated if needed
net session >nul 2>&1
if %errorlevel% neq 0 (
    powershell -NoProfile -ExecutionPolicy Bypass -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)

powershell -NoProfile -ExecutionPolicy Bypass -File "%TOOLKIT_DIR%GulOS-Toolkit.ps1"
endlocal
