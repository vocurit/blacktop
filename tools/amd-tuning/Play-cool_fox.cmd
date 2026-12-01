@echo off
rem Starts cool_fox (built from Desktop\cool_fox) on the dump in C:\Games\victory\game.
rem Same settings as cool_fox's own Play-VIctory.cmd, with its own cache and save
rem folders so VIctory-7900XTX's saves and caches stay untouched.
setlocal EnableExtensions DisableDelayedExpansion

set "VICTORY_GAME_DIR=%~dp0game"
set "runner=%~dp0cool_fox-build\release\victory.exe"
if not exist "%runner%" (
  echo cool_fox is not built yet: %runner% is missing. 1>&2
  exit /b 2
)
if not exist "%VICTORY_GAME_DIR%\game_scarlett_master.exe" (
  echo No game_scarlett_master.exe in %VICTORY_GAME_DIR%. 1>&2
  exit /b 2
)

rem Kept apart from VIctory-7900XTX (which uses %LOCALAPPDATA%\victory\cache and \data).
set "VICTORY_CACHE_DIR=%LOCALAPPDATA%\VIctory\cache-pareto"
set "VICTORY_DATA_DIR=%LOCALAPPDATA%\VIctory\data-cool_fox"
rem Ignore VIctory-7900XTX's victory.toml.
set "VICTORY_CONFIG=%~dp0cool_fox-victory.toml"
if not exist "%VICTORY_CONFIG%" type nul > "%VICTORY_CONFIG%"

if not defined VICTORY_AMBIENT_AIR set "VICTORY_AMBIENT_AIR=1.5"
if not defined VICTORY_TEXTURE_NO_WAIT set "VICTORY_TEXTURE_NO_WAIT=1"
if not defined VICTORY_RELAY set "VICTORY_RELAY=2"
if not defined VICTORY_WIDE_BACK set "VICTORY_WIDE_BACK=1"
if not defined VICTORY_CARD_REHASH_RUNS set "VICTORY_CARD_REHASH_RUNS=1"
if not defined VICTORY_JOIN_COPIES set "VICTORY_JOIN_COPIES=1"
if not defined VICTORY_INDIRECT_WINDOW set "VICTORY_INDIRECT_WINDOW=1"
if not defined VICTORY_RELAY_COPY set "VICTORY_RELAY_COPY=1"
if not defined VICTORY_CARD_STEPS set "VICTORY_CARD_STEPS=2"
if not defined VICTORY_INDIRECT_BATCH set "VICTORY_INDIRECT_BATCH=2"
if not defined VICTORY_MAP_THREADS set "VICTORY_MAP_THREADS=1"
if not defined VICTORY_CARD_AWAKE set "VICTORY_CARD_AWAKE=1"
if not defined VICTORY_SHOW_AFTER set "VICTORY_SHOW_AFTER=1"
if not defined VICTORY_AMBIENT set "VICTORY_AMBIENT=0.8"
if not defined VICTORY_THIN set "VICTORY_THIN=1"
if not defined VICTORY_JOIN_PARTS set "VICTORY_JOIN_PARTS=8"
if not defined VICTORY_UPLOAD_AHEAD set "VICTORY_UPLOAD_AHEAD=1"
if not defined VICTORY_LEVELS_ON_DEMAND set "VICTORY_LEVELS_ON_DEMAND=1"
if not defined VICTORY_CARD_BUFFERS_MIN_KB set "VICTORY_CARD_BUFFERS_MIN_KB=64"
if not defined VICTORY_LOG if not defined RUST_LOG set "VICTORY_LOG=warn"

"%runner%" run "%VICTORY_GAME_DIR%\game_scarlett_master.exe" --console series-s --execute
exit /b %errorlevel%
