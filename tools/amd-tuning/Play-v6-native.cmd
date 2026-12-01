@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem v6 candidate (native, render scale 1.0): v5-native + the same fixes.
rem Isolated: original launcher, executable and saves are untouched. Frame times, RAM and VRAM go to stability-state\runs\v6-native-<time>.
set "session=%~dp0..\..\.."
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Run-Stability.ps1" -Exe "%session%\stability-build\versions\v6\victory.exe" -StateDir "%session%\stability-state" -Tag v6-native -RenderScale 1.0 -Setting "VICTORY_AMBIENT=1.0;VICTORY_AMBIENT_COLOR=0.6;VICTORY_MAX_STEP_MS=100"
set "result=%errorlevel%"
echo.
echo Recording ended. The run folder printed above contains your measurements.
pause
exit /b %result%
