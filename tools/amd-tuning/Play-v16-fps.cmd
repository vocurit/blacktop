@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem v16-fps: FPS FIRST (recommended): v15 + renderer port 5 back ON + 1 GB card windows (VICTORY_CARD_WINDOWS_MB/VICTORY_WINDOWS_BAR_MB=1024) + texture ceiling 90%% of VRAM. Standing bench: 30.0 fps (cap) / 25.9 1%% low / 0 frames over 50 ms vs v15 24.2 / 17.6 / 87. Known: the double car door comes back (port 5).
rem Isolated: original launcher, executable and saves are untouched. Frame times go to stability-state\runs\v16-fps-<time>.
set "session=%~dp0..\..\.."
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Run-Stability.ps1" -Exe "%session%\stability-build\versions\v15\victory.exe" -StateDir "%session%\stability-state" -Tag v16-fps -RenderScale 0.6666667 -Setting "VICTORY_AMBIENT=1.0;VICTORY_AMBIENT_COLOR=0.4;VICTORY_MAX_STEP_MS=100;VICTORY_MESH_COUNTS=0;VICTORY_PIPELINE_WORKERS=12;VICTORY_PIPELINE_LOWEST=0;VICTORY_TEXTURE_NO_WAIT=0;VICTORY_AMBIENT_SHADE=1,0.6,0.45;VICTORY_BORDERLESS=1;VICTORY_OUTPUT=3840x2160;VICTORY_AMBIENT_STABLE=2,0.6,0.03;VICTORY_AMBIENT_SETTLE=800,3,1.5;VICTORY_AMBIENT_ROOM=0.3;VICTORY_REFLECT_CAP=1.5;VICTORY_PORT_CBV=1;VICTORY_CARD_WINDOWS_MB=1024;VICTORY_WINDOWS_BAR_MB=1024;VICTORY_TEXTURE_ROOM_PERCENT=90"
set "result=%errorlevel%"
echo.
echo Recording ended.
pause
exit /b %result%
