@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem v13 TEST (interiors): v12-light (4K UI, borderless, steadier stand-in light) on the v13 exe + crease shade back ON with a floor: VICTORY_AMBIENT_SHADE=1,0.6,0.45 (corners and contact areas darken, but never below 45%% of the light, so grass in shadow cannot go black), rooms >= 30%% of daylight. Report: interiors less flat? any black grass/dirt again?
rem Isolated: original launcher, executable and saves are untouched. Frame times go to stability-state\runs\v13-<time>.
set "session=%~dp0..\..\.."
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Run-Stability.ps1" -Exe "%session%\stability-build\versions\v13\victory.exe" -StateDir "%session%\stability-state" -Tag v13 -RenderScale 0.6666667 -Setting "VICTORY_AMBIENT=1.0;VICTORY_AMBIENT_COLOR=0.4;VICTORY_MAX_STEP_MS=100;VICTORY_MESH_COUNTS=0;VICTORY_PIPELINE_WORKERS=12;VICTORY_PIPELINE_LOWEST=0;VICTORY_TEXTURE_NO_WAIT=0;VICTORY_AMBIENT_SHADE=1,0.6,0.45;VICTORY_BORDERLESS=1;VICTORY_OUTPUT=3840x2160;VICTORY_AMBIENT_STABLE=2,0.6,0.03;VICTORY_AMBIENT_SETTLE=800,3,1.5;VICTORY_AMBIENT_ROOM=0.3"
set "result=%errorlevel%"
echo.
echo Recording ended.
pause
exit /b %result%
