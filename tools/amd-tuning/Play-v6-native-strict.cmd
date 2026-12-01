@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem v6 DIAGNOSTIC (native 1.00 + strict): each GPU-culled draw clamped alone (about half the frame rate). Only to check whether tree/bush/pole flicker is gone while moving.
rem Isolated: original launcher, executable and saves are untouched. Frame times, RAM and VRAM go to stability-state\runs\v6-native-strict-<time>.
set "session=%~dp0..\..\.."
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Run-Stability.ps1" -Exe "%session%\stability-build\versions\v6\victory.exe" -StateDir "%session%\stability-state" -Tag v6-native-strict -RenderScale 1.0 -Setting "VICTORY_AMBIENT=1.0;VICTORY_AMBIENT_COLOR=0.6;VICTORY_MAX_STEP_MS=100;VICTORY_PORT_CONSTANTS_ORDER_ALONE=1"
set "result=%errorlevel%"
echo.
echo Recording ended. The run folder printed above contains your measurements.
pause
exit /b %result%
