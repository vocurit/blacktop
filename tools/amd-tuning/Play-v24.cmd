@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem v24 (BEST for now, same exe as v22): v23 + a pipeline warm-up before every start (Run-Stability.ps1: victory warm --used with these settings; city spot 1% low 9.5 -> 22.7, worst frame 283 -> 51 ms) + VICTORY_PIPELINE_BOOK=1 (new pipelines met in play are written down, so the next start warms them too).
rem Isolated: original launcher, executable and saves are untouched. Frame times go to stability-state\runs\v24-<time>.
set "session=%~dp0..\..\.."
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Run-Stability.ps1" -Exe "%session%\stability-build\versions\v22\victory.exe" -StateDir "%session%\stability-state" -Tag v24 -RenderScale 0.6666667 -Setting "VICTORY_AMBIENT=1.0;VICTORY_AMBIENT_COLOR=0.4;VICTORY_MAX_STEP_MS=100;VICTORY_MESH_COUNTS=0;VICTORY_PIPELINE_WORKERS=12;VICTORY_PIPELINE_LOWEST=0;VICTORY_TEXTURE_NO_WAIT=0;VICTORY_AMBIENT_SHADE=1,0.6,0.45;VICTORY_BORDERLESS=1;VICTORY_OUTPUT=3840x2160;VICTORY_AMBIENT_STABLE=2,0.6,0.03;VICTORY_AMBIENT_SETTLE=800,3,1.5;VICTORY_AMBIENT_ROOM=0.3;VICTORY_REFLECT_CAP=1.5;VICTORY_PORT_CBV=1;VICTORY_CARD_WINDOWS_MB=1024;VICTORY_WINDOWS_BAR_MB=1024;VICTORY_TEXTURE_ROOM_PERCENT=90;VICTORY_TEXTURE_LOOK_MS=250;VICTORY_WARM_BAD=0;VICTORY_WC_NO_BACK=1;VICTORY_WC_NO_BACK_MIN_KB=1024;VICTORY_POOL_DISCARD_BELOW_MB=6144;VICTORY_PIPELINE_BOOK=1"
set "result=%errorlevel%"
echo.
echo Recording ended.
pause
exit /b %result%
