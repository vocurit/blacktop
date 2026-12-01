@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem v12-light TEST: v12-4k + steadier stand-in light: a lamp in view counts at most 2x the mean light (was 4x), the light estimate settles over 0.8 s (was 0.25 s), rooms get at least 25%% of daylight (was 12%%). Report: does the screen still brighten/darken when a lamp comes into view, and are night streets / interiors better or washed out?
rem Isolated: original launcher, executable and saves are untouched. Frame times go to stability-state\runs\v12-light-<time>.
set "session=%~dp0..\..\.."
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Run-Stability.ps1" -Exe "%session%\stability-build\versions\v12\victory.exe" -StateDir "%session%\stability-state" -Tag v12-light -RenderScale 0.6666667 -Setting "VICTORY_AMBIENT=1.0;VICTORY_AMBIENT_COLOR=0.4;VICTORY_MAX_STEP_MS=100;VICTORY_MESH_COUNTS=0;VICTORY_PIPELINE_WORKERS=12;VICTORY_PIPELINE_LOWEST=0;VICTORY_TEXTURE_NO_WAIT=0;VICTORY_AMBIENT_SHADE=0,0.6;VICTORY_BORDERLESS=1;VICTORY_OUTPUT=3840x2160;VICTORY_AMBIENT_STABLE=2,0.6,0.03;VICTORY_AMBIENT_SETTLE=800,3,1.5;VICTORY_AMBIENT_ROOM=0.25"
set "result=%errorlevel%"
echo.
echo Recording ended.
pause
exit /b %result%
