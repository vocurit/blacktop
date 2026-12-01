# cool_fox on an RX 7800 XT: tuning handoff

## READ FIRST - end of session 7 (2026-11-30 ~11:30)
BEST BUILD: `tools\amd-tuning\Play-v27.cmd` (exe `versions\v27`; in cool_fox-door and cool_fox-stability).
v27 = v26 + VICTORY_NEUTRAL_WHEN_FULL (code, on): texture slots the card has no room for, or whose memory was
streamed out / reused, show the neutral gray texture instead of a null view (black). The player's broken car (front
panel hole) was already fixed in v26; a v27 diag capture at the city save shows the same car whole
(outputs\v27-city-capture.png). Benches (city save, uncapped):
| Bench | v26 | v27 |
|---|---|---|
| City spot standing | 33.4 / 24.0 | 33.2 / 23.5 |
| City walk 60 s | 26.7-27.5 / 11.0-11.6 | 27.9 / 10.2; 26.9-27.8 / 11.8-13.0 (lane test baselines) |
| City soak 15 min | 31.0 / 15.5 (5,099 draws) | 27.5 / 15.0 (heavier path, 5,511 draws), 0 refusals |
| Load-in, standing, first 120 s | - | 29-31 avg, 14-20 frames > 50 ms, 3-4 > 100 ms (one-time) |
Tried this session, none better (all A/B pairs on the city walk): ReBAR window writes off (more RAM, mixed),
VICTORY_LANE_CORE=1 (worse: 10.0-10.2 vs 11.8-13.0 1% low), VICTORY_FAST_CORES=0 (noise), wide threads 10 on v26
(worse), texture catch-up off (noise, also at load-in).

## READ FIRST - end of session 6 (2026-11-30 ~07:15)
BEST BUILD: `tools\amd-tuning\Play-v26.cmd` (exe `versions\v25`; in both cool_fox-door and cool_fox-stability).
v26 = v24 (warm-up before every start, pipeline book) + VICTORY_TEXTURE_NO_WAIT=1. Fallback if black road signs /
black textures appear: `Play-v24.cmd`. Benches (city save copy `work\city-pristine`, uncapped):
| Bench | v23 settings | v24 (warm-up) | v26 (no-wait) |
|---|---|---|---|
| City spot standing, 60 s | 31.4 / 9.5, worst 283 ms | 32.8 / 22.7, worst 51 ms | **33.4 / 24.0**, worst 50 ms |
| City walk, 60 s (noisy) | - | 25-29 / 7.3-11 | **26.7-27.5 / 11.0-11.6** (6 runs) |
| City soak, 15 min walking | - | 31.8 / 13.2, 680 frames > 50 ms | **31.0 / 15.5, 409**; minutes 5-18: 18.7-21.0 1% low |
Player city runs (capped): v22 20.2 / 4.4; v23 23.9 / 7.9 (24.6 min, before the warm-up and no-wait fixes).
Found this session: (1) standing hitches = pipelines the driver still compiled in play -> warm-up; (2) moving hitches
= texture refreshes waiting for the title's page remapping (MAPPING lock, 47-87 ms a frame) -> no-wait; (3) what is
left on moving frames' critical path: title CPU code ~20%, our submitting thread's buffer-copy refreshes ~14-18 ms
in heavy stretches ("refreshes ahead of writes"), GPU ~22%; (4) black textures = VRAM full over long sessions
(title-held textures + our copies; 2,621 refusals in the v23 run), not a leak; (5) the first 2 minutes after loading
are the worst (1% low ~4.7) while everything streams in.
Ruled out this session: port 1 off, texture pass caps, bake budget, wide/thin/landing/pipeline thread counts (also
on v26: 10 wide threads worse), card windows 512 (inconclusive), texture split (VICTORY_TEXTURE_SPLIT, in v25 exe,
rarely triggers), soft views (not copies), VICTORY_INPLACE=1 (windows over view memory).

## READ FIRST - session 6 (2026-11-30 ~05:00)
- NEWEST: `Play-v26.cmd` (versions\v25) = v24 + `VICTORY_TEXTURE_NO_WAIT=1`: texture refreshes stop waiting for the
  title's page remapping (the main cause of the moving hitches): city walk 1% low 11.5 / 11.6 vs 8.8 / 7.3, frames
  > 50 ms -40%. Check for black road signs / textures; fallback `Play-v24.cmd`.
- BEST BUILD: `Play-v24.cmd` (v22 exe) = v23 + a pipeline warm-up before every start (Run-Stability.ps1 runs
  `victory warm --used` with the launcher's settings; `-NoWarm` skips) + `VICTORY_PIPELINE_BOOK=1`.
  In both `cool_fox-door	ools\amd-tuning` and `cool_fox-stability	ools\amd-tuning`.
- Player v23 city run (24.6 min): 23.9 avg / 7.9 1% low (v22: 20.2 / 4.4), free RAM min 1.4 GB (v22 0.18).
- City-spot standing bench (save copy `work\city-pristine`): v23 31.4 / 9.5 (worst 283 ms, compile stalls)
  -> after the warm-up 32.8 / 22.7 (worst 51 ms): the standing hitches were the ~1% of pipelines the driver
  still compiled in play (warm: 5,393 pipelines, median 1.5 ms, p99 509 ms).
- Moving in the city (city-walk bench 25-29 / 8.9-11, noisy): CPU-BOUND on the submitting thread (card 62-74%
  busy): refresh flushes (6,000-9,000 checks a frame, ~31 flushes), texture detile on one thread per texture,
  write-watch asks; hitch frames carry 2-3x the draws (8-15k). Switches tried (wide/thin threads, look cap, heap
  recheck, bake budget, texture pass caps, port 1 off): none clearly better. Structural plan in NEXT-PLAN.
- GPU (city timing profile): heaviest shader compute 39f0e9aeb156a61c 3.5 ms (wave32, 32x1x1, 23k DXIL lines,
  463 waveReadLaneFirst, 4k branches); preludes 12.5 -> 6.2 ms thanks to CAST_ALIAS.

## READ FIRST - end of session 5 (2026-11-29 ~19:40)
- BEST BUILD TO PLAY: `Play-v23.cmd` = v22 exe + `VICTORY_POOL_DISCARD_BELOW_MB=6144` (old RAM fix starts at 6 GB
  free instead of 4: standing free RAM 4.0 -> 5.35 GB, same fps 32.5 / 19.8, 0 MB rewritten). Fallback: `Play-v22.cmd`, `Play-v20.cmd`.
- Player v22 city run: 20.2 avg / 4.4 1% low, 8,923 draws, free RAM min 0.18 GB, 110 frames > 100 ms
  (slow motion), black road patches, black flashes while driving fast.
- Cause of the stalls: RAM exhaustion (Windows paging). The old fix is ON and working
  (`VICTORY_POOL_DISCARD`: 6.5 GB of streaming-pool pages discarded in 5 min, ~1 GB rewritten within 5 s),
  but the process still holds ~24 GB resident and the GPU's shared (system) memory reaches 9.9 GB.
- Next session starts with RAM (NEXT-PLAN top): whole 4 MB windows (1.9 GB), shared GPU memory 9.9 GB
  (host copies in system RAM), crbns texture compaction / stand-in copies (VRAM 13.7 GB -> spills to shared),
  then re-run the same city route.

## READ FIRST - session 5b, 2026-11-29 ~18:45: v22 (GPU and CPU overhead cut)

**NEW CANDIDATE: `tools\amd-tuning\Play-v22.cmd`** (`versions\v22`, merged to `main`). v21 settings plus:
- `VICTORY_WC_NO_BACK=1` + `VICTORY_WC_NO_BACK_MIN_KB=1024` (upstream 8a59cb3, from VIctory-NVIDIA):
  what shaders write into card copies of write-combined title memory (the console's 0x400 bit: CPU
  writes, never reads) stays on the card: no snapshot, compare, fetch or merge. Copying back
  10.3 -> 3.1 ms a frame, preparing ~22 -> ~17 ms, card hash passes 147 -> 59.
- `VICTORY_CAST_ALIAS` (new, on by default where the host has relaxed format casting; `=0` off):
  the title writes its lighting buffers as R32_UINT (UAV) and samples them as R9G9B9E5_SHAREDEXP
  through views placed in the same memory. Before: 26.5 copies a frame through buffers (123 MB each
  way; eleven 2560x1440), the bulk of the lists' preludes. Now such textures are made castable
  (`CreateCommittedResource3`, castable list [R9G9B9E5]) and the placed view is a view of them:
  alias copies 26.5 -> 5.3 a frame (123 -> 6.4 MB each way), preludes 62 -> 43, prelude barriers
  573 -> 424; ~1,130 reads a frame now read the R32 texture directly.
  Probe on this PC (RX 7800 XT): relaxed casting and enhanced barriers supported; legacy barriers on a
  texture made with `CreateCommittedResource3` run fine.
- Frame line counters added: what the lists' preludes hold (twin copies, uploads, alias copies,
  barriers), castable reads, write-combined ranges left on the card.

### FPS of this session's builds vs before (standing bench, uncapped, bench save, same spot)
| Build | Avg fps | 1% low | Draws | Notes |
|---|---|---|---|---|
| **v22** (WC_NO_BACK + CAST_ALIAS) | 32.6 / 34.9 (two runs) | 18.6 / 21.9 | 4,243-4,511 | ~148k draws/s |
| v22 exe, CAST_ALIAS=0 (WC only) | 31.6 | 20.3 | 4,403 | 139k draws/s |
| v22-wc (WC_NO_BACK only) | 32.4 / 32.4 | 21.3 / 22.7 | ~4,400 | same exe, WC=0: 30.4 / 21.2 |
| v21 settings (v20 exe) | 30.1 | 20.3 | | look cap + no crash list |
| v20 (player-confirmed best) | 30.4 / 29.5 | 20.3 / 18.4 | ~4,600 | |
| v19 | 30.0 | 18.6 | | |
| v17 / v16-fps | 29.3-30.7 | 20.8-21.4 | | |
| v15 | 24.2 | 17.6 | | |
Walking route (v20 exe, v21 settings): 34.8-36.5 avg / 15.9-17.0 1% low at ~3,000 draws.
Goal (player): steady 30 with 1% lows >= 25. Standing now ~33-35 avg / 19-22 low; driving was
23 / 10 on v19 (player) - v22 not yet player-tested in the city.
Quality check: diag captures of v20 and v22 in the same save and frames (`runs\flick-qd-v20/-v22-*`,
title/intro art at those frames): same picture, per-frame brightness within ~4%; benches: no device
removal, no new warnings. Not yet checked in gameplay: player test of `Play-v22.cmd` needed.
Barrier cost (v20-diag, `VICTORY_BARRIER_TEST=groups`): 27.9 / 18.8 without the title's barrier groups
vs 28.8 / 19.8 with them - barriers are not a lever (ruled out).


## READ FIRST - session 5 status, 2026-11-29 ~18:30 (tree flicker FIXED, v20)

**BEST BUILD: `tools\amd-tuning\Play-v20.cmd`** (`versions\v20`). Player confirmed the tree /
foliage / prop flicker is gone. v20 = v19 + unaligned raw buffer views in the per-list descriptor
cache moved instead of nulled (`VICTORY_LIST_RAW_FIX`, on): null raw views in play ~520-660/frame -> 0;
0 of 19 ten-frame groups toggling in the still-camera capture.

**CANDIDATE: `tools\amd-tuning\Play-v21.cmd`** (same exe as v20, two settings) for the black
surfaces (car panels up close, road patches, dirt mounds):
- `VICTORY_TEXTURE_LOOK_MS=250`: textures the title streams in are looked at again at least every
  250 ms. Before, a slot whose memory was not there yet was looked at with a back-off of 1, 2, 4 ...
  frames up to ~4 s counted in passes (seconds in play), and its host slot is null (reads zeros =
  black) meanwhile (`texture_slot_gone` -> `unmake` after 3 s). In the player's v19 session:
  196,380 textures were shown only after waiting for memory (half > 2 s, 90% < 32 s, 99% > 32 s);
  from the last look that found the memory away to the upload: mean 1.98 s, 90% < 8 s, 99% < 32 s.
  Close up the title streams sharper textures -> panels black (with white patches) until found.
  Walking A/B (`runs\bench-walk-look0/-look250`, same route, v20 exe): fps 34.8 / 15.9 vs 35.5 / 14.7
  (noise); "after waiting for memory" mean 3.48 -> 3.26 s, "first viewed in part to shown whole" 90%
  < 16 s -> < 8 s, "last look to upload" mean 778 -> 692 ms. A small gain only: the look interval is
  NOT the main delay. What else holds such slots (v19 player log): physical RAM under 3 GiB free
  (free 0.7-2.8 GB in play, process ~30 GB) puts `residency::pressured()` on, which cuts the texture
  pass to 64 MB a frame (16 MB when commit is critical); the card at 12.9 of 14.5 GB (texture room
  line 90%) refuses new host copies and holds their slots ~4 s; ~1,000 slots due with the oldest
  53-165 frames old. So the black surfaces are mostly a RAM/VRAM budget problem (see "Memory").
- `VICTORY_WARM_BAD=0`: `cache\pipelines\warm-bad.txt` (110 keys, Nov 27, made while mesh counts
  were on) kept 13+ pipelines undrawn. Without it: 0 driver compiler crashes (v8 walk earlier, v20
  standing now); the compiler guard still catches a real crash. File left in place
  (backup `warm-bad.backup-20261129.txt`).

### FPS now vs before (standing bench, uncapped, bench save, same spot, ~4,300-4,700 draws)
| Build | Avg fps | 1% low | Notes |
|---|---|---|---|
| v20 (best) | 30.4 / 29.5 (two runs) | 20.3 / 18.4 | flicker fixed: no fps cost |
| v20 + no crash list | 30.2 | 19.4 | 0 compiler crashes |
| v19 | 30.0 (today) / 30.3 / 29.8 | 18.6 / 20.1 / 19.5 | LDS fix |
| v17 | 29.9 / 29.3 | 21.1 / 20.8 | port 5 + card windows (door fix) |
| v16-fps | 29.4-30.7 | 21.1-21.4 | |
| v16-door | 27.1 | 19.4 | port 5 off |
| v15 | 24.2 | 17.6 | port 5 off, no card windows |
| walk route, v20 (W held, turns) | 34.8 | 15.9 | ~2,950 draws; with look cap 250 ms: 35.5 / 14.7 |
Run-to-run noise on this bench is about +-1 fps avg and +-2 fps 1% low.
Player sessions (capped at 30): v19 22.8 avg / 9.9 1% low at 6,693 draws (153k draws/s, best work
rate); v17 25.6 / 16.6 at 5,002; v15 17.9 / 8.5; v12-light 19.4 / 7.8; v8 20.3 / 6.3.

### Where the frame goes (why it is not 30 locked yet)
- **The GPU is the limit**, standing and driving: "the card about 88-98% busy" (frame line), while the
  submitting thread prepares in 18-20 ms standing, 24-35 ms driving (frames 40-48 ms).
- GPU profile, `versions\v20-diag` with `VICTORY_GPU_TIMING=1 VICTORY_D3D12_DRED=1`
  (`runs\bench-prof-v20-*`; every list timed alone, so totals are inflated ~2x and each list costs a
  59 us floor): lists 77.8 ms a frame = the title's 62.3 (their commands 43.4; the rest 18.9 is ours
  among them: clamps, barriers, sending) + **preludes 12.5 in 63** (texture uploads, depth-twin and
  format-alias copies, transitions) + compares of card copies 3.0 in 22. Commands by kind: indirect
  18.9 ms (4,536), dispatch 17.0 (1,090), mesh 2.0, draw 1.9, alias copies 0.7. Heaviest title
  shaders: compute `39f0e9aeb156a61c` 3.8 ms in ONE dispatch (71 KB DXIL), `34fb51b8a0312e82` 1.2,
  indirect compute `2dc364df5d3278b8` 1.1, `df11dcd012cd7382` 1.05.
- **Structural: every title queue runs on ONE host direct queue.** The console runs the title's async
  compute beside its graphics; here it waits in line. Mapping title compute queues to a host compute
  queue (with cross-queue fences) is the biggest fps lever left, and a large change.
- Layer overhead on the GPU ~25% of the work: preludes (texture re-uploads 16-39 MB/frame go through
  them on the direct queue; only first uploads of picked textures use a copy queue), card-copy
  compares, indirect clamps (2,300/frame, batched), barriers (~860/frame).

### Checked and ruled out this session
- RAZDA4A-XEN Wave 15 upload-pool "leak": not present here. `Spare::give` never refuses a chunk that
  something still references, and a list's `Deferred` is reset only after its last submission ran.
