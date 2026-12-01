@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem v17 (candidate: fps + door): v16-fps settings (port 5 on, 1 GB card windows, texture ceiling 90%%) on the v17 exe, which watches the constant buffers port 5 reads in place and copies only the ones the title rewrites before the card has run them (VICTORY_PORT_CBV_WATCH, on by default) - meant to fix the double car door without the ~3 fps of port 5 off. Standing bench (uncapped, same scene): v17 29.3 / 20.8 vs v16-fps 29.4 / 21.4. Test: open a car door 3-4 times (the first open may still show it for about a second).
rem Isolated: original launcher, executable and saves are untouched. Frame times go to stability-state\runs\v17-<time>.
set "session=%~dp0..\..\.."
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Run-Stability.ps1" -Exe "%session%\stability-build\versions\v17\victory.exe" -StateDir "%session%\stability-state" -Tag v17 -RenderScale 0.6666667 -Setting "VICTORY_AMBIENT=1.0;VICTORY_AMBIENT_COLOR=0.4;VICTORY_MAX_STEP_MS=100;VICTORY_MESH_COUNTS=0;VICTORY_PIPELINE_WORKERS=12;VICTORY_PIPELINE_LOWEST=0;VICTORY_TEXTURE_NO_WAIT=0;VICTORY_AMBIENT_SHADE=1,0.6,0.45;VICTORY_BORDERLESS=1;VICTORY_OUTPUT=3840x2160;VICTORY_AMBIENT_STABLE=2,0.6,0.03;VICTORY_AMBIENT_SETTLE=800,3,1.5;VICTORY_AMBIENT_ROOM=0.3;VICTORY_REFLECT_CAP=1.5;VICTORY_PORT_CBV=1;VICTORY_CARD_WINDOWS_MB=1024;VICTORY_WINDOWS_BAR_MB=1024;VICTORY_TEXTURE_ROOM_PERCENT=90"
set "result=%errorlevel%"
echo.
echo Recording ended.
pause
exit /b %result%
