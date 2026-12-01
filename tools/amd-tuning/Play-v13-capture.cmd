@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem v13 CAPTURE (diagnostics build, a bit slower): play normally; press F9 the moment a glitch shows (double car door, sky reflections on the garage floor, flicker). Each F9 saves 3 frames with every render step into stability-state\captures (about 10 s of stutter while it saves). Press F9 at most a few times per session.
rem Isolated: original launcher, executable and saves are untouched. Frame times go to stability-state\runs\v13-capture-<time>.
set "session=%~dp0..\..\.."
if not exist "%session%\stability-state\captures" mkdir "%session%\stability-state\captures"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Run-Stability.ps1" -Exe "%session%\stability-build\versions\v13-diag\victory.exe" -StateDir "%session%\stability-state" -Tag v13-capture -RenderScale 0.6666667 -Setting "VICTORY_AMBIENT=1.0;VICTORY_AMBIENT_COLOR=0.4;VICTORY_MAX_STEP_MS=100;VICTORY_MESH_COUNTS=0;VICTORY_PIPELINE_WORKERS=12;VICTORY_PIPELINE_LOWEST=0;VICTORY_TEXTURE_NO_WAIT=0;VICTORY_AMBIENT_SHADE=1,0.6,0.45;VICTORY_BORDERLESS=1;VICTORY_OUTPUT=3840x2160;VICTORY_AMBIENT_STABLE=2,0.6,0.03;VICTORY_AMBIENT_SETTLE=800,3,1.5;VICTORY_AMBIENT_ROOM=0.3;VICTORY_CAPTURE=%session%\stability-state\captures;VICTORY_CAPTURE_KEY=1;VICTORY_DUMP_TARGETS=1;VICTORY_CAPTURE_FULL=1"
set "result=%errorlevel%"
echo.
echo Recording ended.
pause
exit /b %result%
