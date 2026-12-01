@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem v7b TEST (native 1.00): v7-native + VICTORY_TEXTURE_NO_WAIT=0 (texture refreshes wait for the title to finish writing). Tests whether LOD-distance flicker of trees/grass/bushes/trash is half-streamed textures.
rem Isolated: original launcher, executable and saves are untouched. Frame times go to stability-state\runs\v7b-native-<time>.
set "session=%~dp0..\..\.."
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Run-Stability.ps1" -Exe "%session%\stability-build\versions\v6\victory.exe" -StateDir "%session%\stability-state" -Tag v7b-native -RenderScale 1.0 -Setting "VICTORY_AMBIENT=1.0;VICTORY_AMBIENT_COLOR=0.6;VICTORY_MAX_STEP_MS=100;VICTORY_MESH_COUNTS=0;VICTORY_PIPELINE_WORKERS=12;VICTORY_PIPELINE_LOWEST=0;VICTORY_TEXTURE_NO_WAIT=0"
set "result=%errorlevel%"
echo.
echo Recording ended. The run folder printed above contains your measurements.
pause
exit /b %result%
