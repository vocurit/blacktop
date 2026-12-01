@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem v22 (candidate, versions22): v21 + VICTORY_WC_NO_BACK=1 (MIN_KB=1024; upstream 8a59cb3: shader writes into copies of write-combined title memory stay on the card: copying back 10.3 -> 3.1 ms, standing 30.4 -> 32.4 fps) + VICTORY_CAST_ALIAS (on by default: the R32 lighting buffers the title samples as R9G9B9E5 are one castable texture, not 26 copies a frame through buffers).
rem Isolated: original launcher, executable and saves are untouched. Frame times go to stability-state\runs\v22-<time>.
set "session=%~dp0..\..\.."
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Run-Stability.ps1" -Exe "%session%\stability-build\versions\v22\victory.exe" -StateDir "%session%\stability-state" -Tag v22 -RenderScale 0.6666667 -Setting "VICTORY_AMBIENT=1.0;VICTORY_AMBIENT_COLOR=0.4;VICTORY_MAX_STEP_MS=100;VICTORY_MESH_COUNTS=0;VICTORY_PIPELINE_WORKERS=12;VICTORY_PIPELINE_LOWEST=0;VICTORY_TEXTURE_NO_WAIT=0;VICTORY_AMBIENT_SHADE=1,0.6,0.45;VICTORY_BORDERLESS=1;VICTORY_OUTPUT=3840x2160;VICTORY_AMBIENT_STABLE=2,0.6,0.03;VICTORY_AMBIENT_SETTLE=800,3,1.5;VICTORY_AMBIENT_ROOM=0.3;VICTORY_REFLECT_CAP=1.5;VICTORY_PORT_CBV=1;VICTORY_CARD_WINDOWS_MB=1024;VICTORY_WINDOWS_BAR_MB=1024;VICTORY_TEXTURE_ROOM_PERCENT=90;VICTORY_TEXTURE_LOOK_MS=250;VICTORY_WARM_BAD=0;VICTORY_WC_NO_BACK=1;VICTORY_WC_NO_BACK_MIN_KB=1024"
set "result=%errorlevel%"
echo.
echo Recording ended.
pause
exit /b %result%
