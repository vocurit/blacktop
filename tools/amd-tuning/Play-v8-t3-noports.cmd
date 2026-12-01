@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem v8 (t3-noports, native 1.00): TEST: ports 1 and 5 off (upstream pop-10: palms stable).
rem Isolated: original launcher, executable and saves are untouched. Frame times go to stability-state\runs\v8-t3-noports-<time>.
set "session=%~dp0..\..\.."
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Run-Stability.ps1" -Exe "%session%\stability-build\versions\v8\victory.exe" -StateDir "%session%\stability-state" -Tag v8-t3-noports -RenderScale 1.0 -Setting "VICTORY_AMBIENT=1.0;VICTORY_AMBIENT_COLOR=0.4;VICTORY_MAX_STEP_MS=100;VICTORY_MESH_COUNTS=0;VICTORY_PIPELINE_WORKERS=12;VICTORY_PIPELINE_LOWEST=0;VICTORY_TEXTURE_NO_WAIT=0;VICTORY_PORT_CBV=0;VICTORY_PORT_CONSTANTS=0"
set "result=%errorlevel%"
echo.
echo Recording ended.
pause
exit /b %result%
