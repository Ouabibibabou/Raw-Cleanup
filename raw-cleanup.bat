powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File "%SCRIPT%"
set "RESULT=%ERRORLEVEL%"
echo.
pause
exit /b %RESULT%
