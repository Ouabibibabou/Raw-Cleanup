@echo off
setlocal DisableDelayedExpansion
set "SCRIPT=%~dp0raw-cleanup.ps1"
if not exist "%SCRIPT%" (
    echo [ERROR] raw-cleanup.ps1 must be next to raw-cleanup.bat.
    pause
    exit /b 1
)

powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File "%SCRIPT%"
set "RESULT=%ERRORLEVEL%"
echo.
pause
exit /b %RESULT%
