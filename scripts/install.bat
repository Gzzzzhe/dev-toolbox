@echo off
setlocal
rem Universal entry point. Bypasses PowerShell execution policy for this process only.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1" %*
exit /b %ERRORLEVEL%