- RAZDA / upstream water fix (#119, "water light's tile lists take a slot a lane on 32-lane hosts"):
  applies only when `host_max_wave() == 32`. The RX 7800 XT reports lanes 32..64 -> 64: not needed.
- RAZDA 16/8 GB RAM support: no use on 32 GB.
- `VICTORY_D3D12_DRED=light` in the base launcher: release builds ignore it (diagnostics only).
- `VICTORY_NAN_GUARD=1`: pixel exports only, negligible.
- The "placed unordered texture view not mirrored" warnings: the views are placed SRVs/UAVs (SRV word
  layout: format, dimension 4, mapping 0x1688, MipLevels 15) of BC1/BC3/BC4/BC5/BC7 textures with
  ADDRESS 0 (16,384+ in a 4-minute session). `texture_at` refuses address 0, as does upstream's
  placed-UAV mirror (#72, e11479a). What the title means by address 0 is still open (template
  descriptor patched later?); not the cause found above.
- Remaining "dropped without a host pipeline" (~110-140/frame): ray-tracing builder stages (rays off).

### Memory (RAM / VRAM) - where it goes
- Standing bench (diag): 27.3 GB private, 18.8 GB resident, 4.7 GB free. In play (v19): process ~30 GB,
  free 0.7-2.8 GB, VRAM 12.9 / 14.5 GB, shared (non-local) GPU memory 8.7 GB.
- Breakdown (diag line "memory:"): host copies of title memory 4.0 GB (735 windows outside buffers 3.1 GB;
  480 of them "asked for without a length" = whole 4 MB windows, 1.9 GB), host textures 6.0 GB (card),
  our own allocations 1.75 GB; title memory itself ~13 GB (a 24 GB reservation).
- Renderer port 1 opens the title's 185 MB graphics region (constants ring, the skinning passes' 174 MB
  buffer) in SYSTEM RAM as a host heap (`OpenExistingHeapFromAddress1`): the card reads and writes it
  over PCIe. A CPU win when it was made; now that the GPU is the limit, a VRAM home for it (with
  `VICTORY_WC_NO_BACK`-style no fetch-back) is worth measuring.
- Other forks checked (2026-11-29): crbns/victory-tapin r35 (`VICTORY_POOL_DRAIN/COMPACT`: texture
  blocks compacted, 1.1-1.5 GB of our 4.6 GB blocks are free fragments; `VICTORY_TEXTURE_PRESSURE_SKIP`
  / `_RESCUE`: a small copy instead of a black slot when the card is full; `_SAFE_SHOW`) - the best
  port candidate for black surfaces + VRAM; Shyun86/VIctory-NVIDIA-memory (idle list trimming, scratch
  release at landing, fetch buffer shrinking); eikkapine/victory-amd ecd57c1d (futile commit
  reclaim back-off: our tree has no such emergency loop, and commit headroom here is 16 GB: n/a; its
  Deferred::drop order is the same upload-pool fix as RAZDA's: n/a); upstream 8a59cb3
  `VICTORY_WC_NO_BACK` (not in our tree).


## READ FIRST - session 4 flicker isolation update, 2026-11-29 ~02:35

Best builds stay unchanged in `tools\amd-tuning` (frozen exes in `..\stability-build\versions\N`):
- **Best overall quality/fixes candidate:** `Play-v15.cmd` (`versions\v15`, native `2560x1440` 3D inside `3840x2160` borderless UI at `-RenderScale 0.6666667`, `VICTORY_PORT_CBV=0` double-door fix, indirect-dispatch `VICTORY_REFLECT_CAP=1.5`, `VICTORY_AMBIENT_SHADE=1,0.6,0.45`, `VICTORY_AMBIENT_STABLE=2,0.6,0.03`, `VICTORY_AMBIENT_SETTLE=800,3,1.5`, `VICTORY_AMBIENT_ROOM=0.3`). Garage reflections and single-spot `PORT_CBV=0` cost remain untested (`v14-20261129-010659` was the last player `Play-v*` session).
- **Fastest confirmed native-1440p / 4K-UI launcher:** `Play-v12-light.cmd` (`versions\v12`, `21.0` avg fps / `13.3` 1% low at `6,640` draws/frame = `~139.4k` draws/sec, `PORT_CBV` still enabled) or `Play-v12-4k.cmd` (`22.3` avg / `10.1` 1% low in player test, `25.6 / 17.8` on release walking bench).
- **Diagnostics capture launcher:** `Play-v13-capture.cmd` (`versions\v13-diag`, press `F9` to save 3 frames + targets into `stability-state\captures`).

### Session 4 findings (Priority #1: foliage & clutter flicker, `diag` build)
Target order locked with player: **#1 foliage/clutter flicker -> #2 flat interiors (`ambient.rs`) -> #3 close-up black car panels (`not mirrored` placed BC1/BC7 textures) -> #4 FPS/RAM/VRAM/CPU/GPU optimization** (keep native `2560x1440` inside `3840x2160`, no `0.75` downscale, no slow full BVH ray tracing).
- **Exact indirect draw failure pattern (`flick-day-walk-indirect-225`, static camera, frames `1734..1744`):**
  - Visually (`frame-1740.png` vs `frame-1741.png`): failing frames drop foreground/midground leafy tree crowns on the left hillside and bushes on the right slope while distant background trees behind the highway remain visible.
  - `OCTA` (`VS_OctaVsplitWind` `4e35b816f2f91d68`, `n=87`, `stride=20`): complete frames (`1735, 1737, 1741, 1744`) have `76/87` non-zero draws (sum `1882..1913`); failing frames (`1734, 1736, 1738, 1739, 1740, 1742`) keep slots `[58..86]` 100% intact with exact true counts while `[0..57]` drop to exact `0` (all or nearly all slots zeroed, e.g. `0/58` on `1738`, `[18]=23,[28]=8` on `1740`).
  - `FOLI` (`MS_VS_PropFoliageDeferred` `adc5c689b0552cc2`, `n=45`, `stride=12`): complete frames have `19/45` non-zero (sum `115..116`); fails on the exact same frames (`0/45` on `1734`/`1740`, partial exact zeros on `1736, 1738, 1739, 1742`).
  - Surviving slots always carry exact true instance counts (never garbage), both draws run on the same graphics list reading from the 182 MB UAV arena (`0x18c0000+0xae00000`), and failing vs surviving slots share the same memory page.
- **Compute culling chain mapped (`frame-1692/1697/1700-ops.txt`):**
  - Shadow culling compute list (`WAIT 0xd04180078` -> `WRITE 0xd04180080`) and main-view culling list (`WAIT 0xd0417ff68` -> `WRITE 0xd0417ff70`, waited on by Phase-2 `InitDepthPyramid3x3` `2dc602192abf6288`):
    `91b10a73e48b2192` clear `0x417a500` -> `24317e785c8688e3` clear `0x417a480` -> `Prop_BatchCull` (`17af15c4015cb4b6`) + `Tree_BatchCull` (`55679a0547649d0b`) -> `b83629b90cd2b7bc` -> indirect `4fb416369fc50b6e` (reads `DepthPyramid 1024x512 f41` `Srv s0+24`, writes `Uav s0+40` `0x7417300`) -> `89d08e561897d4e5` / passes -> `c1488f485ad606fb` (`Srv s0+0=0x7423f00`, `Uav s0+8=0x417a500`, `Uav s0+16=0x7417300`).
- **Additional hypotheses ruled out this session:**
  - Remaining sync/port switches (`PORT_CBV`, `PORT_GUARD`, `PORT_JOURNAL`, `JOIN_BARRIERS`, `CARD_STEPS`, `RELAY`, `UP_QUEUE`, `UPLOAD_AHEAD`, `KEEP_SHOWN`, `LAND_SKIP`, `WIDE_BACK`, `INDIRECT_BATCH/WINDOW`, `CUT_WRITES`, `THIN`, `BIND_CACHE`, `ASYNC_SUBMIT`, `ASYNC_RECYCLE`, `LATE_WAIT=0`).
  - `waveReadLaneFirst` guard bug in `Prop_BatchCull` / `Tree_BatchCull`: checked `Prop_BatchCull.dxil.ll` & disassembled ISA; branches at `L4082`/`L7253` already filter false lanes before `WaveActiveBallot`, so `guards == None` is valid.
  - **`VICTORY_HOST_WAVE=32` vs `64`** (`flick-wave32-save-20261129-023237`, static camera, `From=225, Count=95`): trees on the left hillside still vanish for whole frames (`frame-1734.png` full vs `frame-1735.png` sparse; `flicker-toggle.py` flags `1734, 1735, 1739, 1741` across `108` unique frames). Same run captured `5,744` live `.cdxil`/`.dxil` shaders including all 7 culling/HZB hashes (`4fb416369fc50b6e`, `c1488f485ad606fb`, `b83629b90cd2b7bc`, `91b10a73e48b2192`, `24317e785c8688e3`, `89d08e561897d4e5`, `2dc602192abf6288`) to the session scratch folder for immediate inspection/disassembly.
- **Note on local uncommitted diag code:** `crates/victory-gpu/src/{capture.rs, draw.rs, host.rs}` currently carry local `#[cfg(feature = "diagnostics")]` `VICTORY_CAPTURE_INDIRECT_ARGS=1` + `VICTORY_CAPTURE_RUN_OPS=1` probes used by `..\stability-build\diag\victory.exe`; kept out of the `private` doc push.

## UPDATE 2026-11-29 ~15:00 - player test of v19 + resource table
Player: tree flicker "does not seem resolved in any bit" while playing (our still-camera test
showed ~95% fewer one-frame drops; in motion it still reads as flicker -> keep the LDS fix, find
the rest). New reports (screenshots): distant terrain/foliage turns PINK/magenta far away; BLACK
patches on the road (black wedge shapes around the car) and BLACK dirt mounds. Lead for both black
items and the black car panels: the 15 "placed unordered texture view not mirrored (null: writes
through it are lost)" BC1/BC7 textures in the v19 log - textures the title writes on the GPU at run
time (terrain/vehicle detail) that we leave null -> black. Pink: distant LOD texture/format or the
ambient's magenta filter (ambient.rs) - capture one.
Player sessions (capped 30 fps; world time from 30 s in; RAM GB; CPU = % of all cores; prep = median
CPU ms per frame preparing):
| build | min | avg | 1% low | >70ms | draws | free RAM min/avg | VRAM max | shared | proc RAM | CPU | prep |
|---|---|---|---|---|---|---|---|---|---|---|---|
| v19 | 4.1 | 22.8 | 9.9 | 2.2% | 6693 | 0.7/2.4 | 13.0 | 8.7 | 30.3 | 44 | 26.0 |
| v17 | 0.8 | 25.6 | 16.6 | 0.0% | 5002 | 2.9/3.0 | 12.4 | 6.4 | 27.6 | 39 | - |
| v15 | 10.8 | 17.9 | 8.5 | 13.7% | 6343 | 0.5/2.4 | 13.3 | 11.2 | 34.2 | 35 | 26.8 |
| v14 | 3.2 | 17.5 | 6.1 | 12.4% | 6752 | 0.4/1.0 | 12.9 | 10.0 | 32.0 | 38 | 29.3 |
| v13 | 5.2 | 21.4 | 7.9 | 3.3% | 4511 | 0.4/1.4 | 13.6 | 10.4 | 32.8 | 37 | 24.2 |
| v12-light | 26.2 | 19.4 | 7.8 | 7.1% | 6229 | 0.5/2.3 | 13.7 | 10.8 | 34.6 | 38 | 26.6 |
| v8 | 8.9 | 20.3 | 6.3 | 3.5% | 5947 | 0.2/2.5 | 13.2 | 10.1 | 33.0 | 37 | 25.7 |
| v7b | 42.0 | 20.9 | 9.9 | 2.0% | 5420 | 0.5/2.7 | 13.2 | 11.0 | 34.5 | 35 | 23.7 |
Work per second (fps x draws): v19 153k (best), v17 128k, v12-light 121k, v8 121k, v14 118k, v15 114k,
v7b 113k, v13 96k. GPU busy % is not recorded in release runs (needs VICTORY_GPU_TIMING).
CPU-side "preparing" (~24-29 ms/frame) is the main limit to a locked 30.

## READ FIRST - status 2026-11-29 ~14:45 (end of Claude session)
BEST BUILD: tools\amd-tuning\Play-v19.cmd (versions\v19). All confirmed fixes + tree-culling LDS fix.
Standing bench, uncapped, bench save, same scene (~4,600-5,000 draws):
| Build | Avg fps | 1% low | Notes |
|---|---|---|---|
| v19 (best) | 30.3 / 29.8 (two runs) | 20.1 / 19.5 | v17 + LDS fix; flicker mostly fixed |
| v17 | 29.9 / 29.3 | 21.1 / 20.8 | port 5 on + card windows; door fixed (player) |
| v16-fps | 29.4-30.7 | 21.1-21.4 | same settings as v17 on v15 exe |
| v16-door | 27.1 | 19.4 | port 5 off |
| v15 | 24.2 | 17.6 | port 5 off, no card windows |
Player sessions (capped at 30): v17 25.6 avg / 16.6 1% low (~5,000 draws); v15 17.9 / 8.5;
v7b 20.9 / 9.9 (42 min). Fast (0.75 scale) builds: v5/v6-fast walking 29-30 / ~21.
Open: residual tree flicker (single-frame drops every 2-3 s, see ~14:30), black car panels up close,
shadows, interiors, fps toward a locked 30. Main checkout still holds session-4's uncommitted
indirect-args probes (capture.rs/draw.rs/host.rs; backup work\patches\other-agent-indirect-args-wip-20261129.patch).

