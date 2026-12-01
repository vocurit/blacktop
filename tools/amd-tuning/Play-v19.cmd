@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem v19 (current best): v17 (4K UI, borderless, port 5 on + card windows, door fixed) on the v19 exe: the trees' instance culling no longer adds into uninitialised shared memory (LDS accumulator setup hoisted to the shader's start; VICTORY_LDS_INIT_HOIST). Still camera: tree flicker from ~every other frame (v17) to a single-frame drop every few seconds. First launch re-translates shaders once (cache already warmed by our tests).
rem Isolated: original launcher, executable and saves are untouched. Frame times go to stability-state\runs\v19-<time>.
set "session=%~dp0..\..\.."
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Run-Stability.ps1" -Exe "%session%\stability-build\versions\v19\victory.exe" -StateDir "%session%\stability-state" -Tag v19 -RenderScale 0.6666667 -Setting "VICTORY_AMBIENT=1.0;VICTORY_AMBIENT_COLOR=0.4;VICTORY_MAX_STEP_MS=100;VICTORY_MESH_COUNTS=0;VICTORY_PIPELINE_WORKERS=12;VICTORY_PIPELINE_LOWEST=0;VICTORY_TEXTURE_NO_WAIT=0;VICTORY_AMBIENT_SHADE=1,0.6,0.45;VICTORY_BORDERLESS=1;VICTORY_OUTPUT=3840x2160;VICTORY_AMBIENT_STABLE=2,0.6,0.03;VICTORY_AMBIENT_SETTLE=800,3,1.5;VICTORY_AMBIENT_ROOM=0.3;VICTORY_REFLECT_CAP=1.5;VICTORY_PORT_CBV=1;VICTORY_CARD_WINDOWS_MB=1024;VICTORY_WINDOWS_BAR_MB=1024;VICTORY_TEXTURE_ROOM_PERCENT=90"
set "result=%errorlevel%"
echo.
echo Recording ended.
pause
exit /b %result%
