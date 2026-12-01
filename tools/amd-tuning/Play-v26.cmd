@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem v26 (BEST for the city, versions25 exe): v24 + VICTORY_TEXTURE_NO_WAIT=1 - texture refreshes no longer wait for the title remapping its streaming pages (they waited 47-87 ms a frame on all threads while moving; a texture that cannot be read at that moment keeps its old contents and is read again next time). City walk, two pairs: 1% low 11.5 / 11.6 vs 8.8 / 7.3, frames over 50 ms 128 / 142 vs 200 / 243. WATCH FOR black road signs or black textures (v7b turned this off for a black sign on an older build); if they appear, use Play-v24.cmd.
rem Isolated: original launcher, executable and saves are untouched. Frame times go to stability-state\runs\v26-<time>.
set "session=%~dp0..\..\.."
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Run-Stability.ps1" -Exe "%session%\stability-build\versions\v25\victory.exe" -StateDir "%session%\stability-state" -Tag v26 -RenderScale 0.6666667 -Setting "VICTORY_AMBIENT=1.0;VICTORY_AMBIENT_COLOR=0.4;VICTORY_MAX_STEP_MS=100;VICTORY_MESH_COUNTS=0;VICTORY_PIPELINE_WORKERS=12;VICTORY_PIPELINE_LOWEST=0;VICTORY_TEXTURE_NO_WAIT=1;VICTORY_AMBIENT_SHADE=1,0.6,0.45;VICTORY_BORDERLESS=1;VICTORY_OUTPUT=3840x2160;VICTORY_AMBIENT_STABLE=2,0.6,0.03;VICTORY_AMBIENT_SETTLE=800,3,1.5;VICTORY_AMBIENT_ROOM=0.3;VICTORY_REFLECT_CAP=1.5;VICTORY_PORT_CBV=1;VICTORY_CARD_WINDOWS_MB=1024;VICTORY_WINDOWS_BAR_MB=1024;VICTORY_TEXTURE_ROOM_PERCENT=90;VICTORY_TEXTURE_LOOK_MS=250;VICTORY_WARM_BAD=0;VICTORY_WC_NO_BACK=1;VICTORY_WC_NO_BACK_MIN_KB=1024;VICTORY_POOL_DISCARD_BELOW_MB=6144;VICTORY_PIPELINE_BOOK=1"
set "result=%errorlevel%"
echo.
echo Recording ended.
pause
exit /b %result%
