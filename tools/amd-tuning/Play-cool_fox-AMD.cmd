@echo off
rem cool_fox tuned for the RX 7800 XT (Xbox Series X, true native 2560x1440 @ 1.00 render scale, release build):
rem Full console-faithful unskipped lighting/GI/reflections (PROBE_RAYS=2 + MESH_COUNTS=1 + AMBIENT=0.8 + AMBIENT_AIR=1.5 + AMBIENT_SETTLE=250,3,1.5 + NAN_GUARD=1),
rem ALL 83,562 known pipelines pre-warmed into AMD DxCache, VICTORY_SOFT_VIEWS=copies (eliminates 6-7+ block CopyPageMappingsBatchX driving freezes),
rem VICTORY_ALLOCATOR_RENEW=512 (prevents multi-minute command allocator RAM/VRAM creep), 32 GB RAM / 16 GB VRAM anti-collapse headroom.
rem Saves: %LOCALAPPDATA%\VIctory\data-cool_fox
rem Shaders & pipelines: pre-translated and warmed into %LOCALAPPDATA%\VIctory\cache-pareto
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

rem Native 1440p 1.00 render scale (Xbox Series X, zero downscaling)
set VICTORY_OUTPUT=2560x1440
set VICTORY_RENDER_SCALE=1.0

rem Full console-faithful lighting & picture correctness (NO RT/GI passes skipped!)
rem PROBE_RAYS=2: compile-time empty-BVH sky-dome GI when RT builder is off -> bit-for-bit identical to PROBE_RAYS=1 with zero dead BVH VGPR bloat
set VICTORY_PROBE_RAYS=2
rem MESH_COUNTS=1: dynamic SetMeshOutputCounts(v,p) lowered from GS_ALLOC_REQ (all 8,865 mesh shaders) -> cuts RDNA 3 parameter/LDS over-allocation and redundant emitIndices
set VICTORY_MESH_COUNTS=1
rem NAN_GUARD=1: clamps NaN->0 / +-Inf->+-65504 on float pixel exports -> eliminates indoor NaN starfield fireflies
set VICTORY_NAN_GUARD=1
rem Stand-in directional indoor bounce light + volumetric air bound + clock-paced doorway settle (fixes indoor blackout & doorway exposure flash)
set VICTORY_AMBIENT=0.8
set VICTORY_AMBIENT_COLOR=0.35
set VICTORY_AMBIENT_AIR=1.5
set VICTORY_AMBIENT_SETTLE=250,3,1.5
rem Material-class depth plane updated before tiled lighting; exact list alias tracking; complete character face bakes
set VICTORY_PLANE_NOW=1
set VICTORY_LIST_ALIAS_EXACT=1
set VICTORY_BAKE_TEXTURES_MS=10000
set VICTORY_EARLY_TEXTURES_MS=20

rem Open-world 6-7+ block driving freeze elimination & 32 GB RAM / 16 GB VRAM headroom
rem SOFT_VIEWS=copies: keeps GPU CopyPageMappingsBatchX views in books alone (verified 0 diff pages; cuts 2,500ms/5s kernel map stalls -> <50ms)
set VICTORY_SOFT_VIEWS=copies
rem ALLOCATOR_RENEW=512: renews D3D12 command allocators after heavy recordings to stop multi-GB RAM/VRAM creep over long drives
set VICTORY_ALLOCATOR_RENEW=512
set VICTORY_LEVELS_ON_DEMAND=0
set VICTORY_RESIDENCY=1
set VICTORY_POOL_DISCARD=1
set VICTORY_POOL_CAP=1
set VICTORY_POOL_RAW_PCT=94
set VICTORY_TEXTURE_ROOM_PERCENT=94
set VICTORY_SCRATCH_SPARE_MB=256

rem Lossless CPU draw-setup & upload optimizations
set VICTORY_TABLE_NAMED_ONLY=1
set VICTORY_TABLE_MEMO=1
set VICTORY_UP_QUEUE=1
set VICTORY_JOIN_BARRIERS=1
set VICTORY_JOIN_PARTS=24
set VICTORY_JOIN_LISTS=128
set VICTORY_HEAP_SYNC_EARLY=2

rem Tree-flicker & driving-dip fixes
rem INDIRECT_REST=0 prevents one bad indirect record from dropping remaining foliage draws in the same list
set VICTORY_INDIRECT_REST=0
rem PORT_DESCRIPTORS=0 eliminates ~200 missed bindless descriptor writes/frame from unhooked title writers at zero FPS cost
set VICTORY_PORT_DESCRIPTORS=0
set VICTORY_PORT_CONSTANTS=1
set VICTORY_PORT_CBV=1
set VICTORY_PORT_GUARD=1
set VICTORY_PORT_JOURNAL=1

rem AMD RDNA 3 / RX 7800 XT + i7-14700K core pipeline settings
set VICTORY_TEXTURE_NO_WAIT=1
set VICTORY_RELAY=2
set VICTORY_WIDE_BACK=1
set VICTORY_CARD_REHASH_RUNS=1
set VICTORY_JOIN_COPIES=1
set VICTORY_INDIRECT_WINDOW=1
set VICTORY_RELAY_COPY=1
set VICTORY_CARD_STEPS=2
set VICTORY_PLACED_ORDER=1
set VICTORY_MANY_CARD_STEPS=1
set VICTORY_INDIRECT_BATCH=2
rem (a number in the release build: diag reads "1" as 8 threads, release reads "1" as 1 thread)
set VICTORY_MAP_THREADS=8
set VICTORY_TITLE_PRIORITIES=0
set VICTORY_CARD_AWAKE=1
set VICTORY_SHOW_AFTER=1
set VICTORY_D3D12_DRED=light
set VICTORY_SKIP_PIPELINES=none
set VICTORY_THIN=1
set VICTORY_UPLOAD_AHEAD=1
set VICTORY_LAND_THREADS=8
set VICTORY_LAND_SKIP=1
set VICTORY_CARD_BUFFERS_MIN_KB=64

rem Pipeline cache & compilation: ALL 83,562 known pipelines are pre-warmed in AMD DxCache (SAMPLERS_MADE intentionally OFF!).
rem 24 ms wait covers DxCache hits (median 0.8 ms, p90 16 ms) with zero mesh pop-in, while rare unseen shaders compile asynchronously on 8 E-core workers without freezing the game.
set VICTORY_PIPELINE_WORKERS=8
set VICTORY_PIPELINE_LOWEST=1
set VICTORY_PIPELINE_WAIT_MS=24
set VICTORY_SCREEN_WAIT_MS=500

rem Warnings only: no per-second statistics written while playing
set VICTORY_LOG=warn

pushd "%~dp0"
"%runner%" run "%game%" --console series-x --execute
set "code=%errorlevel%"
popd
exit /b %code%
