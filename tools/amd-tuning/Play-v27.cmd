@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem v27 (BEST, versions27): v26 + VICTORY_NEUTRAL_WHEN_FULL (on in this exe): texture slots the card has no room for, or whose memory went, show neutral gray instead of black (the black roads / dirt / car panels of long city sessions). City spot standing 33.2 / 23.5, city walk 27.9 / 10.2 (82 frames > 50 ms). Same no-wait setting as v26: report black signs; fallback Play-v24.cmd.
rem Isolated: original launcher, executable and saves are untouched. Frame times go to stability-state\runs\v27-<time>.
set "session=%~dp0..\..\.."
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Run-Stability.ps1" -Exe "%session%\stability-build\versions\v27\victory.exe" -StateDir "%session%\stability-state" -Tag v27 -RenderScale 0.6666667 -Setting "VICTORY_AMBIENT=1.0;VICTORY_AMBIENT_COLOR=0.4;VICTORY_MAX_STEP_MS=100;VICTORY_MESH_COUNTS=0;VICTORY_PIPELINE_WORKERS=12;VICTORY_PIPELINE_LOWEST=0;VICTORY_TEXTURE_NO_WAIT=1;VICTORY_AMBIENT_SHADE=1,0.6,0.45;VICTORY_BORDERLESS=1;VICTORY_OUTPUT=3840x2160;VICTORY_AMBIENT_STABLE=2,0.6,0.03;VICTORY_AMBIENT_SETTLE=800,3,1.5;VICTORY_AMBIENT_ROOM=0.3;VICTORY_REFLECT_CAP=1.5;VICTORY_PORT_CBV=1;VICTORY_CARD_WINDOWS_MB=1024;VICTORY_WINDOWS_BAR_MB=1024;VICTORY_TEXTURE_ROOM_PERCENT=90;VICTORY_TEXTURE_LOOK_MS=250;VICTORY_WARM_BAD=0;VICTORY_WC_NO_BACK=1;VICTORY_WC_NO_BACK_MIN_KB=1024;VICTORY_POOL_DISCARD_BELOW_MB=6144;VICTORY_PIPELINE_BOOK=1"
set "result=%errorlevel%"
echo.
echo Recording ended.
pause
exit /b %result%
