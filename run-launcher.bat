@echo off
setlocal

set "SCRIPT_DIR=%~dp0"
set "LAUNCHER=%SCRIPT_DIR%launcher.ps1"

where pwsh >nul 2>nul
if %ERRORLEVEL%==0 (
    pwsh -ExecutionPolicy Bypass -File "%LAUNCHER%"
) else (
    powershell -ExecutionPolicy Bypass -File "%LAUNCHER%"
)

endlocal
