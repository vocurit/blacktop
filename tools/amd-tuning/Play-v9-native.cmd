@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem v9 BEST CONFIRMED (native 1.00): v8 exe (XAsync lock-up fix, Alt+F4) + mesh counts off + 12 pipeline workers + texture refresh waits (black sign) + crease shade off (black grass/dirt) + ambient 1.0 / colour 0.4 + game time real down to 10 fps.
rem Isolated: original launcher, executable and saves are untouched. Frame times go to stability-state\runs\v9-native-<time>.
set "session=%~dp0..\..\.."
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Run-Stability.ps1" -Exe "%session%\stability-build\versions\v8\victory.exe" -StateDir "%session%\stability-state" -Tag v9-native -RenderScale 1.0 -Setting "VICTORY_AMBIENT=1.0;VICTORY_AMBIENT_COLOR=0.4;VICTORY_MAX_STEP_MS=100;VICTORY_MESH_COUNTS=0;VICTORY_PIPELINE_WORKERS=12;VICTORY_PIPELINE_LOWEST=0;VICTORY_TEXTURE_NO_WAIT=0;VICTORY_AMBIENT_SHADE=0,0.6"
set "result=%errorlevel%"
echo.
echo Recording ended.
pause
exit /b %result%
