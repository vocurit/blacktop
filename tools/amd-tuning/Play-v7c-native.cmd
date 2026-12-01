@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem v7c TEST (native 1.00): v7b + VICTORY_AMBIENT_SHADE=0 (no crease darkening in the bounced-light stand-in). Tests whether grass/dirt in shadow going pitch black comes from the creases shade killing all bounced light in dense foliage.
rem Isolated: original launcher, executable and saves are untouched.
set "session=%~dp0..\..\.."
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Run-Stability.ps1" -Exe "%session%\stability-build\versions\v6\victory.exe" -StateDir "%session%\stability-state" -Tag v7c-native -RenderScale 1.0 -Setting "VICTORY_AMBIENT=1.0;VICTORY_AMBIENT_COLOR=0.6;VICTORY_MAX_STEP_MS=100;VICTORY_MESH_COUNTS=0;VICTORY_PIPELINE_WORKERS=12;VICTORY_PIPELINE_LOWEST=0;VICTORY_TEXTURE_NO_WAIT=0;VICTORY_AMBIENT_SHADE=0,0.6"
set "result=%errorlevel%"
echo.
echo Recording ended.
pause
exit /b %result%
