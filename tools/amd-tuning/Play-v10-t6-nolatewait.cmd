@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem v10 FLICKER TEST t6-nolatewait: v9 (best confirmed) + ONE change: card no longer sees title memory rewritten after submission (per-frame data race test)
rem Walk/drive 3-4 minutes toward trees, bushes, fences, poles. Report: flicker same / less / gone, and anything new.
set "session=%~dp0..\..\.."
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Run-Stability.ps1" -Exe "%session%\stability-build\versions\v8\victory.exe" -StateDir "%session%\stability-state" -Tag v10-t6-nolatewait -RenderScale 1.0 -Setting "VICTORY_AMBIENT=1.0;VICTORY_AMBIENT_COLOR=0.4;VICTORY_MAX_STEP_MS=100;VICTORY_MESH_COUNTS=0;VICTORY_PIPELINE_WORKERS=12;VICTORY_PIPELINE_LOWEST=0;VICTORY_TEXTURE_NO_WAIT=0;VICTORY_AMBIENT_SHADE=0,0.6;VICTORY_LATE_WAIT=0"
set "result=%errorlevel%"
echo.
echo Recording ended.
pause
exit /b %result%
