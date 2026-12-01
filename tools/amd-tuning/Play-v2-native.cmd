@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem v2 candidate (native, render scale 1.0). Isolated: original launcher, executable and saves are untouched.
rem Frame times, RAM and VRAM are recorded into stability-state\runs\v2-native-<time>.
set "session=%~dp0..\..\.."
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Run-Stability.ps1" -Exe "%session%\stability-build\versions\v2\victory.exe" -StateDir "%session%\stability-state" -Tag v2-native -RenderScale 1.0 -Setting VICTORY_AMBIENT_COLOR=0.6
set "result=%errorlevel%"
echo.
echo Recording ended. The run folder printed above contains your measurements.
pause
exit /b %result%
