@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem v8 (t1-nocbv, native 1.00): TEST: renderer port 5 off (constants copied, not read in place) - LOD cross-fade flicker.
rem Isolated: original launcher, executable and saves are untouched. Frame times go to stability-state\runs\v8-t1-nocbv-<time>.
set "session=%~dp0..\..\.."
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Run-Stability.ps1" -Exe "%session%\stability-build\versions\v8\victory.exe" -StateDir "%session%\stability-state" -Tag v8-t1-nocbv -RenderScale 1.0 -Setting "VICTORY_AMBIENT=1.0;VICTORY_AMBIENT_COLOR=0.4;VICTORY_MAX_STEP_MS=100;VICTORY_MESH_COUNTS=0;VICTORY_PIPELINE_WORKERS=12;VICTORY_PIPELINE_LOWEST=0;VICTORY_TEXTURE_NO_WAIT=0;VICTORY_PORT_CBV=0"
set "result=%errorlevel%"
echo.
echo Recording ended.
pause
exit /b %result%
