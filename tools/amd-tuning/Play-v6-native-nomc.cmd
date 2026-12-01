@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem v6 TEST (native 1.00, VICTORY_MESH_COUNTS=0): checks whether the giant stray triangles come from dynamic mesh output counts. Otherwise identical to Play-v6-native.cmd.
rem Isolated: original launcher, executable and saves are untouched. Frame times, RAM and VRAM go to stability-state\runs\v6-native-nomc-<time>.
set "session=%~dp0..\..\.."
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Run-Stability.ps1" -Exe "%session%\stability-build\versions\v6\victory.exe" -StateDir "%session%\stability-state" -Tag v6-native-nomc -RenderScale 1.0 -Setting "VICTORY_AMBIENT=1.0;VICTORY_AMBIENT_COLOR=0.6;VICTORY_MAX_STEP_MS=100;VICTORY_MESH_COUNTS=0"
set "result=%errorlevel%"
echo.
echo Recording ended. The run folder printed above contains your measurements.
pause
exit /b %result%
