@echo off
setlocal

set "SCRIPT_DIR=%~dp0"
set "PS_SCRIPT=%SCRIPT_DIR%TrinityCleaner.ps1"

if not exist "%PS_SCRIPT%" (
    echo TrinityCleaner.ps1 nao encontrado em "%SCRIPT_DIR%".
    exit /b 1
)

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%PS_SCRIPT%" %*
exit /b %ERRORLEVEL%
