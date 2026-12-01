@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem v10 FLICKER TEST t10-warmbad0: v9 + VICTORY_WARM_BAD=0 - 110 pipelines on a stale Nov 27 driver-crash list are compiled again (0 crashes in our test), ~20-60 draws a frame that were never drawn now draw.
rem Walk/drive 3-4 minutes toward trees, bushes, fences, poles. Report: flicker same / less / gone, and anything new.
set "session=%~dp0..\..\.."
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Run-Stability.ps1" -Exe "%session%\stability-build\versions\v8\victory.exe" -StateDir "%session%\stability-state" -Tag v10-t10-warmbad0 -RenderScale 1.0 -Setting "VICTORY_AMBIENT=1.0;VICTORY_AMBIENT_COLOR=0.4;VICTORY_MAX_STEP_MS=100;VICTORY_MESH_COUNTS=0;VICTORY_PIPELINE_WORKERS=12;VICTORY_PIPELINE_LOWEST=0;VICTORY_TEXTURE_NO_WAIT=0;VICTORY_AMBIENT_SHADE=0,0.6;VICTORY_WARM_BAD=0"
set "result=%errorlevel%"
echo.
echo Recording ended.
pause
exit /b %result%
