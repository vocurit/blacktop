@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem v1 (Codex candidate, commit 45c52c7, frozen copy). Isolated candidate only: original launcher, executable and saves are untouched.
set "session=%~dp0..\..\.."
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Run-Stability.ps1" -Exe "%session%\stability-build\versions\v1\victory.exe" -StateDir "%session%\stability-state" -Tag v1
set "result=%errorlevel%"
echo.
echo Recording ended. The run folder printed above contains your measurements.
pause
exit /b %result%
