@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem v16-door: DOOR FIX KEPT: same as Play-v16-fps but renderer port 5 off (no double car door). Standing bench: 27.2 fps / 19.6 1%% low / 12 frames over 50 ms.
rem Isolated: original launcher, executable and saves are untouched. Frame times go to stability-state\runs\v16-door-<time>.
set "session=%~dp0..\..\.."
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Run-Stability.ps1" -Exe "%session%\stability-build\versions\v15\victory.exe" -StateDir "%session%\stability-state" -Tag v16-door -RenderScale 0.6666667 -Setting "VICTORY_AMBIENT=1.0;VICTORY_AMBIENT_COLOR=0.4;VICTORY_MAX_STEP_MS=100;VICTORY_MESH_COUNTS=0;VICTORY_PIPELINE_WORKERS=12;VICTORY_PIPELINE_LOWEST=0;VICTORY_TEXTURE_NO_WAIT=0;VICTORY_AMBIENT_SHADE=1,0.6,0.45;VICTORY_BORDERLESS=1;VICTORY_OUTPUT=3840x2160;VICTORY_AMBIENT_STABLE=2,0.6,0.03;VICTORY_AMBIENT_SETTLE=800,3,1.5;VICTORY_AMBIENT_ROOM=0.3;VICTORY_REFLECT_CAP=1.5;VICTORY_PORT_CBV=0;VICTORY_CARD_WINDOWS_MB=1024;VICTORY_WINDOWS_BAR_MB=1024;VICTORY_TEXTURE_ROOM_PERCENT=90"
set "result=%errorlevel%"
echo.
echo Recording ended.
pause
exit /b %result%
