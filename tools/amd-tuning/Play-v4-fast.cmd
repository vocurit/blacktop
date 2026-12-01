@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem v4 candidate (fast, render scale 0.75): v3 + title buffer windows in VRAM (+15% capacity measured), memory-by-kind log, shape fixes.
rem Isolated: original launcher, executable and saves are untouched. Frame times, RAM and VRAM go to stability-state\runs\v4-fast-<time>.
set "session=%~dp0..\..\.."
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Run-Stability.ps1" -Exe "%session%\stability-build\versions\v4\victory.exe" -StateDir "%session%\stability-state" -Tag v4-fast -RenderScale 0.75 -Setting "VICTORY_AMBIENT_COLOR=0.6;VICTORY_MAX_STEP_MS=100;VICTORY_CARD_WINDOWS_MB=1024;VICTORY_WINDOWS_BAR_MB=1024"
set "result=%errorlevel%"
echo.
echo Recording ended. The run folder printed above contains your measurements.
pause
exit /b %result%
