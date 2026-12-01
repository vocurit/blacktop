@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem v7 candidate (native, render scale 1.0): v6 exe + mesh counts off (stray triangles gone, player-confirmed) + 12 pipeline workers at below-normal priority (the Nov 26 tree-flicker fix the player confirmed, later reverted).
rem Isolated: original launcher, executable and saves are untouched. Frame times, RAM and VRAM go to stability-state\runs\v7-native-<time>.
set "session=%~dp0..\..\.."
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Run-Stability.ps1" -Exe "%session%\stability-build\versions\v6\victory.exe" -StateDir "%session%\stability-state" -Tag v7-native -RenderScale 1.0 -Setting "VICTORY_AMBIENT=1.0;VICTORY_AMBIENT_COLOR=0.6;VICTORY_MAX_STEP_MS=100;VICTORY_MESH_COUNTS=0;VICTORY_PIPELINE_WORKERS=12;VICTORY_PIPELINE_LOWEST=0"
set "result=%errorlevel%"
echo.
echo Recording ended. The run folder printed above contains your measurements.
pause
exit /b %result%
