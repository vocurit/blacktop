@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem v12 RECOMMENDED: the console arrangement - game outputs 4K (UI laid out as designed), renders the 3D at 2/3 = native 2560x1440, borderless window covering the screen (picture scaled 4K to 1440p). v9 settings otherwise. Alt+F4 to quit. Walking bench: 25.6 fps avg, 17.8 1%% low.
rem Isolated: original launcher, executable and saves are untouched. Frame times go to stability-state\runs\v12-4k-<time>.
set "session=%~dp0..\..\.."
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Run-Stability.ps1" -Exe "%session%\stability-build\versions\v12\victory.exe" -StateDir "%session%\stability-state" -Tag v12-4k -RenderScale 0.6666667 -Setting "VICTORY_AMBIENT=1.0;VICTORY_AMBIENT_COLOR=0.4;VICTORY_MAX_STEP_MS=100;VICTORY_MESH_COUNTS=0;VICTORY_PIPELINE_WORKERS=12;VICTORY_PIPELINE_LOWEST=0;VICTORY_TEXTURE_NO_WAIT=0;VICTORY_AMBIENT_SHADE=0,0.6;VICTORY_BORDERLESS=1;VICTORY_OUTPUT=3840x2160"
set "result=%errorlevel%"
echo.
echo Recording ended.
pause
exit /b %result%