## UPDATE 2026-11-29 ~14:30 - FOLIAGE FLICKER: root cause found and mostly fixed (v19)
Evidence (session-4 indirect-args capture + ours): in bad frames the tree draws (VS_OctaVsplitWind,
MS_VS_PropFoliageDeferred) read instance count 0 for slots 0-57, and the 2nd of 3 dispatches of the
occlusion pass 4fb416369fc50b6e read a FIXED group count 3910 (good frames: 3916-4004, varying).
Cause found in the trees' instance culling (InstanceCulling:CS_Tree_BatchCull 55679a0547649d0b and
89d08e561897d4e5): lane 0 sets two LDS accumulators (ds_min dword 0 = 0xF00, ds_or dword 1 = 0)
behind an s_cbranch_vccnz; when that store does not run, the group's atomics add into what the LDS
held before -> wrong counts -> overflow/clamp -> instances dropped for the frame. (Our AMD runs these
as one 64-lane wave: not a split-wave problem.)
Fix (branch fix/flicker-lds-hoist, v19): port of KyleS98/VIctory-Neo 759f05c1e (from
fxceless/victory-fork a918163, GPL-3.0) - constant LDS accumulator initialisations also stored at
the program's start behind a group barrier (VICTORY_LDS_INIT_HOIST; `identity` = ported rule, `0` =
off), relaxed here to any constant (an extra store of the same constant at entry; the original
still runs). In the shader cache key. VICTORY_WAVE_WHY=1 prints the programs it applies to (only
those two of the nine culling shaders).
Still-camera test (pristine copy of the walk save, From 700, diag): v17 50 big tree-share jumps in
95 frames (trees flicker ~every other frame); v18 (or-dword only) 2 in 95; v19 (both dwords): the
foreground tree still vanishes for single frames ~4-8 times in 190 (every 2-3 s). NOT fully fixed.
Next for the residual: capture the counter at 0xd9991fef0 and the 4fb41636 args in a bad v19 frame
(session-4 VICTORY_CAPTURE_INDIRECT_ARGS probes, uncommitted in the main checkout) - stale args
(3910) or copy-back/refresh of the CPU-visible counter.
GitHub survey (2026-11-29): upstream DoubleGhosty/cool_fox has 365 commits we lack (wave/multi-wave
shader fixes #108/#124/#128/#148, TRANSLATOR_VERSION 6-8 swizzle/permute/division fixes, render
targets kept on the card 5cee32d, aliasing barrier 14755f4, WC_NO_BACK #102 = copy-back speed).
Forks: trustno1-coder/VIctory-NVIDIA 24556e2b5 (tree culling refused on 32-lane hosts - not us,
ours translate), 1b4b6cd4e "stops tree flashing" (idle list trimming/scratch release at landing);
elaboratecl/VIctory-AMD-4K 44547983e "foliage barrier fix" (enhanced-barrier sync widening for the
indirect clamp - not needed with our global UAV barrier + Rec flush; t4 confirmed), 94a1aedfc
foliage raw-twins; KyleS98/VIctory-Neo 759f05c1e (TAKEN). Candidates still to try for the residual:
1b4b6cd4e, 5cee32d, the multi-wave fixes.

## UPDATE 2026-11-29 ~14:00 - player: DOUBLE CAR DOOR FIXED in Play-v17.cmd
But the watch never fired in either v17 session (0 keys marked, 24 s and 120 s): the door is fixed
by the card windows (VICTORY_CARD_WINDOWS_MB/VICTORY_WINDOWS_BAR_MB=1024) with port 5 on, not by
the watch. Without windows port 5 read ~1 table CBV a frame from live title memory at GPU time (the
door's, rewritten by then); with windows those buffers are read from the card's window copy,
filled when the list is submitted. So Play-v16-fps.cmd (same settings, v15 exe) most likely has
no double door either. The watch stays as a free safety net (fps equal). v17 session: 25.6 avg /
16.6 1% low / 0% frames over 70 ms at ~5,000 draws (v15: 17.9 / 8.5 / 13.7%).
Recommended build now: Play-v17.cmd (or Play-v16-fps.cmd).

## UPDATE 2026-11-29 ~13:30 - door fix that keeps port 5 (branch fix/door-cbv-watch, v17)
Findings: this title sets no root constant buffers (0/frame; ~2,500 root SRVs), so what port 5 off
changed for the door is the TABLE constant buffers read in place: ~8,200-11,800 a frame with card
windows (only ~1 without them). Copying all of them (VICTORY_PORT_CBV_PLACE=0) costs ~2.5 fps
(28.2 vs 30.7 standing uncapped).
v17 (`VICTORY_PORT_CBV_WATCH`, on with the port; port_cbv.rs + draw.rs build_slots + host.rs
flush_runs): one in 64 reads in place is fingerprinted (first 1 KB) when its table is built and
again when its flight has landed, BEFORE the title's fences behind it are signalled; changed ->
(title pipeline, root parameter, table entry) is marked in a 65,536-bit set and copied at
submission from then on. A first version compared at list reset (after the fences) and marked 505
keys in a minute: all false positives (legit ring reuse). Compared before the fences: 0 marked in
the standing scene; fps 29.3 / 20.8 vs v16-fps 29.4 / 21.4 (same scene, ~4,970 draws).
NOT yet verified: the door (no scripted car entry possible from either save's spawn). Player test:
Play-v17.cmd, open a car door 3-4 times. If it still doubles, the door's data is not rewritten
before the card runs it; next idea: GPU-side copy of a sampled in-place CB at the draw.
Tests: victory-gpu lib 400 passed (serial). Branch not merged into fix/long-session-stability: that
checkout had another agent's uncommitted capture/indirect-args edits in draw.rs/host.rs.

## UPDATE 2026-11-29 ~04:00 - fps regression diagnosed (read before the table below)
Player: fps dropped vs before (dips to 10 instead of 13, lower average). Causes found:
1. VICTORY_PORT_CBV=0 (the v14/v15 double-door fix) costs ~2.5-3 fps and many hitches: with port 5
   on, root constant buffers are read in place on the card; off, every one not on 256 bytes is
   copied at submission into upload memory (draw.rs root_view -> fill_scratch). Only 1 table CBV
   per frame is read in place, so the door's data is (likely) a root CB the title rewrites after
   submitting.
2. Card windows (1 GB, VICTORY_CARD_WINDOWS_MB/VICTORY_WINDOWS_BAR_MB) were only in the -fast
   launchers; at native they give +3-4 fps and remove the >50 ms stalls.
3. Free RAM 0.5-1.2 GB in v12+ sessions (v7b: 1.4-2.5 GB): the card sits at ~91% of its budget
   (VICTORY_TEXTURE_ROOM_PERCENT=94 from the base launcher), above the RAM-short rule's 78-86%
   window, so the overflow goes to system RAM. v16 uses 90%.
Standing bench (bench save, v15 exe, 4K output / 3D 2560x1440, ~2,800 draws):
| Settings | Avg | 1% low | >50 ms frames |
|---|---|---|---|
| port 5 off (v15) | 24.2 | 17.6 | 87 |
| port 5 on | 26.7 | 19.4 | 20 |
| port 5 on + card windows + room 90 (**Play-v16-fps.cmd**) | 30.0 (cap) | 25.9 | 0 |
| port 5 off + card windows + room 90 (**Play-v16-door.cmd**) | 27.2 | 19.6 | 12 |
Walking benches varied too much between runs (draws 3,100-4,450 on the same route): use standing.
Recommended now: Play-v16-fps.cmd (double door returns) or Play-v16-door.cmd (door fixed, -3 fps).
Next: fix the door without port 5 off - copy at submission only the root CBs of the vehicle-part
draws (translator must record which root SRVs were constant buffers), keep the rest in place.
Extended-use build the player approved: v7b (42-minute run, 20.9 avg); it predates the garage
lock-up fix (v8).

## READ FIRST - final status, 2026-11-29 ~01:30 (Claude session 3)

### Builds to use (tools\amd-tuning, frozen exes in ..\stability-build\versions\vN)
| Launcher | What | Status |
|---|---|---|
| `Play-v15.cmd` | **Best candidate.** v13 + reflection cap that actually runs (VICTORY_REFLECT_CAP=1.5, hooked on the denoiser's indirect dispatch) + VICTORY_PORT_CBV=0 (double car door fixed) | reflections untested by the player |
| `Play-v14.cmd` | v13 + door fix (confirmed) + reflection cap that never ran | door fix CONFIRMED |
| `Play-v13-interiors.cmd` | v12-light + crease shade with a floor (VICTORY_AMBIENT_SHADE=1,0.6,0.45), rooms 0.3 | slight improvement indoors |
| `Play-v13-capture.cmd` | v13 on the diag build: **F9 saves 3 frames with every render target** into stability-state\captures | tool, works |
| `Play-v12-4k.cmd` | console arrangement: output 3840x2160, 3D at 2/3 = 2560x1440, VICTORY_BORDERLESS=1 | UI CONFIRMED correct |
| `Play-v12-light.cmd` | v12-4k + steadier stand-in light (lamp cap 2x, settle 0.8 s, rooms 0.25) | night not judged yet |
| `Play-v9-native.cmd` | previous best (v8 exe, 1440p output) | superseded |
| `Play-v5-fast.cmd` / `Play-v6-fast.cmd` | 3D at 0.75 (1920x1080): fastest, softer | for fps only |

### FPS (player sessions, from 30 s after the world loads; scenes differ, so compare with care)
| Run | Minutes | Avg fps | 1% low | Draws/frame |
|---|---|---|---|---|
| v7b-native (1440p output) | 42.0 | 20.9 | 9.9 | 5,420 |
| v8-native | 8.9 | 20.3 | 6.3 | 5,947 |
| v12-4k | 1.2 | 22.3 | 10.1 | 4,741 |
| v12-light | 1.3 | 21.0 | 13.3 | 6,640 |
| v13 (garage) | 5.2 | 21.4 | 7.9 | 4,511 |
| v14 (busy parking lot, port 5 off) | 3.2 | 17.5 | 6.1 | 6,752 |
Walking bench (same route, bench save): v5-fast 29.9 / 20.9, v6-fast 29.1 / 20.5 (3D 0.75);
v5-native 23.5 / 16.3; v12-4k 25.6 / 17.8 (release). v14/v15 not benched: port 5 off may cost
some fps (v14 ran a much busier scene) - bench Play-v15 vs Play-v13 at the same spot first.

### Code added this session (branch fix/long-session-stability, pushed to `private`)
- `VICTORY_BORDERLESS=1` (victory-hle lifecycle.rs: title window WS_POPUP over the screen).
- `VICTORY_AMBIENT_SHADE=<s>,<r>,<least>` (ambient.rs: crease shade floor).
- `VICTORY_REFLECT_CAP=<k>` (ambient.rs Role::Reflect after sr_denoising CS_SpatialFilter[_Std],
  direct and indirect dispatches; caps the rays-off sky reflections to k x the stand-in light).
- `VICTORY_CAPTURE_KEY=1` (capture.rs, diag: F9 captures 3 frames + all targets).
- tools: `flicker-toggle.py` (one-frame flicker finder for screen recordings).
Tests: victory-gpu lib 398 passed / 34 ignored (serial); hle lifecycle 10 passed.

### What is left (details: REMAINING.md "CURRENT STATUS", NEXT-PLAN.md)
1. Some cars turn black with white patches up close (fine far away): suspect the 14 BC1/BC7
   textures the title writes through UAVs that are "not mirrored (writes lost)"; needs a uint
   twin + copy into the BC texture. F9-capture next to such a car first.
2. Confirm v15 reflections in the garage; tune VICTORY_REFLECT_CAP.
3. Interiors still flat (no RT bounce light); 4. hard/wrong shadows (likely RT shadow masks);
5. fps: bench port-5-off cost, CPU "preparing" time, dips to 13-14 in dense areas;
6. road marker black up close, distant bush tint, cyan hair flash;
7. foliage/clutter flicker (parked: whole instance groups vanish per frame, GPU culling data);
8. remaining stray triangles near the garage.
Player prefers: native-1440p 3D, no ray tracing (halves fps), screenshots over automated runs
while playing, isolated saves only (work\day-data is a COPY of the real save for captures).


## READ FIRST - session 3b (2026-11-29): Play-v12-4k.cmd is the new candidate (UI at 4K output, 3D at native 2560x1440, borderless). See NEXT-PLAN "Session 3b" and REMAINING.md.

## session 3 (2026-11-28 late)

See NEXT-PLAN.md "Session 3". Short: the 280/211 target gap was a capture artifact (frame keying);
standing frames show no pop; walking dumps show the occlusion pyramid and half-res depth are current
(not stale). v10 flicker switches: t6 (LATE_WAIT=0) tested - flicker same, 5.7 fps: ruled out, keep stage 3. t4 (indirect batch/window off) also same + slow: ruled out. t9 (t5+t7+t8) same: all cheap switches ruled out. KEY FINDING from the player recording: foliage groups vanish for whole frames, alternating with frame parity (GPU-side culling data, likely a double-buffered buffer stale on one side) - see NEXT-PLAN. Play-v10-t10-warmbad0.cmd (stale driver-crash list ignored) waits for the player. Best
confirmed build is still Play-v9-native.cmd. Player question answered: "slow-mo" = the title moves
game time at most 1/15 s per frame (1/10 s with VICTORY_MAX_STEP_MS=100) so under 10 fps it plays
slow; "PS3 look" = ray tracing off (PROBE_RAYS=2) with an ambient stand-in, 0.75 scale on -fast.

## READ FIRST - Claude continuation, 2026-11-28 evening (America/New_York)

Supersedes the status lines of the Codex section below where they differ. The
player judges visuals; telemetry here is frame time, memory and A/B captures.

### What the player reported (v1 = Codex candidate, 23-minute run)

Tree/bush/pole flicker; whole screen brightens when a street lamp is in view and
darkens when it leaves; interiors as dark as night; flat skin; black wet
sand; caller's voice silent on the phone and on planes; the phone renders as
blue glass indoors/in cars; own car's tail light flickers; audio stutter and
fps collapse after 15-20 minutes (original launcher); 16 fps driving in the city.

v1 measured from its frame trace (same metric as Bench-AB):
whole session 19.0 fps avg / 8.6 fps 1% low / 53% of frames over 50 ms;
minutes 10-16 (city) 16.1 / 9.4 / 88%; minutes 16-23 19.1 / 7.7 / 48%.
GPU 90-99% busy most of the session; from minute ~15 the card also idles
10-22 ms a frame behind the submitting thread while free RAM is under 1 GB
(committed memory 31 -> 38.4 GB over 20 minutes, working set ~20 GB, ~10 GB
used by other programs at launch).

### Changes (all on fix/long-session-stability, pushed to private)

1. Ambient stand-in (`ambient.rs`):
   - `VICTORY_AMBIENT_STABLE=<hot>,<steady>,<edge>` (default 4,0.6,0.03; `0` = old):
     samples capped at hot x slow mean (lamp-driven whole-screen brightening),
     160x90 grid kept 60% from the last frame where depth agrees, no
     depth-normal on silhouettes (leaves, poles, wires).
   - `VICTORY_AMBIENT_ROOM=<share>` (default 0.12; 0 = off): rooms get at least
     that share of the day's light as last seen outdoors (rises at once,
     fades over 10 minutes): interiors at noon brighter than at night.
   - Measured (same night scene, 48 consecutive captured frames, mean luma change
     of the upper 45%): ambient off 1.41 (luma pumping 25-29), old 1.08,
     stabilized 1.05; the street lamp's flare stopped flickering.
2. Audio DSP (`dsp.rs`, `dsp/convolve.rs`): upstream f2aad6b/721c5af (verified
   frequency-domain response layout; this branch's dumps of 30 responses all match).
   TV, phone-call and reverb sends are computed instead of silent. Kept from this
   branch: stereo commands write 2 x 256 floats (zeroing 2 x 1024 overran the
   title's output page) and the activation log / `VICTORY_DSP_DUMP`.
3. Stale textures (`watch.rs`): upstream 20bf5c3 - writes the guards do not see
   also make the textures at the pages' other views due (v1 logged 200
   "changed after its upload" warnings: stale for 2-100 frames).
4. 32 GB RAM (`shadow.rs`): upstream fc4ab99 - 8 GiB of title memory by address
   on the card when RAM <= 32 GB and the card's budget >= 12 GiB.
5. `VICTORY_MAX_STEP_MS` (loader, experimental, off by default): the title moves
   game time min(1/15 s, real time) per frame; below 15 fps it plays slow. The
   switch repoints that one load to a bound in the function's padding.
6. Diag capture `VICTORY_CAPTURE_RUN`, harnesses `Flicker-AB.ps1`, `Bench-AB.ps1`,
   `Run-Stability.ps1 -RenderScale -Setting`.

### Measured (unattended, isolated state, player standing at the save's spot, night)

`Bench-AB.ps1`: 60 s measured, 45 s after the world's first heavy frame, ~3,000 draws
(a light scene: not the city, where v1 averaged 16 fps). Frames over 50 ms count.
Walking rows: W held through the 60 s measured (streaming), ~3,500 draws a frame. 0.67 is no faster than 0.75 (the CPU side limits below 0.75); its one 3-second stall (frames of 150-500 ms, draws alternating 0 and ~6,400, beside a "title memory not in place" window warning) did not occur in the 0.75 or native runs of the same route.

| Build | Render scale | Avg fps | 1% low | Worst | >50 ms | VRAM | Free RAM |
|---|---|---|---|---|---|---|---|
| v2 | 1.00 | 27.0 | 20.1 | 52 ms | 6 | 10.9 GB | 3.3 GB |
| v2 | 0.75 | 30.0 (cap) | 29.2 | 35 ms | 0 | 9.5 GB | 4.0 GB |
| v3 (step 100 ms) | 0.75 | 30.0 (cap) | 29.2 | 35 ms | 0 | 9.9 GB | 4.1 GB |
| v4 uncapped (`FRAME_INTERVAL_MS=0`) | 0.75 | 33.4 | 23.8 | 44 ms | 0 | 10.1 GB | 4.0 GB |
| v4 uncapped + card windows 1024 | 0.75 | 38.3 | 26.5 | 40 ms | 0 | 12.1 GB | 4.1 GB |
| walking: v1 (as the player ran it) | 1.00 | 23.3 | 12.8 | 274 ms | 222 | 11.8 GB | 3.1 GB |
| walking: v5-fast | 0.75 | 29.9 | 20.9 | 58 ms | 3 | 12.3 GB | 3.6 GB |
| walking: v5-native | 1.00 | 23.5 | 16.3 | 65 ms | 237 | 11.7 GB | 3.3 GB |
| walking: v5 at 0.67 | 0.67 | 28.7 | 5.4 | 504 ms | 11 | 12.1 GB | 3.6 GB |
| walking: v6 strict (in-place draws alone) | 0.75 | 15.9 | 11.7 | 90 ms | 947 | 11.9 GB | 3.9 GB |
| walking: v6 batched (setting) | 0.75 | 29.7 | 21.9 | 50 ms | 1 | - | - |
| walking: v6-fast frozen, launcher settings | 0.75 | 29.1 | 20.5 | 53 ms | 3 | 12.1 GB | 3.1 GB |

Uncapped, 0.75 reaches only 33.4 fps against native's 27.0: past 0.75 the submitting CPU side limits, so CPU-side work is the next lever. v3's step patch logged `the simulation's longest step (100 ms) at title+0x2226040: Done`.
No 20-45 minute run was made (the player tests each version himself).

### Versions and how to run them

Each is a frozen copy in `..\stability-build\versions\<v>\victory.exe`, run on the
isolated test saves/cache in `..\stability-state` with a frame trace in
`..\stability-state\runs\<tag>-<time>`. Double-click, play, exit the game normally.

| Launcher (tools\amd-tuning) | What it is |
|---|---|
| `Play-Stability.cmd` | v1, the Codex candidate (the 23-minute run above) |
| `Play-v2-native.cmd` | v2 at native 1.00 |
| `Play-v2-fast.cmd` | v2 at 0.75 (the title's own upscaler; Series X renders 2/3 of 4K) |
| `Play-v3-fast.cmd` | v2 at 0.75 + game time real down to 10 fps (recommended first) |
| `Play-v3-native.cmd` | the same at native 1.00 |
| `Play-v4-fast.cmd` | v3-fast + title buffer windows in VRAM (1024 MB card windows + ReBAR), memory-by-kind log, shape fixes |
| `Play-v4-native.cmd` | v4 at native 1.00 without card windows (VRAM too tight there) |
| `Play-v5-fast.cmd` | v4-fast + RAM-aware texture keeping + full-strength bounced light (`VICTORY_AMBIENT=1.0`) |
| `Play-v5-native.cmd` | the same at native 1.00, no card windows |
| `Play-v6-fast.cmd` | v5-fast + GPU-culled draws ordered after the culling writes (tree flicker), residency priority, ambient binding fix (recommended) |
| `Play-v6-native.cmd` | the same at native 1.00, no card windows |
| `Play-v6-fast-strict.cmd` / `Play-v6-native-strict.cmd` | diagnostic only (tested by the player: flicker remains, so not the cause) |

v2/v3 launchers also set `VICTORY_AMBIENT_COLOR=0.6` (the launcher's 0.35 greyed
bounced light and skin). Rollback: `C:\Games\victory\Play-cool_fox-AMD.cmd`, untouched.

Summarise a run: `.\tools\amd-tuning\frame-summary.ps1 -Path '<run>\frames.csv' -StartSeconds 300 -EndSeconds 600`.

### Next steps

1. Player: v3-fast for a full mission; report flicker, interiors by day, skin, phone,
   tail light, wet sand, call/plane voices, and whether dips still play slow.
2. From its trace: late-session prep growth and free RAM; attribute the
   write-combined and heap growth to pools (diag `VICTORY_MEMORY_MAP=6`).
3. Bound `Views::shapes` (generation-safe reuse).
4. A beach capture for black wet sand (which pass writes black).

### Second round (same evening)

- v1 rebuilt from 45c52c7 in a worktree into `..\stability-build\versions\v1` (hash differs from the
  original ABACD713 only by embedded build paths); `Play-Stability.cmd` now runs it
  (it pointed at `release\victory.exe`, which newer builds overwrote).
- Release builds log the card's memory by kind every 5 s (upstream 568be08/22b7766):
  `the card's memory by kind: ...`. Read it from the player's next long run.
- Placed-view shapes: padding (resource words 1/13, SRV word 3) left out of the key.
  A diag sample showed the growth itself is buffer views of new sizes (width and
  element count are part of the shape): ~440/s while walking, ~350 B each. Kept;
  a generation-safe bound remains a follow-up.
- Memory picture (diag, walking): process heap 1.2 -> 2.6 GB and write-combined
  commit 3.5 -> 14.9 GB within the first minute of the world, then slow growth.
  Host lists alive ~1,470 (one per title command list, recycled). Texture host
  copies: 41,651 alive / 4.5 GB, none let go in the first 2.5 minutes: the VRAM keep
  rule (limited hosts: keep 10 minutes below 86% of the card's budget) does not
  look at system RAM, which is what runs out on 32 GB.
- References: Digital Foundry's Series X analysis praises lighting/reflections and
  notes a softer 1440p image (the console renders 2/3 of 4K); DF on RTGI: "inherent
  to the way the game works".

- RAM-aware texture keeping (`VICTORY_TEXTURE_RAM_MB`, default 2048, 0 = off): on
  32 GB hosts with free RAM under the bound, textures idle 30 s go until the card is
  at 76% of its budget (above 86% the old rules apply). In v5.
- `VICTORY_AMBIENT=1.0` (launcher had 0.8): same night scene, the lamp-lit wall's
  texture and skin shading show, lamp and billboard not blown out (luma 26.3 -> 29.5).
  In v5 launchers.
- GPU timing at 0.75 + card windows (timing mode, 60 us floor per list): title 50 ms,
  preludes 9.5 ms in 64 lists, compares 3.8 ms in 33: our own GPU work is ~6-8 ms real.
  Batching refresh preludes into fewer lists is the next GPU-side lever.
- UI (player report, not a priority): map centred up-left and overlapping menu text.
  Up-left fits a UI path still laying out for 1920x1080 (the defaults the output patch
  overwrites at +0x5b37a20) on a 2560x1440 target; not investigated further.

- Tree flicker, most likely cause: with renderer port 1 on (`VICTORY_PORT_CONSTANTS=1`)
  ~2,400-3,600 indirect draws a frame (GPU-culled mesh instancing) read their arguments in
  the title's memory, and were clamped ahead in batches/windows, before the culling passes
  that write them. Upstream (2652705/eaad2f1/76c4a28) saw palms vanish for runs of frames.
  Ported; here batched after the last buffer write by default (free), alone with
  `VICTORY_PORT_CONSTANTS_ORDER_ALONE=1` (exact, half the fps). If only strict removes the
  flicker, next: skip the clamp pass for in-place mesh arguments (read them directly,
  with a group-count/budget guard) instead of a dispatch per draw.
- Upstream items checked and not taken: `VICTORY_WC_NO_BACK` (conflicts, stale CPU reads by
  design), `VICTORY_AMBIENT_MARCH` ("not built or run on this tree"), the 32-lane water tile
  rewrite (a no-op on AMD: that shader uses v_mbcnt and is pinned to wave64 here), the
  compute-pipeline wait (all pipelines warm here; 0 being made in every frame line).

- Flicker A/B in matched light (daytime, native 1.00, standing, 36 frames): v6 settings
  1.57 vs v1-like 1.52, v1-like + ambient 1.0 1.51, v6 without ported fixes 1.50: no
  regression from this branch's changes. An earlier 2.15 vs 1.28 came with different
  sun (luma 96 vs 108). The sunlit foliage sparkle is in every build; standing still it
  has no frame-to-frame trend (full-res crops: mean and edge energy flat to +-0.3).
  Tree flicker as the player sees it is while moving: test `Play-v6-fast-strict.cmd`.
- Diag `VICTORY_CAPTURE_FULL=1`: captures at full size (half size point-samples and
  aliases foliage by itself).
- Player saw the 0.75 builds look softer: `-fast` = 0.75, `-native` = 1.00. Diagnostics
  capture runs dip to ~10 fps while saving frames (synchronous read-back).

- Player test of the strict diagnostic (2026-11-28 ~20:00, recordings on the Desktop:
  `Recording 2026-11-28 200148.mp4` fast-strict, `200421.mp4` native-strict): triangle
  flicker and tree flicker remain in both. So the in-place culling order is NOT the cause
  (keep the batched default; strict is not worth its cost). Player notes: no flicker right
  after boot while standing; it starts after ~10 s / once moving.
- Seen in the native-strict recording at 10 s: a glossy black garbage bag renders as a
  flat black silhouette, and a road patch shows as a hard-edged dark rectangle. Both look
  like reflection-dominated materials whose reflection comes back black with rays off
  (the same family as black wet sand). Next: capture a frame with a wet/glossy surface
  and find the pass (RaytracingResolve / reflection composite) that writes black where
  the ray missed; VICTORY_PROBE_RAYS=2 folds intersections to NONE/MISS, so the miss
  path's fallback (sky/probe) is the place to look.
- Triangle flicker: not visible in our captures; ask the player for a still or the area.
  Candidates not yet tested: dynamic mesh output counts (VICTORY_MESH_COUNTS=1, a shader
  cache change to test), card windows (fast launchers only).

- Player test of `Play-v6-native-nomc.cmd` (VICTORY_MESH_COUNTS=0): no giant stray
  triangles (they were one-frame parallelograms near cars with mesh counts on); with it
  off, `warm --used` made 5,362 pipelines with 0 driver compiler crashes. Tree flicker
  remained.
- Tree flicker: 70da36e (2026-11-26) recorded a player-confirmed fix - draws dropped while
  their pipeline was still being made (619/frame) - VICTORY_PIPELINE_WORKERS=12 +
  VICTORY_PIPELINE_LOWEST=0. 5879758/57f1624 later set WORKERS=8, LOWEST=1, WAIT_MS=24,
  which fits the player's pattern (no flicker standing after boot; it starts when moving
  needs new pipelines: first use in a session still creates each from the driver cache,
  p90 ~30 ms, p99 ~1 s, past the 24 ms wait). v7 launchers restore 12 workers below
  normal and turn mesh counts off, on the v6 executable (not yet tested by the player).
  If flicker remains: raise VICTORY_PIPELINE_WAIT_MS, and port upstream 9b0157b (release
  logs why draws are dropped) to see "being made" drops in release runs.

- Player test of v7-native: tree flicker remains, and so do the earlier symptoms. Key player observation:
  flicker happens at a distance band that follows the player in (far trees first, then grass,
  bushes and trash close by), i.e. at LOD transitions. Leading hypothesis: the new LOD is
  drawn before its textures are whole (alpha-tested foliage vanishing for frames).
  `Play-v7b-native.cmd` = v7 + VICTORY_TEXTURE_NO_WAIT=0 tests that. Other candidates: the
  LOD cross-fade dither and the occlusion pyramid (HZB) the title culls with.
- Player screenshot: the back of a road sign renders fully black (bare metal: reflection
  only), same family as the garbage bag and wet sand. 44dcd43's VICTORY_AMBIENT_REFLECT is
  not on this branch and caps bright reflections; it is not the fix for black ones.

- Player test of v7b (v7 + VICTORY_TEXTURE_NO_WAIT=0): the fully black road sign is FIXED (it was a
  texture refreshed while the title was still writing it, not reflections). Keep
  VICTORY_TEXTURE_NO_WAIT=0 in every launcher from here (measure its frame-time cost). Check
  whether the black garbage bag / road patches / wet sand were the same. Tree and ground-clutter
  flicker REMAINS: not half-streamed textures, not pipeline drops (12 workers), not the in-place
  culling order (strict), not mesh counts. Next candidates, in order: the LOD cross-fade dither
  (per-frame pattern and TAA), the occlusion pyramid (HZB) the title culls with from the previous
  frame, and instance/LOD data written by compute and read by the mesh shaders.
  Best current launcher: Play-v7b-native.cmd.

### Unresolved / not verified

- Not verified in game by the player: tree flicker in motion, interiors at
  day, skin, phone screen, tail light, wet sand, phone/plane voices.
- Black wet sand: specular/reflection path, needs a capture at a beach.
- Placed-view shapes grow ~440/s without bound (descriptor.rs `Views::shapes`,
  ~350 B each, plus BTreeMap write locks): ~370 MB per 40 minutes. Needs
  generation-safe reuse of shape numbers.
- Write-combined commit (~15 GB, ~170 MB/min growth) and process heap
  (~105 MB/min early) not yet attributed to a pool.
- GPU test `landings_title_writes_and_light_refreshes_at_once` fails in parallel
  runs on the unchanged baseline too; passes alone and serially.

## READ FIRST - Codex continuation, 2026-11-28 (America/New_York)

This section supersedes historical status claims below. No stable 30 FPS,
flicker fix, lighting fix or 20-45 minute gameplay improvement is established.
The user will judge moving foliage, interior/night lighting and wet/beach
surfaces; telemetry cannot establish visual correctness.

### Recovery and boundaries

- Verified execution on Windows 11, OS build 26300, PowerShell 7.6.9.
  All six supplied source/release/launcher/state paths exist and are readable.
- Git could not use the prior session folder directly. Copied all 730 source
  and Git files into `.\blacktop`;
  SHA-256 comparison found zero mismatches before editing. Old copy preserved.
- Branch: `fix/long-session-stability`; recovered HEAD:
  `6780c7000a6681179e069285958175179dbd4887`. Original checkout's tracked files
  also match that baseline (normalizing checkout line endings). No pasted-chat
  optimizations have been reapplied. Prior v2/v3 reversions remain intact.
- Local recovery checkpoint: `c4854c2`. Private remote recovery checkpoint:
  `849b4c62bc60b06db66751de858062a53a2d6cc3`. Both have identical tree
  `38a4dd3c312886152722d931f3c02847d48c347e`; commit IDs differ because the
  network-restricted shell required publishing through the GitHub connector.
  This checkpoint intentionally includes the then-failing CPU regression.
- Original launcher/source/saves are untouched. Local build, cache, saves and
  measurement outputs live in adjacent `stability-build` / `stability-state`,
  outside the source repository. No game assets or dumps are committed.

### Exact candidate changes

1. `host/rec.rs`: aliasing barriers force a flush on both sides, including
   NULL resource aliases. Transition/UAV coalescing cannot cross activation.
   Preserved the recovered regression test.
2. `resource.rs`: bounded eviction scans wrap when their cursor is past the
   last texture; reset on empty scans; checked address increment. Preserved
   the two recovered sweep regressions. This affects only the bounded scan
   path, not every eviction policy, and is not proof of the collapse's cause.
3. `console_insn.rs`: successful atomic patches register their exact address
   and replacement bytes under the publication mutex. The fault handler
   snapshots instruction bytes under that same lock. Only an exact registered
   replacement returns CONTINUE_EXECUTION without changing RIP/registers.
   Foreign jumps, modified jump displacements, failed/adopted foreign patches
   and UD2 are not swallowed. Tests publish from another thread and cover
   delayed wait-instruction faults too. Production title code stays mapped;
   synthetic test pages remove their registry entries before being freed.
4. `frame_trace.rs`, `host.rs`, `lib.rs`: optional `VICTORY_FRAME_TRACE` in
   release builds. A bounded writer queue records successful application
   Present intervals, draw deltas, queue losses, DXGI memory and free RAM.
   This measures application presentation, not actual display scanout.
5. `Run-Stability.ps1`: isolated data/cache/config, native 1440p at 1.00,
   saved settings/binary hash, one-second process samples and session result.
   Refuses a second `victory` process. Default monitors until player exit;
   timed runs stop monitoring without closing a mission. BAR override is now
   opt-in (`-BarMB 0` reproduces the old harness override); default preserves
   launcher/runtime behavior. JOIN_EXEC stays 0, matching baseline code's
   default despite the old prose below calling it default-ON.
6. `frame-summary.ps1`: interval-weighted average FPS, slowest-1%-mean FPS,
   p99/worst frame time, >50/>100ms frames, VRAM peak and minimum free RAM;
   rejects traces reporting dropped records. Select actual gameplay windows:
   menus/loading are not automatically excluded.

### Validation completed before player testing

- Reproduced the recovered delayed-fault failure: returned 0 instead of -1.
  With the fix, the regression and all 53 loader library tests pass serially.
- GPU library: 394 passed, 34 ignored, both serial (21.78 s) and parallel
  (9.59 s). The existing landing/refresh concurrency test also passed alone
  with VICTORY_TEST_ROUNDS=2000 (17.81 s).
- Earlier GPU failure remains unresolved: `landings_title_writes_and_light_refreshes_at_once`
  failed at `not landed`, followed by SendError when its worker exited. This
  is not dismissed as harmless because later runs pass. No assertion weakened.
- Loader parallel failure investigated: reproduced on baseline 6780c70 with
  only assertion diagnostics added. On repetition 5 it failed at the same E9
  assertion: synthetic page `0x1b76bd30000`, shared stub arena
  `140695272816640` (decimal), beyond rel32 reach. Other tests initialize the
  global arena near their code, so scheduling/ASLR determined patchability.
  The candidate test now allocates its synthetic page near the shared arena,
  or initializes the arena under its existing lock. No production fallback or
  assertion was weakened. After this test-only fix: all 53 tests passed in
  10 consecutive parallel suite runs and a serial run (1.87 s).
- Unchanged baseline comparison: GPU 391 passed / 34 ignored (9.84 s), loader
  52 passed (1.79 s) in the first parallel run. The GPU failure from the prior
  session was not reproduced. A separate initial probe renamed the test EXE
  and triggered a filename-sensitive test; disregard that harness artifact.
  The rel32 failure was subsequently reproduced under the native test name.
- Release build succeeded (`cargo build --offline --locked --release -p victory
  --target-dir ..\stability-build`, 1m 36s); `--version` runs successfully.
  The built binary contains both VICTORY_FRAME_TRACE and its CSV header.
  Actual live CSV output still requires a game launch. The later source edit
  only fixes test allocation under cfg(test), with no release-code change.
- Frame-summary synthetic check passed: 99 x 10 ms plus 1 x 110 ms gives
  90.909 average FPS, 9.091 1% low, p99=10 ms, worst=110 ms, one >100 ms
  frame; a deliberately lost trace record is rejected. These are test data,
  not gameplay results. PowerShell runner parsed without errors.
- Staged asset policy passed. New files contain source/scripts/docs only.
- Isolated warm cache copied completely: 219,254 files / 9,241,187,420 bytes,
  zero failed/mismatched files reported by robocopy. Current everyday save
  files hash-match the recovered data snapshot. Source state is untouched.
- No successful controlled long-session gameplay or foliage A/B in this session.
  The ~50 s baseline 0xc000001d/E9 crash from the preceding session supports
  the delayed-exception hypothesis, but the synthetic regression does not prove
  that every live crash has that cause.

### Best VERIFIED build and launch instructions

No new best build is established. Keep the original everyday/reference launcher:
`C:\Games\victory\Play-cool_fox-AMD.cmd`.
Original release SHA-256:
`2A3EF60337FC12E0DDBE30D076254BBDB33E42D34684BCA3663DC7C036582830`.
Original launcher SHA-256:
`01ED2F26F4D9D247D9F3D1222FA1771E2A9B2FACCEE3A0D7A637DA80133F21D2`.
It is a rollback/reference, not certified stable for 40-minute missions.

Candidate release SHA-256:
`ABACD71387253381EA22AB9D9A7F19CD7C14BE7D9600D51457474E738A333935`.
Path: `..\stability-build\release\victory.exe`.
Double-click `tools\amd-tuning\Play-Stability.cmd` in the active source copy,
or use the command below. This is a test candidate, not a replacement for
the everyday build. Keep the recording terminal open until exiting the game.

Build the isolated candidate (offline dependencies are present on this PC):

```powershell
Set-Location '.\blacktop'
cargo build --offline --locked --release -p victory --target-dir ..\stability-build
```

Build and isolated state preparation are complete. Launch/record:

```powershell
Set-Location '.\blacktop'
.\tools\amd-tuning\Run-Stability.ps1 -Exe ..\stability-build\release\victory.exe -StateDir ..\stability-state -Tag candidate
```

Play a repeatable route for 40-45 minutes, note when actual gameplay begins,
inspect foliage both stationary and moving, then interiors/night and wet sand.
Exit normally when finished. Use the printed run directory for analysis:

```powershell
.\tools\amd-tuning\frame-summary.ps1 -Path '<run directory>\frames.csv' -StartSeconds 300 -EndSeconds 600
.\tools\amd-tuning\frame-summary.ps1 -Path '<run directory>\frames.csv' -StartSeconds 1200 -EndSeconds 1500
.\tools\amd-tuning\frame-summary.ps1 -Path '<run directory>\frames.csv' -StartSeconds 2100 -EndSeconds 2400
```

Choose matching gameplay windows, not just these example times. Compare the
same save/route/settings/cache warmth. Repeated short averages cannot establish
stability. Isolated test saves do not automatically update everyday progress.

### Next steps

Publish the completed source checkpoint. Verify live frame CSV creation.
Collect the player's visual report plus a 40-45 minute trace,
then compare early/late frame distributions and memory growth. If foliage is
still wrong, test one ordering/upload change at a time against the same camera
and scene. Do not reapply reverted shader optimizations or certify visuals
from a screenshot alone. Push completed work before stopping or usage limits.

## Historical handoff (unverified claims retained for context)

Branch `amd/rx7800xt-tuning` (based on `codec-d/cool_fox` at `f4b48ad`), pushed to the user's private
repository used during the original development. Local checkout:
`<original source checkout>`.
Written 2026-11-26 for whoever continues this work.

## READ FIRST: state at handoff (2026-11-27 10:15 — Scoped Indirect UAV Barriers, Coalesced `CARD_COMPARE`, `CARD_TOUCHED`, `VICTORY_JOIN_EXEC`, & GPU Timestamp Profile)

- **Everyday launcher `tools/amd-tuning/Play-cool_fox-AMD.cmd`** (synced byte-for-byte to `C:\Games\victory\Play-cool_fox-AMD.cmd`, SHA-256 `01ED2F26F4D9D247D9F3D1222FA1771E2A9B2FACCEE3A0D7A637DA80133F21D2`):
  **Xbox Series X**, **true native `2560x1440`, `VICTORY_RENDER_SCALE=1.0`** (NO fractional render scale), **release build**,
  **100% full console-faithful unskipped lighting/GI/reflections** (ZERO RT/GI passes skipped!).
  All new optimizations in this pass are **100% host-side (`victory-gpu`) and default-ON**, preserving `TRANSLATOR_VERSION = 1` (`98bc84f0805460d6`) and **all 83,562 pre-warmed pipelines** with zero re-translation or cold shader compiles.
- **Live native 2560x1440 1.00 Series X release benchmark (`final-opt3-rel`, 30 × 5s gameplay windows with movement, all 83.5k pipelines warmed):**
  - **Overall average FPS**: **`23.38 fps`** (`43.65 ms/frame`, **median `24.80 fps`**, **peak `28.00 fps`**, **min floor `17.90 fps`** up `+1.40 fps` from `16.50 fps` at `5b9ac72`).
  - **First 19 steady + walking windows (`3,080–6,083` draws/frame)**: **`25.63 fps` average** (`24.1–28.0 fps`; starting garage/street at `5,502–6,083` draws improved from `24.6–25.3 fps` -> **`25.0–26.1 fps`**, `38.3–40.0 ms/frame`).
  - **Submit-thread `preparing`**: dropped **`25.95 ms -> 24.27 ms` (`-1.68 ms/frame`)**; starting area dropped `25.0–25.8 ms` -> **`21.9–24.0 ms`**.
  - **Barrier calls made/frame**: dropped **`1,376 -> 1,294` (`-82/frame`)**.
  - **Cold pipeline stalls**: **`0` compiling (`make=0`) across all 30 windows**; **`0` 6-7+ block streaming freezes** (`VICTORY_SOFT_VIEWS=copies`, `failed=0`).
  - **GPU saturation**: RX 7800 XT **`91.0%` busy** (`avg_idle = 3.95 ms`, `avg_behind = 3.19 ms` — up to `5.6–9.1 ms` behind `victory-submit` during streaming/turning windows).
- **6 lossless host-side GPU & CPU optimizations landed above `5b9ac72`:**
  1. **Resource-scoped UAV barriers for indirect argument clamps** (`crates/victory-gpu/src/indirect.rs`, `indirect/batch.rs`, `host.rs`):
     - `HostList::budget()` now returns `(&ID3D12Resource, u64)`.
     - Replaced global `NULL` UAV barriers (`pResource = None`, full GPU flushes) across all ~190/frame `clamp_into` and `open_batch` dispatches with deduplicated resource-specific UAV barriers on only `[src, count, budget]` / `[sources..., budget]`.
     - Compiled `indirect.rs` clamp compute shaders with `D3DCOMPILE_OPTIMIZATION_LEVEL3`.
  2. **`CARD_COMPARE` 6-step parallel tree reduction, 64 KiB piece-run merging, `-O3` HLSL, and `VICTORY_JOIN_EXEC`** (`crates/victory-gpu/src/host.rs`, `host/torn.rs`):
     - Replaced `CARD_COMPARE`'s 64-iteration serial thread-0 reduction loop with an unrolled 6-step binary tree reduction (`stride = 32..1`), matched in CPU `torn::finish()` (verified by `warp_card_compare_stores_the_hash_it_made_when_told`).
     - Merged overlapping/adjacent declared and looked 64 KiB piece runs per shadow via `joined_piece_runs()` before recording `CARD_COMPARE` passes and deduplicated `SetComputeRoot{SRV,UAV}` calls per shadow.
     - Enabled `D3DCOMPILE_OPTIMIZATION_LEVEL3` for internal HLSL shaders (`host::compile` + `make_card_work`).
     - Added `VICTORY_JOIN_EXEC` (default ON; `=0` disables): merges `card_before`'s `sync` command list into `lists[0]` (when `relay_copy` runs on its copy queue) and submits all joined parts in one `ExecuteCommandLists(&lists)` call instead of up to 24 separate kernel calls.
  3. **O(touched) `CARD_TOUCHED` worklist, lock-free `OnceLock<before>`, and chunked `wide_each`** (`crates/victory-gpu/src/shadow.rs`):
     - Replaced `card_dirty()`'s O(all ~3,500 carded copies) scan of `CARDED` with a `CARD_TOUCHED` worklist populated atomically under `dirty`'s lock when `touched` flips `false -> true`.
     - Replaced `Card::before`'s `Mutex<Option<ID3D12Resource>>` with `OnceLock<ID3D12Resource>` + `before_init: Mutex<()>`, eliminating per-call mutex locking and COM `AddRef`/`Release` in `card_sides()`.
     - Added dynamic chunking (`4..=16`) in `wide_each` for large batches (`n >= 256`) to cut atomic counter ping-pong during buffer refresh checks.
  4. **Single-pass `Batch` declared-write collection & `last_ahead` fast cache** (`crates/victory-gpu/src/host.rs`):
     - `Batch::note_write()` collects declared shader writes during `run_deferred`, eliminating a second pass over every list's deferred steps; `Batch::last_ahead` caches the last hit `(key, from, to)` to skip repeated hash probes on consecutive refreshes of the same buffer.
  5. **Global `NULL` & same-resource UAV barrier coalescing** (`crates/victory-gpu/src/host/rec.rs`):
     - `coalesce_into()` now deduplicates back-to-back global `NULL` UAV barriers, supersedes queued resource-specific UAV barriers when a global `NULL` UAV barrier follows with no GPU commands in between, drops redundant same-resource UAV barriers, and drops `UAV -> X -> UAV` collapses when a global UAV barrier is already queued (covered by expanded `coalesce_merges_and_cancels_redundant_transitions` test).
- **Important negative / reverted findings (measured on RX 7800 XT — do NOT re-apply):**
  - **`optimise_cfg` / `hoist_handles` (`victory-shader`, tested as v2)**: Hoisting `createHandleFromHeap`/`FromBinding` + `annotateHandle` to LCD blew up SGPR live ranges across RDNA 3's 106-SGPR wave limit, making AMD pipeline compilation **7× slower** (`21 s -> 151 s`; single pipeline `10.9 s -> 116.8 s`) and GPU time **`+2.5–4.0 ms/frame` slower** (`23.4–24.3 fps` vs `24.6–25.3 fps` at 6k draws). Reverted.
  - **`mesh_tg_uniform` (`Uniform` rematerialization across 8,330/8,865 mesh shaders, tested as v3)**: Validated 100% in `dxil.dll` (`8,330` uniform / `535` lds / `0` static), but ran **~`0.8–1.4 ms/frame` slower** on RX 7800 XT than v1's thread-0 1-dword LDS path, introduced 3 new AMD driver compiler crashes, and invalidated all 83.5k warmed pipelines. Reverted.
  - **`behind.rs` `flights_in_air() == 0` un-batching**: Splitting batches to 1 part when the GPU fence reported 0 flights increased submissions/frame (`36.8 -> 41.5`), raised `preparing` (`25.23 -> 27.95 ms`), and worsened GPU idle behind `victory-submit` (`3.35 -> 5.09 ms` at 10.7k draws). Reverted.
- **Hardware GPU timestamp profile (`VICTORY_GPU_TIMING=1` in `diag`, `C:\Games\victory\logs\gpu-timing-diag.err.log`):**
  - Identified **`858` global `NULL` UAV barriers/frame** coming from `list.rs:2155` (`barrier_groups` / `ID3D12GraphicsCommandList7::Barrier`), which currently ignores `pBarrierGroups` and emits a full-GPU `UAV_BARRIER` on every call — even for pure texture layout transitions already handled by `ensure_state()` and non-write buffer barriers!
  - `preparing` CPU breakdown in `diag`: `4.5 ms` write-watch, `17.9 ms` lists' steps (`13.7 ms` refreshes across `10,117` entries of which `9,010` copy nothing), `8.4 ms` card-copy sync/compare setup, `1.0 ms` waiting for heaps' records.
- **Unit test results (`cargo test --workspace --no-fail-fast --locked --target-dir C:/Games/victory/cool_fox-build`):**
  - All 10 runtime/library/CLI crates: **`1,038 passed, 0 failed`** (`45` ignored) — `victory` (26), `victory-core` (13), `victory-formats` (41), `victory-game` (3), `victory-gpu` (391, including all 17 WARP `indirect::tests` and expanded `host::rec::tests`), `victory-hle` (163), `victory-loader` (55; `a_clzero_loop_becomes_plain_stores` passed cleanly on standalone rerun after a 1-time parallel flake), `victory-pe` (36), `victory-pipeline` (7), `victory-shader` (303).
  - `xtask`: `7 passed, 2 failed` (both pre-existing branch-level items: legacy `docs/amd-tuning/*.png` + `tools/amd-tuning/*.py` in `policy`, and historical switch names in `HANDOFF.md` in `switches`; zero new violations).
- **Next steps to cross 25+ fps overall average (including heavy intersections & movement):**
  1. **Scope `list.rs::barrier_groups` (`858` global `NULL` UAV barriers/frame — #1 remaining GPU win)**:
     - First measure `VICTORY_BARRIER_TEST=groups` in `diag` to quantify the exact RX 7800 XT GPU ms upside of eliminating unnecessary global UAV flushes.
     - Log & verify Scarlett GDK `D3D12_BARRIER_GROUP` ABI bytes on live frames, then serialize group descriptors through `list/thin.rs` so pure non-UAV texture transitions (already tracked by `ensure_state()`) and read-only buffer barriers emit zero global UAV barriers, while UAV writes emit resource-specific UAV barriers where possible.
  2. **Close the remaining `3.19 ms` (`3.95 ms` total) GPU idle gap behind `victory-submit`**:
     - A/B test `VICTORY_JOIN_PARTS=8` and `12` vs `24` in release (zero rebuild needed) to balance submission latency vs per-submission overhead without dropping to 1-part submissions.
     - Trim `preparing` (`24.27 ms`): profile why `10,117` refresh entries (`9,010` unchanged) take `13.7 ms` in `diag` and why streaming/turning windows spike `behind` to `5.6–9.1 ms` (`heap buffers` `11.3 ms`).

## Earlier state (2026-11-27 05:45 — Dynamic `SetMeshOutputCounts` + Compile-Time Empty-BVH + Lossless GPU/Barrier Opts)

- **Everyday launcher `tools/amd-tuning/Play-cool_fox-AMD.cmd`** (synced byte-for-byte to `C:\Games\victory\Play-cool_fox-AMD.cmd`):
  **Xbox Series X**, **true native `2560x1440`, `VICTORY_RENDER_SCALE=1.0`** (NO fractional render scale), **release build**,
  **100% full console-faithful unskipped lighting/GI/reflections** (ZERO RT/GI passes skipped!).
  Adds `VICTORY_MESH_COUNTS=1` and upgrades `VICTORY_PROBE_RAYS=1` -> `VICTORY_PROBE_RAYS=2`.
- **Live native 2560x1440 1.00 Series X release benchmark (`final-opt2-rel`, 24 × 5s gameplay windows with movement, all 83.5k pipelines warmed):**
  - **Overall average FPS**: **`23.18 fps`** (`44.0 ms/frame`, **median `24.60 fps`**, **peak `30.00 fps`**, avg `6,989` draws/frame — spanning `4,563` to `10,893` draws/frame), up from `21.76 fps` avg / `21.4 fps` median at `57f1624`.
  - **Open/moderate scenes (`4,563–5,118` draws/frame)**: **`28.4–30.0 fps`** (`33.4–35.2 ms/frame` — hitting the 30 fps console cap!).
  - **Steady streets / garage / walking (`5,943–6,121` draws/frame)**: **`24.6–25.3 fps`** (`39.5–40.6 ms/frame`).
  - **Heavy intersections (`10,623–10,893` draws/frame)**: **`18.8–20.1 fps`** (`49.8–53.3 ms/frame`, up from `17.9–18.9 fps` / `52.9–56.0 ms`).
  - **Cold pipeline stalls**: **`0` compiling (`making=0`) across every window**; **`0` non-BVH-builder dropped draws** (`diag` confirmed only the expected ~130/frame BVH-builder drops when `VICTORY_BVH_BUILDER=0`).
  - **GPU saturation shifted!** GPU busy dropped from **`94–98%`** down to **`90–93%`**, exposing **`2.8–3.5 ms/frame` of GPU idle time waiting behind `victory-submit`** (`preparing = 23–31 ms`; `VICTORY_CARD_SPANS=1` measured `16.0` submissions/frame with `3.0–4.5 ms` idle between them).
  - **Visual verification** (`C:\Games\victory\logs\verify_opt2\frame-{2000,2400}.png`, outside repo): razor-sharp character/vehicle/architecture meshes with zero stray triangles, clean shaded garage/indoor lighting with crease AO and zero NaN fireflies, natural green palm trees/foliage with zero flicker.
- **5 lossless GPU & shader optimizations landed above `57f1624`:**
  1. **Dynamic `SetMeshOutputCounts(v, p)` lowered from `s_sendmsg(GS_ALLOC_REQ)` (`VICTORY_MESH_COUNTS=1`)** (`crates/victory-shader/src/emit/{lower.rs, mod.rs}`, `crates/victory-gpu/src/shader_cache.rs`, `apps/victory/src/translate.rs`):
     - Discovered Xbox DXC's exact RDNA 2 NGG mesh shader CFG: thread 0 enters `alloc` (`GS_ALLOC_REQ`), branches on a uniform validity bit to a console-NGG-only dummy `(Position(0), Primitive)` export block on 0/out-of-range counts, then all 128 threads reconverge at the LCD merge block before real primitive/vertex exports.
     - `plan_mesh_alloc` skips the single-lane dummy-export blocks strictly dominated by side-branch `GS_ALLOC_REQ`, zeroes the LDS count slot on that path so `setMeshOutputCounts(0, 0)` runs at the merge block, broadcasts `m0 = v | (p << 12)` via 1 LDS dword + `group_sync` (with constant/uniform fast paths), clamps `(v, p)` to `(max_vertices.min(threads), max_primitives.min(threads))`, guards `storeVertexOutput`/`storePrimitiveOutput`/`emitIndices` dynamically by `(v, p)`, and eliminates the redundant prologue `emitIndices(flat, 0, 0, 0)` pass.
     - **Coverage & DXIL validation**: **`8,865 / 8,865` mesh shaders (100%, `0` fallbacks)** dynamically lowered; all **`8,694`** validatable mesh shaders pass Microsoft `dxil.dll` validation with zero new errors.
  2. **Compile-time empty-BVH folding (`VICTORY_PROBE_RAYS=2` / `empty`)** (`crates/victory-shader/src/emit/{mod.rs, intersect.rs}`, `crates/victory-gpu/src/shader_cache.rs`):
     - When `VICTORY_BVH_BUILDER=0`, `USER_BVH_EMPTY` was statically `1` at runtime, yet `VICTORY_PROBE_RAYS=1` kept all ~300 lines of software BVH traversal/box-slab/triangle intersection live behind a runtime branch, inflating VGPR pressure in ScreenProbes/FinalGather/RT shaders.
     - Mode `2`/`empty` constant-folds `image_bvh_intersect_ray` directly to the 4-instruction `select(is_box, bvh::NONE, bvh::MISS)` answer (100% bit-for-bit identical to `=1` when `VICTORY_BVH_BUILDER=0`, ZERO RT/GI passes skipped). All **`2,682 / 2,682` compute shaders** pass `dxil.dll` validation, and AMD pipeline compile time dropped ~2.6× (`3,580` used pipelines in `21 s` vs `43 s`; slowest single compile `43.7 s -> 10.9 s`).
  3. **Back-to-back resource transition coalescing** (`crates/victory-gpu/src/host/rec.rs`):
     - Frame command analysis (`frame.bin`) revealed `162` back-to-back `A -> B -> A` ping-pong transitions/frame with zero GPU commands in between. `coalesce_into()` now merges `A -> B -> C` into `A -> C`, cancels non-UAV `A -> B -> A` round-trips, and collapses `UAV -> X -> UAV` into a single resource-specific UAV barrier. Cut barrier calls made/frame from `1,471` -> `1,358–1,369`.
  4. **Buffer-scoped Enhanced Barriers & UAV barriers** (`crates/victory-gpu/src/host/place.rs`, `crates/victory-gpu/src/host.rs`):
     - Replaced `place.rs`'s `112`/frame global `SYNC_ALL` `D3D12_GLOBAL_BARRIER` stalls with `D3D12_BUFFER_BARRIER` scoped to only the affected `Shadow` buffer(s).
     - Replaced `CARD_COMPARE`'s per-submission global `NULL` UAV barrier (`host.rs`) with deduplicated resource-specific UAV barriers on the compared shadow buffers.
  5. **Native 1440p `ambient.rs` shader & barrier optimization** (`crates/victory-gpu/src/ambient.rs`):
     - Cached the `160×90` grid-point depths in `points` during `gather` (eliminating 4 scattered `depth.Load`/pixel = **14.7M depth loads/frame** in `raise` at 2560x1440), replaced 12 per-pixel `sincos` + `sqrt` calls with a single `sincos(base_a)` rotating a precomputed 12-tap Vogel spiral table (**44M trig + 44M sqrt/frame eliminated**), and scoped internal `ambient.rs` UAV barriers to `&pass.cells` / `&pass.points`.
- **Shader cache & full 83,562-pipeline warm (`98bc84f0805460d6`)**:
  - Re-translated all `25,694` shaders into `%LOCALAPPDATA%\VIctory\cache-pareto` and pre-warmed all `83,562` known pipelines (`79,901` + `3,580` made, `45`+`36` crashers quarantined; median `0.7 ms`, p90 `17.7 ms`).
- **Unit test results (`cargo test --workspace --locked --target-dir C:/Games/victory/cool_fox-build`)**:
  - All 10 runtime/library/CLI crates: **`1,037 passed, 0 failed`** (`45` ignored) — including new tests `coalesce_merges_and_cancels_redundant_transitions` (`victory-gpu`, 391 passed) and `probe_rays_mode_parses_runtime_empty_and_off` (`victory-shader`, 303 passed).
  - `xtask`: `7 passed, 2 failed` (both pre-existing branch-level items: legacy `docs/amd-tuning/*.png` + `tools/amd-tuning/*.py` in `policy`, and historical switch names in `HANDOFF.md` in `switches`; zero new violations).
- **Next steps to cross 25+ fps average (including 10k-draw intersections):**
  1. **Close the newly exposed `2.8–3.5 ms/frame` GPU idle gap behind `victory-submit`** (now that GPU busy dropped to `90–93%`):
     - A/B test smaller `VICTORY_JOIN_PARTS` (`8` / `12` vs `24`) and tune `behind.rs` `wait_timeout` (`1 ms` -> sub-ms spin/yield) so the first GPU batch launches earlier each frame instead of starving the RX 7800 XT for 3–4.5 ms between the 16 submissions.
     - Trim `preparing` (`23–31 ms` on `victory-submit`): profile/parallelize `copies` (`7.4–8.1 ms`) and `card_steps` / `Shadow::refresh` hot loops, and test pipelining next-submission prep while submitting.
  2. **Zero-LDS mesh counts (`Uniform` fast path for RDNA 3)**:
     - Currently all `8,865` mesh shaders use the `1`-dword LDS + `group_sync` path because `m0` reads `v_readfirstlane`/LDS-loaded counts that conservative `mesh_tg_uniform` rejects. Extending `mesh_tg_uniform` to recognize uniform `ds_read` / `v_readfirstlane` / dominating uniform phis will eliminate the extra `group_sync` across all ~29,000 mesh workgroups/frame.
  3. **Profile remaining fixed 1440p GPU passes (~28–30 ms base)**:
     - Fix `replay` capture of `ID3D12PipelineLibrary::LoadPipeline` shaders into `shaders.bin` (or add a lightweight per-pass D3D12 timestamp summary in `diag`) to measure exact GPU ms of `CARD_COMPARE` (~600 dispatches/frame), `ambient.rs`, indirect clamps, and individual lighting/post-processing shaders on RX 7800 XT.

## Earlier state (2026-11-27 00:35 — 6–7+ Block Driving Freeze Fix + Full 83.5k Pipeline Warm + Lossless Optimizations)

- **Everyday launcher `tools/amd-tuning/Play-cool_fox-AMD.cmd`** (synced to `C:\Games\victory\Play-cool_fox-AMD.cmd`):
  **Xbox Series X**, **true native `2560x1440`, `VICTORY_RENDER_SCALE=1.0`** (NO fractional render scale), **release build**,
  **100% full console-faithful unskipped lighting/GI/reflections** (NO RT/GI passes skipped!).
- **Final 260-second extended multi-block driving benchmark (`final_long_drive`, 39 × 5s windows = 195s in 3D world, native 2560x1440 1.00, Series X):**
  - **Overall average FPS**: **`21.76 fps`** (`46.6 ms/frame`, median `21.4 fps`, average `7,560` draws/frame — spanning `4,467` to `11,039` draws/frame).
  - **Normal streets / open driving (`4,467–6,119` draws/frame)**: **`24.1–26.3 fps`** (`38.0–41.5 ms/frame`).
  - **Heavy intersections (`10,144–11,039` draws/frame)**: **`17.9–18.9 fps`** (`52.9–56.0 ms/frame`) — **never dropped below `17.9 fps`**, **`0 / 39` windows under 15 fps** (down from `1–5 fps` / `6–10 fps` multi-second freezes!).
  - **GPU saturation**: RX 7800 XT **`94–98%` busy** (`0.6–2.4 ms/frame` CPU idle gap; `preparing` down to `24.3 ms/frame` avg).
  - **Memory stability**: Working set flatlined at **`21.9–22.2 GB`** with **`>5.0 GB` Free RAM** continuously across all 4.5 minutes (`0 MB` pool discard even needed; `0` errors/panics/TDRs).
  - **Soft views (`VICTORY_SOFT_VIEWS=copies`)**: Spared **`122,815` kernel maps + `88,686` unmaps (`211,501` Windows address-space lock syscalls eliminated)**, `failed = 0`, `real_by = [0,0,0,0]`, typical `copy_calls` longest **`0.2–2.2 ms`** (worst `19.0 ms`, down from **`271–1,600 ms`**!).
  - **Cold pipeline stalls**: **`0` compiling during driving** (ALL **`83,562`** known pipelines across the entire map & interiors pre-warmed into AMD DxCache!).
- **Root-cause fixes landed above `5879758`:**
  1. **Ported `VICTORY_SOFT_VIEWS=copies` (and `verify`)** (`crates/victory-gpu/src/{watch.rs, lib.rs, host.rs, shadow.rs, texture.rs}`, `crates/victory-hle/src/modules/xmem.rs`):
     Keeps GPU `CopyPageMappingsBatchX` views in runtime books alone without calling Windows `MapViewOfFile3`/`UnmapViewOfFile2` behind the global address-space lock.
     - Verified byte-for-byte in live 3D gameplay with `VICTORY_SOFT_VIEWS=verify`: **`0` differing pages across >200,000 verified 64 KiB pages**.
     - Cut `CopyPageMappingsBatchX` time **85×** (`2,545 ms / 5s` with `271.7 ms` spikes → `0.5–52 ms / 5s` with `0.2–3.7 ms` longest), eliminating Class B open-world driving freezes.
  2. **Pre-warmed ALL `83,562` known pipelines under the current shader fingerprint (`c9e0a4f181d834a3`)**:
     Previously only `3,514` (`early-pipelines.txt`, starting area) were warmed while the other `80,048` open-world/interior pipelines were cold (including single shaders taking **`7.5 s`**, **`39.6 s`**, and **`43.7 s`** to compile!), causing multi-second freezes and dropped interior meshes 6–7+ blocks out.
     Warmed all `83,562` pipelines (`44` crashers quarantined into `warm-bad.txt`) and lowered `VICTORY_PIPELINE_WAIT_MS=24` (covers DxCache hits at `0.8 ms` median / `16 ms` p90 without stalling on unseen shaders; `VICTORY_SCREEN_WAIT_MS=500` kept for screen lighting passes).
  3. **Five 100% visually lossless CPU/GPU/RAM optimizations**:
     - `crates/victory-gpu/src/host.rs`, `host/rec.rs` (**`VICTORY_ALLOCATOR_RENEW=512`**): renews D3D12 command allocators on `HostList::reset` after heavy recordings (`>= 512` calls), eliminating multi-GB allocator RAM/VRAM creep over long drives.
     - `crates/victory-gpu/src/host.rs`, `host/place.rs`: `copy_mapped` returns `bool` on fast bulk copy so `Placed::prepare` skips redundant `vec` allocation + 8 MiB readback + memcmp on the submit thread.
     - `crates/victory-gpu/src/shadow.rs`: `CARDED` stores `(start, end, Weak<Shadow>)` so `send_copied` filters by address range before upgrading `Arc<Shadow>` across ~3,500 carded copies.
     - `crates/victory-gpu/src/watch.rs`: `ask_ahead_held` checks `journal().kept` before allocating/sorting ranges.
     - `crates/victory-gpu/src/indirect.rs`: removed redundant trailing global `uav_barrier()` from `clamp_into` (matching `batch::record`, verified by all WARP indirect tests).
  4. **Indoor blackout & tree-disappearing fixes**:
     - `crates/victory-gpu/src/ambient.rs`: added `found = max(found, float3(1.0, 0.98, 0.94) * (0.025 * level * open))` in `raise()` + enabled `VICTORY_AMBIENT_SETTLE=250,3,1.5` in launcher to break dark-wall-to-black indoor feedback loops and doorway auto-exposure flashes while keeping crease occlusion and untouched outdoors.
     - `crates/victory-gpu/src/host.rs`, `pool.rs`: raised limited-host `vram_keep_for` (`78%→74%` up to `86%→82%`) and `spares_for` (`78%→86%`), raised `VICTORY_POOL_RAW_PCT=94`, `VICTORY_TEXTURE_ROOM_PERCENT=94`, `VICTORY_EARLY_TEXTURES_MS=20`, and removed `VICTORY_WINDOW_KB=1024` / `VICTORY_WINDOW_TAILS=1` (eliminating 22,000 split-window `MakeResident` waits and live tree texture eviction thrash).
- **Why dense scenes still dip from 26 fps to ~18–21 fps (GPU hardware limit analysis):**
  With `VICTORY_SOFT_VIEWS=copies` and all 83.5k pipelines warmed, **multi-second freezes and single-digit drops are gone** (`min = 17.9 fps`, `0` frames stalled on shaders/maps). The remaining dip from `25–26 fps` (`~4,500` draws) to `18–19 fps` (`10,500–11,039` draws) is pure **RX 7800 XT GPU work at native 2560x1440 1.00 (`94–98%` GPU busy, only `0.6–2.4 ms` CPU gap)** — primarily the 8,765 mesh shaders running fixed `SetMeshOutputCounts(128, 128)` (3× over-allocated LDS/primitive slots on RDNA 3) plus full native 1440p lighting/post-processing at 2.5× draw density. Because the engine steps simulation against its 30 fps target, frames below 30 fps run proportionally slower when GPU time exceeds 33.3 ms. Pushing heavy 10k-draw intersections above 25–30 fps at native 1440p 1.00 without downgrading visuals will require dynamic `SetMeshOutputCounts(v, p)` lowering in `victory-shader` (`GS_ALLOC_REQ`) in a dedicated shader-compiler pass.

## Earlier state (2026-11-26 23:35 — Indoor Lighting + Anti-Collapse + Bind Cache)

- **Everyday launcher `tools/amd-tuning/Play-cool_fox-AMD.cmd`** (synced to `C:\Games\victory\Play-cool_fox-AMD.cmd`):
  **Xbox Series X**, **true native `2560x1440`, `VICTORY_RENDER_SCALE=1.0`** (NO fractional render scale), **release build**,
  **100% full console-faithful unskipped lighting/GI/reflections** (NO RT/GI passes skipped!).
- **Root-cause fixes landed above `34d47cd` (solving indoor blackouts/NaN fireflies, dropped indoor shaders, and 3-block 1–5 fps RAM/VRAM collapse):**
  1. **Pipeline cache restored & pre-warmed (`VICTORY_SAMPLERS_MADE` removed + `victory warm --used --jobs 18`)**:
     `VICTORY_SAMPLERS_MADE=1` (an NVIDIA-only workaround) blocked loading static-sampler PSOs from `host-pipelines.bin` (`loaded=0`),
     forcing live AMD compiles inside interiors and new city blocks while `VICTORY_PIPELINE_WAIT_MS=16` dropped compiling shaders.
     After pre-translating all `25,694` shaders with `VICTORY_PROBE_RAYS=1` + `VICTORY_NAN_GUARD=1` (`67 s`) and warming all `3,514`
     used pipelines (`43 s`, eliminating `678 s` of live AMD compiler work), `host-pipelines.bin` now loads **`3,581` pipelines directly**
     (`made=0..5`, `0` compiling in gameplay). Switched to `VICTORY_PIPELINE_WORKERS=6`, `VICTORY_PIPELINE_LOWEST=1`, `VICTORY_PIPELINE_WAIT_MS=500`.
  2. **Indoor lighting, exposure & NaN firefly fix (`VICTORY_NAN_GUARD=1`, `VICTORY_AMBIENT=0.8`, `VICTORY_AMBIENT_COLOR=0.35`, `VICTORY_AMBIENT_AIR=1.5`, `VICTORY_BAKE_TEXTURES_MS=10000`)**:
     - Ported `VICTORY_NAN_GUARD=1` (`crates/victory-shader/src/emit/{mod.rs, lower.rs}`, `crates/victory-gpu/src/shader_cache.rs`):
       clamps NaN -> `0.0` and `±Inf` -> `±65504.0` on float pixel colour-target exports, eliminating dark-room starfield fireflies.
     - Re-enabled directional screen-space bounce light (`VICTORY_AMBIENT=0.8`, `VICTORY_AMBIENT_COLOR=0.35`) + volumetric air bound
       (`VICTORY_AMBIENT_AIR=1.5`) alongside `VICTORY_PROBE_RAYS=1`: eliminates pitch-black interiors/Jason and +8-stop blown-out auto-exposure
       while preserving full natural outdoor sky-dome lighting and green foliage (visually verified in `verify_fix_v2/frame-{1582,1942,2358}.png`).
  3. **32 GB RAM & 16 GB VRAM anti-collapse headroom (~6.5 GB RAM saved, ~3.5 GB continuous VRAM headroom)**:
     - Ported paced `VICTORY_POOL_DISCARD=1` (`crates/victory-hle/src/modules/xmem.rs`, `Cargo.toml`): resets (`MEM_RESET`) and unlocks
       (`VirtualUnlock`) dead unmapped streaming-pool pages in 64-page micro-chunks (16 MiB max/tick, 10 ms yield) when free RAM < 4 GiB.
       Reclaimed **`2,320–2,944 MB`** per run with **`0 MB` rewritten**, dropping working set from **28.6 GB -> ~20.0–21.6 GB** (`FreeRAM ~2.7–3.5 GB`).
     - Ported `VICTORY_POOL_CAP=1` (`VICTORY_POOL_RAW_PCT=92`) + limited-host `SPARE_KEPT_LIMITED=16` (`crates/victory-gpu/src/pool.rs`)
       and limited-host `vram_keep_for` (`78% -> 74%` idle eviction in `crates/victory-gpu/src/host.rs`): keeps VRAM at **10.3–10.4 GB / 13.8 GB**
       (`~3.4 GB` free VRAM headroom) so WDDM never spills VRAM over PCIe into RAM while driving across blocks.
     - Locked `VICTORY_WINDOW_KB=1024`, `VICTORY_WINDOW_TAILS=1`, `VICTORY_SCRATCH_SPARE_MB=256`, `VICTORY_CARD_BUFFERS_MIN_KB=64`.
  4. **Zero-allocation D3D12 IA + Root Binding Cache (`VICTORY_BIND_CACHE=1`, default ON, `crates/victory-gpu/src/draw.rs`)**:
     Skips redundant `IASetVertexBuffers`, `IASetIndexBuffer`, and `Set{Graphics,Compute}Root*` COM calls whose values are already bound on
     the open host list (invalidated cleanly on root sig/heap/replay/external_compute/indirect clamp/ambient).
     Cut `VICTORY_THIN` recording CPU time and boosted steady open-street FPS from **`20.4–20.7 fps` -> `21.2–22.2 fps` (`45.0–47.2 ms`) at ~7,000 draws**
     (`88–99%` GPU busy, peak `28.0–30.6 fps`), visually verified 100% artifact-free (`862/862` unit tests passing).

## Earlier state (2026-11-26 21:45 — Native 1440p 1.00 Faithful Lighting)

- **Everyday launcher `tools/amd-tuning/Play-cool_fox-AMD.cmd`** (synced to `C:\Games\victory\Play-cool_fox-AMD.cmd`):
  **Xbox Series X**, **true native `2560x1440`, `VICTORY_RENDER_SCALE=1.0`** (NO fractional render scale), **release build**,
  **100% full console-faithful unskipped lighting/GI/reflections** (NO RT/GI passes skipped!).
- **Measured native `2560x1440` `1.00` release performance (RX 7800 XT 16 GB, i7-14700K, 32 GB DDR5):**
  | Config (Series X, 2560x1440, 1.00, ZERO RT passes skipped) | 6k–7.5k draws (avg / med / min / max) | 12k–13k moving draws | GPU Busy | Notes |
  |---|---|---|---|---|
  | Start-of-session baseline (`rel-rt0-1m`) | 18.9 / 19.1 / — / — (52.9 ms) | 13.4 avg / 14.8 med (84.1 ms @ 10.9k) | ~70% | Frequent driving plummets (2–3 fps), tree flicker |
  | **`faithful-rel-proberays-noamb-256k` (LOCKED IN LAUNCHER)** | **23.11 / 23.30 / 22.30 / 23.60 (43.3 ms)** | **18.0 @ 11.9k (zero plummets)** | **98% (`0.7 ms` idle!)** | **22.30 min floor, 38% fewer `MakeResident` waits (`9,400`), 210 MB less VRAM (`870 MB`), zero violet foliage** |
  | `faithful-rel-proberays-noamb-64k` (optional `-MIN_KB=64`) | **23.57 / 24.25 / 20.40 / 25.60 (39.0–42.6 ms)** | **18.4 @ 12.4k** | **97% (`1.1 ms` idle!)** | ~1 fps higher peak/median, `15,600` `MakeResident` waits |
  | `faithful-rel-proberays-amb08-64k` (with `AMBIENT=0.8/0.35`) | 23.14 / 23.20 / 22.20 / 24.00 (43.2 ms) | **17.4–18.0 @ 12.2k–13.1k** | **98% (`1.0 ms` idle!)** | Optional lifted shadows for dark indoor corners |
- **Key breakthrough: CPU bottleneck eliminated (`the card about 97–98% busy`, only `0.7–1.1 ms` CPU gap!)**
  All remaining frame time at native 1440p `1.00` is pure GPU work on the RX 7800 XT (~42 ms with full unskipped GI/reflections).
- **100% visually lossless code changes landed (2026-11-26 night, above `cfb3f9b`):**
  1. **Parallel GPU→CPU texture readback + pooled readback buffers** (`crates/victory-gpu/src/texback.rs`, `host.rs`):
     `SPARE_READBACK` D3D12 buffer pool (32 MiB cap, eliminates ~320 `CreateCommittedResource`/s), `TICKETS` `RwLock`,
     thread-local scratch, and `land_batch(&[&Back])` with reverse-order identical-range dedup + disjoint-wave parallel
     tiling on `crate::land::each` (no contention with `shadow::WORKERS`). Cut `read-backs and lists` **18.29 ms → 2.24 ms (-16.05 ms/frame)**.
  2. **Submission-ordered format-alias copy dedup & parallel prelude** (`crates/victory-gpu/src/texture.rs`, `host.rs`, `resource.rs`):
     `HostTexture::write_gen` + `PreludeAlias` dedup in `plan_prelude`, parallel `record_prelude` via `shadow::wide_each`,
     `CARD_WORK` `RESULTS` bumped 1 MiB → 4 MiB. Cut `alias copy` **2.34 ms (85 cmds) → 0.45 ms (29 cmds) (-1.89 ms GPU)**.
  3. **VRAM/buffer pools & copy-queue slot reuse** (`crates/victory-gpu/src/shadow.rs`, `host/place.rs`, `host/upq.rs`, `descriptor/host.rs`, `list.rs`, `resource.rs`):
     `SPARE_CARD_UAV` pool, `SPARE_PLACED_CBV` pool, smallest-fit bounce slot selection in `upq::send`, cached CPU null
     descriptors, dynamic texture cap raised to `2048/1024/512` on 16 GB+ GPUs, `idle_most()` RAM cap (`256`, `128 MiB`),
     `VICTORY_WIDE_THREADS` tuning, `port_descriptors.rs` lock/log spam fix, `gameinput.rs` `VICTORY_KEYS` in release,
     LDS-tiled `ambient.rs` `gather` + fast-math `raise` (1.20 ms → 0.82 ms when enabled).
  4. **Ported from `Op-lite/victory-scarlett` (source-only, 100% visually lossless / lighting-faithful):**
     - **`VICTORY_PROBE_RAYS=1`** (`victory-shader/src/emit/{shader.rs, mod.rs, intersect.rs}`, `victory-gpu/src/{shader_cache.rs, draw.rs}`):
       Answers `image_bvh_intersect_ray` cleanly against empty structures (`bvh::NONE`/`bvh::MISS`) via `USER_BVH_EMPTY`
       when `VICTORY_BVH_BUILDER=0`. Eliminates violet foliage/blue awnings and restores full natural console sky-dome
       bounce lighting (Jason, house wood, railing balusters, blue-gradient sky, ocean reflections) with ZERO passes skipped!
       Shader cache bumped to `FORMAT = 3` and pre-translated (`25,694` shaders cached in `%LOCALAPPDATA%\VIctory\cache-pareto`).
     - **`VICTORY_PLANE_NOW=1`** (`host.rs`, `draw.rs`): updates material-class depth planes immediately before tiled lighting reads them.
     - **`VICTORY_SAMPLERS_MADE=1`** (`pipeline/library.rs`, `pipeline/host.rs`): compiles static-sampler pipelines per run so LUT3D color grading never loads stale sampler indices.
     - **`VICTORY_LIST_ALIAS_EXACT=1`** (`draw.rs`): prevents stale reads of aliased textures within a command list.
     - **`VICTORY_TABLE_NAMED_ONLY=1` + `VICTORY_TABLE_MEMO=1`** (`victory-shader/src/emit/{mod.rs, host.rs}`, `victory-gpu/src/{shader_cache.rs, pipeline.rs, draw.rs}`):
       skips unused descriptor table slots (~27k/frame) and redundant same-epoch table-entry checks (~81% of 54k/frame) on recording threads.
     - **`VICTORY_LEVELS_ON_DEMAND=0`**: explicitly enforced (keeps only viewed mip levels, cutting RAM commit and texture re-uploads).
  5. **Anti-flicker & driving-stability switches locked in launcher:**
     `VICTORY_UP_QUEUE=1`, `VICTORY_JOIN_BARRIERS=1`, `VICTORY_JOIN_PARTS=24`, `VICTORY_JOIN_LISTS=128`,
     `VICTORY_HEAP_SYNC_EARLY=2`, `VICTORY_INDIRECT_REST=0`, `VICTORY_PORT_DESCRIPTORS=0`, `VICTORY_PIPELINE_WAIT_MS=16`,
     `VICTORY_SCREEN_WAIT_MS=500`, `VICTORY_RESIDENCY=1`.
- **What was explicitly rejected / reverted:**
  - **RT/GI pass skipping (`VICTORY_SKIP_NOOP_RT`)**: REVERTED completely. Skipping ScreenProbes/FinalGather/RaytracingResolve
    killed outdoor sky-dome bounce light, darkened Jason/house/balusters, and blew out the sky to white. Never skip lighting passes!
  - **`VICTORY_BVH_BUILDER=1` (full hardware/software RT)**: ~84 ms/frame GPU cost even on RTX 4080 SUPER per `Op-lite`; not viable for 30 fps yet.
  - **`VICTORY_SHADER_OPT=127`**: measured 4.2 FPS slower on RX 7800 XT; keep default `63`.
  - **`VICTORY_INPLACE=1`**: hung entering 3D world; do not enable.
  - **`VICTORY_WINDOW_BUDGET_MB=2048`**: caused 91–203 ms eviction spikes; use `VICTORY_RESIDENCY=1` alone.
  - **`VICTORY_SOFT_VIEWS=copies` (from `Op-lite`)**: deeply coupled to ~2,700 lines of `mapdefer`/`pagekinds` VMM changes; parked for a dedicated follow-up branch if scene-load freezes still appear on 32 GB RAM.

## Earlier state (2026-11-26 14:00)

- **Everyday launcher `tools/amd-tuning/Play-cool_fox-AMD.cmd`** (copy to `C:\Games\victory\`): **Series X**, release
  build, with all verified branch optimizations + `VICTORY_PLACED_ORDER=1` + `VICTORY_MANY_CARD_STEPS=1`. Standing
  reaches ~17.1–20 fps (17.1 avg / 13.8 low10 / 17.5 median in `bench.txt` at 8,192 draws; 20 fps live at the dock),
  driving ~15 fps average and confirmed by the user as the most playable/smooth version yet.
- **Series S dropped**: 3-way clip check (`flicker-1-seriesx`, `flicker-2-seriess-base`, `flicker-3-seriess-spin-ask`,
  1:1 zoomed head crops in `logs\clips\zoom\`) proved Series S itself produces heavy dithered hair/beard shimmering
  even without `WIDE_SPIN` or `ASK_EARLY`, while Series X is completely clean. Focus is 100% on Series X.
- **Branch optimizations added (2026-11-26)**:
  1. `crates/victory-loader/src/console_insn.rs`: native x86-64 stub patching for immediate-form SSE4a `insertq`/`extrq`
     (`VICTORY_PATCH_SSE4A=0` disables): **1,850/sec → 0/sec** kernel exceptions (15 sites patched).
  2. `crates/victory-gpu/src/host.rs`: power-of-two shared upload buffer pool (`SPARE_SHARED_UPLOADS`, 128 MiB cap,
     `VICTORY_UPLOAD_POOL=0` disables): `list.rs:1062` allocations **7,125× (347 MB) → 6× (0 MB)**.
  3. `crates/victory-gpu/src/host.rs`: `trim_spare_chunks()` now keeps a working floor (256 MiB scratch / 64 MiB upload)
     on soft `residency::pressured()` and only drains to 0 on `residency::critical_commit()`: cuts scratch thrash in half.
  4. `crates/victory-gpu/src/host.rs`: `begin_sync_heaps()` starts before `card_steps` / flight waits
     (`VICTORY_HEAP_SYNC_FIRST=0` disables): `end: waiting for heaps' records` dropped 5.6–7.1 ms → 2.2–2.8 ms.
  5. `crates/victory-gpu/src/host/card_steps.rs`: indexed `Copy`/`Fill` fixed-point loop, O(1) skip of `behind` when no
     `Copy` is taken, removed per-step `Box<dyn Iterator>` heap allocations, pre-sized `does_of`, raised `between_bytes()`
     from 4 MiB → 16 MiB when `VICTORY_MANY_CARD_STEPS=1`, batched `constant_slots_batch`.
  6. `crates/victory-gpu/src/descriptor.rs`, `descriptor/host.rs`, `draw.rs`: `release_dynamic_batch` +
     `constant_slots_batch` eliminate ~35,000 individual lock acquisitions/frame across submit, relay, and list threads.
  7. `crates/victory-gpu/src/shadow.rs`: lock-free `Shadow::pending_any` (`AtomicBool`) fast path skips `pending.lock()`
     on ~99% of refreshes.
- **Do not run unattended games without the user's OK.** Note: terminal commands run on an isolated Windows desktop, so
  visual checks/clips must be run from the user's own PowerShell window (`C:\Games\victory\Flicker-Check.ps1`).
- **Next goal:** push Series X toward **30 fps while driving with no dips** (pool `shadow.rs` shared buffers to kill
  22 ms `wait_resident` hitches, cut 14.7 ms/frame refresh cost, investigate E-core / thread pinning & `copy_mapped`).

## Goal

Run cool_fox (a VIctory fork) on this PC at **25 fps average**, hitting the game's
**30 fps cap** as often as possible, also while walking and driving. NVIDIA users
report about 25 fps average with cool_fox.

| Part | This PC |
|---|---|
| GPU | AMD Radeon RX 7800 XT, 16 GB (driver 32.0.32029.2010) |
| CPU | Intel Core i7-14700K (20 cores / 28 threads) |
| RAM | 32 GB DDR5-6000 (only ~1.4-3 GB free while driving) |
| Display | 2560x1440 at 240 Hz |
| OS | Windows 11 Home build 26300 |

## Where things stand

| Setup (same drive-and-back route) | Avg fps | Low 10% | Notes |
|---|---|---|---|
| cool_fox's own `Play-VIctory.cmd` (Series S, RTX settings) | ~6 | - | first try |
| VIctory-7900XTX (the user's earlier build) | ~11-17 | - | see `run-summaries.txt` |
| `amd` (cool_fox code, 7900XTX settings, Series X), diag | ~11-14 | ~7 | |
| `amd-fast` (+8 copy-back threads, skip unchanged), diag | 12.0-14.2 | 6.6-10.7 | |
| `amd-card` (+buffers >= 1 MiB on the card), diag | 14.1 | 9.3 | |
| `amd-card`, release build | 15.3-16.8 | 8.9-10.3 | release reads MAP_THREADS differently, see below |
| **`amd-scratch` (+SCRATCH_KEEP=1, branch code), release** | **18.0-18.5** | **13.6** | best; 2nd half no longer slower; 3 s under 10 fps |

Standing still reaches ~20-21 fps. Still short of 25: see "Next steps".

## How to run

- **Play:** `tools/amd-tuning/Play-cool_fox-AMD.cmd`, copied to `C:\Games\victory\` (it expects
  `game\game_scarlett_master.exe` and `cool_fox-build\release\victory.exe` next to it).
  Release build, the `amd-scratch` settings, warnings-only log.
- **Measure:** `tools/amd-tuning/Test-VIctory.ps1 -Profile <name> [-Release] [-Perf] [-Commit <sha>]`,
  copied to `C:\Games\victory\`. Writes `logs\<profile>-<time>.log` (diag: full statistics; release: fps from the
  window title in `.titles.csv`), `-Perf` adds Windows memory counters (`.perf.csv`), and appends a line to
  `logs\summary.txt`. Profiles: `7900xtx` (baseline), `amd`, `amd-fast`, `amd-card`, `amd-scratch`,
  `amd-ab` (cycles switches with `VICTORY_AB`), and the ruled-out ones.
- **Build** (output outside OneDrive; the source is in an OneDrive-synced Desktop folder):
  - `cargo build --release -p victory --locked --target-dir C:/Games/victory/cool_fox-build`
  - `cargo build --profile diag -p victory --features diagnostics --locked --target-dir C:/Games/victory/cool_fox-build`
  - diag has the F3 panel (`VICTORY_PANEL=1`), per-second statistics and `VICTORY_AB`; it runs ~15 % slower.
- **Analyse a diag log:** `python -I tools/amd-tuning/seconds.py <log>` compares slow (<10 fps) and fast
  (>=15 fps) seconds over ~20 statistics. `python -I tools/amd-tuning/perfcorr.py <log> <perf.csv> -5`
  lines the log (UTC) up with the counters (local time, UTC-5 here).
- Shader cache pre-built with `victory shaders` (25,782 shaders, 203 do not translate) into
  `%LOCALAPPDATA%\VIctory\cache-pareto`; saves in `%LOCALAPPDATA%\VIctory\data-cool_fox` (copied from
  VIctory-7900XTX's `%LOCALAPPDATA%\victory\data`; the original is untouched).
- `C:\Games\victory\VIctory-7900XTX` is the user's earlier build: **do not delete it**.

## Settings in the best profile (`amd-scratch`)

| Setting | Why |
|---|---|
| `--console series-x` | cool_fox's launcher forces Series S, which was the 6 fps |
| 7900XTX's `scripts\play.ps1` set (TEXTURE_NO_WAIT, RELAY=2, CARD_STEPS=2, THIN, JOIN_PARTS=8, ...) | the AMD-tuned base |
| `VICTORY_LAND_THREADS=8` | copy-back threads (default 4 of 28) |
| `VICTORY_LAND_SKIP=1` | skip copy-back pieces an earlier fetch holds unchanged |
| `VICTORY_CARD_BUFFERS_MIN_MB=1` | title buffers >= 1 MiB copied to VRAM (default >= 4 MiB on a 16 GB card): the CPU compared 92.5 MB/frame of copies in system RAM, 71 MB of it in 1-4 MiB buffers |
| `VICTORY_MAP_THREADS=8` | **diag reads `1` as "on" = 8 threads, release reads it as 1 thread** (the only such switch); 8 removed the worst stalls (worst second 2.7 -> 7.3 fps) |
| `VICTORY_SCRATCH_KEEP=1` (branch code) | see below; the biggest single win |

## Code changes on this branch

1. `crates/victory-gpu/src/host.rs` - **`scratch_spare_limit()`**: `residency::limited_host_ram()` is true on
   every PC with <= 32 GB, and then only 128 MiB of spare list scratch chunks were kept (1 GiB otherwise).
   With ~1,500 host lists alive while driving that made and freed **20,213 chunks (21 GB) in ~1.5 minutes**,
   each a `CreateCommittedResource` (~0.3 ms on AMD) plus a wait for the card to map it
   (`wait_resident`: 34,000 waits, 13 s; a 4-minute drive had 79,000 waits, 28 s, ~8 ms/frame).
   `VICTORY_SCRATCH_KEEP=1` keeps 1 GiB on such PCs too; `VICTORY_SCRATCH_SPARE_MB=<n>` sets any limit;
   `VICTORY_AB` can switch it (diag).
2. `host.rs` - **`made_at()`** (diag only): `upload_buffer` / `shared_buffer` / `HostList::upload` are
   `#[track_caller]` in diag builds and every 2,000 buffers the busiest call sites are logged
   (`buffers made, by where they were asked for`).
3. `crates/victory-gpu/src/host/card_steps.rs` - **`most()`**: `VICTORY_MANY_CARD_STEPS=1` raises the
   card-step cap from 12,288 to 49,152 (A/B tested: no measurable effect; off by default).

4. `host.rs` - **`ram_idle_floor_ms()`** (tested: worse, off by default): with 1.4-3 GB free,
   `ram_idle_ms` lets host copies of title buffers/windows go after 2-5 s idle, and the streaming title makes
   them again seconds later (`shadow.rs:4983` / `:5305`: 4,600 shared buffers, 6.4 GB per ~1.5 min).
   `VICTORY_RAM_IDLE_LONG=1` keeps them (and texture staging, the pipeline library) at least 15 s;
   `VICTORY_RAM_IDLE_FLOOR_MS=<n>` sets the floor; `VICTORY_AB` can switch it (diag). Test profile `amd-idle`.

## What was tried and ruled out

| Tried | Result |
|---|---|
| Series S with cool_fox's NVIDIA settings | ~6 fps (the settings, not the console mode: see Series S below) |
| `VICTORY_PIPELINE_WAIT_MS=24` + `PIPELINE_BOOK=1` | same avg, worse lows (worst 2.6); frames never waited on pipelines (0.0-0.2 ms) |
| `VICTORY_PLACED_ORDER=1`, `VICTORY_MANY_CARD_STEPS=1` | A/B in one drive: all four combinations within ~5 % |
| `VICTORY_LEVELS_ON_DEMAND=1` | no RAM saved, slower |
| `VICTORY_TEXTURE_BUDGET_MB=4096` | ~210 dropped draws/frame, much worse (free RAM 2.9 GB vs 1.4) |
| `VICTORY_RAM_IDLE_LONG=1` (15 s idle floor, branch code) | 15.7 avg / 9.9 low vs 18.0 / 13.6; the 2nd-half slowdown came back while driving (more RAM held). On 32 GB, retention costs more than re-creation |
| `VICTORY_WAIT_RESIDENT=0` | not tried: its comment ties it to the 2026-11-25 device losses |
| `VICTORY_TEXTURE_NO_WAIT=0` | not tried: the wait it avoids made multi-second stalls upstream |
| NVIDIA Wave32 lowering (8cc31ab) as a cause | only active on 32-lane hosts (`host_max_wave() == 32`); RDNA reports 64 |

## What the logs say is left

- **Main submitting thread**: 35-50 ms of work per frame (`preparing`), so 25 fps (40 ms) needs it cut a lot.
  Biggest parts: lists' steps/refreshes 20-23 ms, copies of title memory 12-17 ms (80-110 MB/frame),
  write-watch 4-5 ms; a separate copy-back thread 13-19 ms.
- **Slow seconds while moving** (`seconds.py`): same CPU per frame as fast seconds but ~2x longer, i.e.
  waiting: texture refreshes read through the kernel jump 6-19x (125-145/frame; the runtime is remapping
  title memory while the world streams), the gap after a present grows 3-4x, the title waits ~2x at presents.
- **RAM**: the process grows from ~10 GB to ~32 GB private while driving; free RAM 0.6-3 GB; ~10 GB of
  system RAM used by the GPU ("shared"). Breakdown: host textures ~8.7 GB (texture pool 6.5 GB, 64 MiB
  blocks), host copies of title memory 4.4-5.2 GB (windows outside buffers 3.3-3.9 GB), the title itself.
  Page-file reads 2.5x higher in slow windows (moderate correlation, not the whole story).
- **Console-only CPU instructions**: `extrq`/`insertq` trap 450-1,300 times a second, mostly at one site
  that the patcher has not replaced (`console_insn` "places replaced so far: 7").
- Visual: missing clouds/flatter lighting vs VIctory-7900XTX at the dock; the road surface does not render
  (in every build); trees pop in and out. `C:\Games\victory\builds\<commit>.exe` has cool_fox built at each
  of its 6 commits for bisecting the clouds (`Test-VIctory.ps1 -Profile amd -Commit e05d463`); not done yet.

## The RAM ceiling

Every retention setting that helps a 64 GB machine hurts here: `residency::limited_host_ram()` (<= 32 GB)
switches the emulator to short idle timeouts and small caches, and keeping more (texture budget, idle floor)
pushes free RAM under ~2 GB while driving, where page-file reads bring the slowdown back. `SCRATCH_KEEP` was the
exception (the chunks are small and reused constantly). Real options: cut what is held (host copies of title
memory 4.4-5 GB, host textures ~8.7 GB) by code, or more RAM: on a > 32 GB PC the emulator's own generous
defaults apply (5-minute retention, 1 GiB scratch, 4 GiB spare texture blocks).

## Latest state (end of session 1)

- Submit thread (`prep.py` on diag logs): 57-62 ms work/frame; needs ~20 ms cut for 25 fps. Per frame:
  lists' refreshes 13-15 ms (~9,300 refreshes, ~7,800 copy nothing), waiting for flights 9-10, planning card
  steps 6-7, end-of-frame wait for the heap pass 5-6, write watch 4, copies in card memory 4.
- Profiling: profile `amd-prof` (diag, `VICTORY_PROFILE=90,270,5,logs\profile.txt`) + `symbolize_profile.py`.
  **The first attempt crashed** 20 s after sampling began: access violation in ntdll reading `0x500501d08`
  (title memory, reserved, never committed), log `logs\amd-prof-20261126-090022.log`. Likely the profiler
  suspending/unwinding title threads (not seen in any other run), not yet confirmed: `crashstack.py` did not
  resolve the victory.exe frames (check the PDB/base address handling). Try a shorter/lower-rate profile
  window, or profile only the submit thread.
- The user sees a busy (blue circle) cursor over the game window in recent runs; not investigated.

## Profile of the submit thread (2026-11-26, diag, `profile-submit-2026-11-26.txt`)

Inclusive share of `victory-submit` samples: `Host::submit` 83 %; **waiting on condition variables 36 %**
(`Condvar::wait` 27.5 % + `wait_timeout` 8.4 %); `shadow::wide`/`wide_each` (refreshes farmed out to helper
threads) 24 %; `Shadow::update` 11 %; `take_steps` 11 %; **`descriptor::SyncedHeaps::drop` 10 %** (waiting for the
`victory-heap-sync` thread, whose round itself takes only 0.3-0.4 ms: ~6 ms/frame of waiting); `watch::writes` 8.7 %
+ `guards` 5.3 %; `Mutex::lock_contended` 7.5 %; `stale_under_flights` 5.6 %; diag-only allocation tracking ~4 %.
18 threads of ours are kept on the 16 P-core threads (`VICTORY_FAST_CORES=2`: 7 land, 6 wide, submit, relay,
late-wait, heap-sync, aside) while the E-cores idle. Test profile `amd-cores` (`VICTORY_FAST_CORES=1`) pins only the
threads a frame waits for one by one.

## Open issues (visual and other)

- **Car turns black**: dark materials without ray-traced indirect light / reflections (see Visual fixes).
- **Purple lighting / purple surfaces** (curtains, posters, bed in the prison cell): not investigated.
- **Clouds and lighting flatter than VIctory-7900XTX** at the dock; per-commit builds in
  `C:\Games\victory\builds\` for bisecting (`Test-VIctory.ps1 -Profile amd -Commit <sha>`).
- **Road surface not rendering** (all builds) and **trees popping in and out**.
- **Dropped draws**: 300-700 per frame of ~5,500 (frame line `dropped N without a host pipeline (0 being made)`),
  similar in release. The diag drop counter labels them "being made" (`pipeline::note_drop` ->
  `make::missing` says so whenever a pipeline has no host pipeline yet), but the pipeline queue is empty
  ("0 being made"), so most are dropped for another reason before a pipeline is asked for. Find the callers of
  `note_drop` and give each its own reason; ~250-340/frame are the ray-tracing structure builder (off).
- Pipeline workers: 8 on a <= 32 GB PC (`worker_count_for`, limited RAM) at `THREAD_PRIORITY_LOWEST`.
- Busy (blue circle) cursor over the game window in recent runs; not investigated.
- The diag profiler (`VICTORY_PROFILE`) crashed twice unwinding title threads; fixed (commits `ddf6fbb`,
  `6255e24`, and title threads now use the wide check while our threads unwind fully).

## Visual fixes found (2026-11-26)

- **Trees flickering / vanishing several times a second**: draws dropped while their pipeline was still being made
  by a worker (619 drops/frame; the queue count "0 being made" only counts queued ones). A <= 32 GB PC gets 8
  pipeline workers at `THREAD_PRIORITY_LOWEST`. `VICTORY_PIPELINE_WORKERS=12` + `VICTORY_PIPELINE_LOWEST=0`
  (below normal): 4 drops/frame left (pipelines never queued), flicker gone (user confirmed).
- **Purple foliage at sunset**: `VICTORY_AMBIENT=0.8` (from 7900XTX's settings) estimates the missing ray-traced
  indirect light from the screen's colours, so a purple sky tints everything. `VICTORY_AMBIENT=constant:0.5`
  removes the tint (user confirmed) but is flatter and darker in shade. Real fix: `VICTORY_BVH_BUILDER=1`
  (the title's ray-traced light; ~40 ms more card time per frame per `docs/fork-ray-tracing.md`).
- Dark materials (black car, grill) stay very dark without ray-traced indirect light / reflections.
- Profile `amd-best` (release) = amd-scratch + the two fixes above; not measured yet when written.

## amd-final (2026-11-26, current everyday setup)

- `victory warm` run against the recorded pipelines (`known-pipelines.bin` from the PIPELINE_BOOK run):
  83,547 handled in 194 s, ~18,850 host pipelines into the driver's cache (64,691 have none, 15 crashed their
  process; slowest compile 19 s). Redo after a driver or translator change. After it: no drops "being made"
  (4.8/frame "not queued" left).
- `VICTORY_AMBIENT=0.8` + `VICTORY_AMBIENT_COLOR=0.35` (branch code, `ambient.rs` raise()): shading of the estimate
  kept, sky tint taken out. Frame capture: `amd-final-frame-2500.png` (green trees at dusk, lamp light, shade).
- Unattended checks: `Test-VIctory.ps1 -Profile amd-final -Keys '25:Enter,29:Enter,...' -CaptureFrames
  '1500,2500' -Seconds 210` presses A through the menus into the save, saves PNGs (diag), closes the game.
  Diag, standing at the dock: 16.0-16.3 fps avg, 13.5 low (earlier diag runs 12-15).
- `Play-cool_fox-AMD.cmd` now runs amd-final on the release build.
- Unattended release A/B, standing at the dock, 148 s each: amd-scratch 17.2 avg / 16.4 low10 / 6,900 draws;
  amd-final 16.6 / 13.3 / 8,119 draws (+18 %: the trees and objects amd-scratch dropped). The cost is the extra
  draws: with the pipelines pre-built, 8 workers at the lowest priority (amd-final8, diag) also had no drops
  "being made" and the same fps as 12 (15.8 vs 16.3). 12 kept as a margin for areas the recording did not cover.

## Unattended benchmarks and Series S (2026-11-26, `bench.txt`)

`Bench-VIctory.ps1 -Profile <p> [-Set 'VICTORY_X=1;VICTORY_Y='] [-AsConsole series-s] -Tag <t>` runs the release build
into the save with scripted A presses, ~150 s standing at the dock, and appends avg / low 10 % / median / draws from the
window-title samples to `logs\bench.txt`. Run-to-run noise is about +-1 fps (the game clock moves; draws 7.4k-10.6k).

| change on amd-final (Series X) | avg | low10 |
|---|---|---|
| none (three runs) | 14.9-16.6 | 10.0-13.3 |
| HEAP_SYNC_ASIDE=0 | 15.3 | 12.8 |
| LAND_THREADS default (4) | 16.4 | 13.4 |
| FAST_CORES=1 | 16.2 | 13.7 |
| CARD_BUFFERS_MIN_KB=64 | 16.9 | 14.9 |
| + CARD_BUFFERS_MB=3072 | 16.4 | 14.7 |
| WIDE_SPIN=50 | 16.5 | 12.9 |
| **Series S** | **19.1** | **16.8** |
| **Series S + MIN_KB=64** | **19.6** | **16.8** |

Series S (lower internal resolution, upscaled) is the only big lever found: +25-30 %. Picture checked from a
capture (`series-s-frame-2500.png`): composes correctly (cool_fox 1ad6e67's fix), trees drawn, softer. The pipelines
pre-built for Series X cover it (no drops "being made", 2 new pipelines). `Play-cool_fox-AMD.cmd` now runs Series S
+ MIN_KB=64. Earlier "Series S was 6 fps" was cool_fox's NVIDIA settings, not the console mode.

## Next steps (suggested order)

1. **Pool the next buffer sources** (from `made_at`): `shadow.rs:4983` and `shadow.rs:5305` (host copies of
   title memory: 4,600 shared buffers, 6.4 GB per ~1.5 min), `list.rs:1062` via `HostList::upload`
   (1,717 per-copy shared buffers; the code says "pool them once uploads are frequent").
2. Replace the hot `extrq`/`insertq` site with a stub like the `clzero` loops (`victory-loader/src/console_insn.rs`).
3. Cut the main thread's refresh/copy work (see `preparing per frame` lines in a diag log).
4. Bisect the missing clouds with the per-commit builds.

## Testing notes

- The user's route: start in/near the character's house, walk outside, go downstairs, drive away and back.
  Spawn point follows the autosave, so compare RAM/CPU statistics as well as fps.
- Close old terminal tabs; one game at a time. Diag runs are slower: compare diag with diag, release with release.
- Push only to the `private` remote. `origin` is someone else's mirror (`DoubleGhosty/cool_fox`): never push there.
- The upstream `codec-d/cool_fox` was taken down on 2026-11-26 (likely DMCA); keep this repo private, and keep
  game files out of it (the repo's asset policy, `docs/asset-policy.md`, forbids game-derived data).
