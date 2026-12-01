@echo off
rem cool_fox tuned for the RX 7800 XT (profile "amd-final" as Series S + 64 KiB card buffers, release build):
rem Series S, VIctory-7900XTX's settings, 8 copy-back threads, title buffers of 64 KiB and up on the card,
rem 1 GiB scratch pool, 12 pipeline builders, light estimate without the sky's tint.
rem Saves: %LOCALAPPDATA%\VIctory\data-cool_fox
setlocal EnableExtensions DisableDelayedExpansion

set "game=%~dp0game\game_scarlett_master.exe"
set "runner=%~dp0cool_fox-build\release\victory.exe"
if not exist "%runner%" ( echo Not built: %runner% 1>&2 & exit /b 2 )
if not exist "%game%" ( echo No game at %game% 1>&2 & exit /b 2 )

rem Start from a clean set of VICTORY_ variables.
for /f "delims==" %%v in ('set VICTORY_ 2^>nul') do set "%%v="

set "VICTORY_CONFIG=%~dp0cool_fox-victory.toml"
if not exist "%VICTORY_CONFIG%" type nul > "%VICTORY_CONFIG%"
set "VICTORY_CACHE_DIR=%LOCALAPPDATA%\VIctory\cache-pareto"
set "VICTORY_DATA_DIR=%LOCALAPPDATA%\VIctory\data-cool_fox"

rem VIctory-7900XTX's settings (scripts\play.ps1)
set VICTORY_TEXTURE_NO_WAIT=1
set VICTORY_RELAY=2
set VICTORY_WIDE_BACK=1
set VICTORY_CARD_REHASH_RUNS=1
set VICTORY_JOIN_COPIES=1
set VICTORY_INDIRECT_WINDOW=1
set VICTORY_RELAY_COPY=1
set VICTORY_CARD_STEPS=2
set VICTORY_INDIRECT_BATCH=2
rem (a number in the release build: the diag build reads "1" as on = 8 threads, the release build as 1 thread)
set VICTORY_MAP_THREADS=8
set VICTORY_TITLE_PRIORITIES=0
set VICTORY_CARD_AWAKE=1
set VICTORY_SHOW_AFTER=1
set VICTORY_AMBIENT=0.8
set VICTORY_D3D12_DRED=light
set VICTORY_SKIP_PIPELINES=none
set VICTORY_THIN=1
set VICTORY_JOIN_PARTS=8
set VICTORY_UPLOAD_AHEAD=1
rem Tuned for this PC
set VICTORY_LAND_THREADS=8
set VICTORY_LAND_SKIP=1
rem Title buffers of 64 KiB and up copied to the card's memory (cool_fox's own launcher uses this too)
set VICTORY_CARD_BUFFERS_MIN_KB=64
rem Keep up to 1 GiB of spare list scratch chunks (needs the amd/rx7800xt-tuning build): 18 fps avg, 13.6 low
set VICTORY_SCRATCH_KEEP=1
rem Trees flickering: 12 pipeline builders at below-normal priority (8 at the lowest on a 32 GB PC).
rem Pipelines are pre-built into the driver's cache with "victory warm" (redo after a driver or translator change).
set VICTORY_PIPELINE_WORKERS=12
set VICTORY_PIPELINE_LOWEST=0
rem Purple trees at sunset: keep the light estimate's brightness and shading, 35 %% of its colour (branch build)
set VICTORY_AMBIENT_COLOR=0.35
rem Helpers of the submitting thread stay awake 200 us between jobs (+0.3 fps, paired runs)
set VICTORY_WIDE_SPIN=200
rem A thread asks Windows about written title memory between submissions (+0.3 fps avg, +0.5 low, paired runs)
set VICTORY_ASK_EARLY=2
rem Warnings only: no per-second statistics written while playing
set VICTORY_LOG=warn

pushd "%~dp0"
rem Series S: renders at a lower resolution, ~25-30 %% faster here (19-20 fps vs 15-17 standing; 2026-11-26)
"%runner%" run "%game%" --console series-s --execute
set "code=%errorlevel%"
popd
exit /b %code%
