@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem v13 DOOR TEST door-b: v13 + renderer ports 1 and 5 off (slow, ~12 fps: diagnostic only). Open and close a car door 2-3 times (and a convertible roof if handy): is the extra closed door still there? Then quit (Alt+F4).
rem Isolated: original launcher, executable and saves are untouched. Frame times go to stability-state\runs\v13-door-b-<time>.
set "session=%~dp0..\..\.."
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Run-Stability.ps1" -Exe "%session%\stability-build\versions\v13\victory.exe" -StateDir "%session%\stability-state" -Tag v13-door-b -RenderScale 0.6666667 -Setting "VICTORY_AMBIENT=1.0;VICTORY_AMBIENT_COLOR=0.4;VICTORY_MAX_STEP_MS=100;VICTORY_MESH_COUNTS=0;VICTORY_PIPELINE_WORKERS=12;VICTORY_PIPELINE_LOWEST=0;VICTORY_TEXTURE_NO_WAIT=0;VICTORY_AMBIENT_SHADE=1,0.6,0.45;VICTORY_BORDERLESS=1;VICTORY_OUTPUT=3840x2160;VICTORY_AMBIENT_STABLE=2,0.6,0.03;VICTORY_AMBIENT_SETTLE=800,3,1.5;VICTORY_AMBIENT_ROOM=0.3;VICTORY_PORT_CBV=0;VICTORY_PORT_CONSTANTS=0"
set "result=%errorlevel%"
echo.
echo Recording ended.
pause
exit /b %result%
