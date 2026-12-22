@echo off
setlocal
set "TOOLKIT_DIR=%~dp0"

:: Check Administrator rights and relaunch elevated if needed
net session >nul 2>&1
if %errorlevel% neq 0 (
    if /i "%~1"=="--cli" (
        powershell -NoProfile -ExecutionPolicy Bypass -Command "Start-Process -FilePath '%~f0' -ArgumentList '--cli' -Verb RunAs"
    ) else (
        powershell -NoProfile -ExecutionPolicy Bypass -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    )
    exit /b
)

if /i "%~1"=="--cli" (
    powershell -NoProfile -ExecutionPolicy Bypass -File "%TOOLKIT_DIR%GulOS-Toolkit.ps1"
) else (
    powershell -STA -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%TOOLKIT_DIR%GulOS-Toolkit-GUI.ps1"
)
endlocal
