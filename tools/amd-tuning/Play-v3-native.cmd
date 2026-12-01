@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem v3 candidate (native, render scale 1.0): v2 plus game time kept real down to 10 fps (VICTORY_MAX_STEP_MS=100, experimental).
rem Isolated: original launcher, executable and saves are untouched. Frame times, RAM and VRAM go to stability-state\runs\v3-native-<time>.
set "session=%~dp0..\..\.."
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Run-Stability.ps1" -Exe "%session%\stability-build\versions\v3\victory.exe" -StateDir "%session%\stability-state" -Tag v3-native -RenderScale 1.0 -Setting "VICTORY_AMBIENT_COLOR=0.6;VICTORY_MAX_STEP_MS=100"
set "result=%errorlevel%"
echo.
echo Recording ended. The run folder printed above contains your measurements.
pause
exit /b %result%
