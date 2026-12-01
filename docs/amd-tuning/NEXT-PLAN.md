# NEXT PLAN - start here (updated 2026-11-29 ~18:30, session 5)
Status, builds and fps: `HANDOFF.md` "READ FIRST - session 5". Keep: native `2560x1440` 3D in a
`3840x2160` borderless UI (`VICTORY_OUTPUT=3840x2160`, `-RenderScale 0.6666667`), no ray tracing,
30 fps cap until a locked 30. Push only to `private`. Automated tests on copies of saves only
(`work\bench-data`, `work\walk-test` from `work\walk-data-pristine`).

## STATUS 2026-11-30 ~11:30: best Play-v27.cmd. Session 7 switch tests all neutral or worse (ReBAR off, lane core,
any-core scheduling, wide threads, catch-up, texture look cap on/off on v27: 26.4-27.5 / 11.0-11.6 (136, 136 >50 ms)
vs 26.1-26.5 / 11.5-12.0 (161, 180)). The plan below needs CODE work, starting with item 1.
## SESSION 7 PLAN (reasoned 2026-11-30 ~09:45) - from "1% low ~11 walking" to "no dips under 25"
Where the time goes on a slow (40-60 ms) moving frame, from the v26 timelines (critical path):
  title CPU code ~20% | GPU (card + Present) ~22% | our submitting thread ~14% unspanned + buffer refreshes
  ("submit: refreshes ahead of writes" 14-18 ms in heavy stretches) | scheduling ("woken, not running") 5% |
  handing jobs to other threads 5% | WaitOnAddress 4% | heap pass textures, copy/texture refresh, landing 2-4% each.
Standing still the city is GPU-bound at ~30 ms (33.4 / 24.0). So, in order of expected value:
 1. Submitting thread, buffer refreshes (biggest of ours): (a) measure bytes copied vs bytes the title wrote
    (page-granular copy amplification: the title writes 4-64 bytes into many 4 KiB pages); (b) copy only the
    written dwords/blocks for small writes (the "send own" path already scatters words); (c) start a submission's
    refreshes while the previous submission is being recorded/sent (pipelining the lane); (d) one flush per
    joined batch instead of ~31 per frame.
 2. Load-in burst (first 2 min, 1% low ~5): rate-limit texture/buffer catch-up per frame by time on the
    submitting thread (not per pass), so the backlog drains over more frames instead of 100+ ms frames.
 3. Scheduling: the title's own threads + ours on 16 fast logical cores; pin the submitting/lane thread and
    the wide pool to P-cores, keep pipeline workers and DirectStorage on E-cores (VICTORY_FAST_CORES /
    cores.rs exists - check which threads it covers).
 4. GPU (standing ~30 ms): heaviest translated shaders (39f0e9aeb156a61c 3.5 ms, 34fb51b8, 2dc364df,
    df11dcd0, c7feccae ~1 ms each) - needs AMD RGA for VGPR/occupancy; then async compute (7 lists/frame).
 5. VRAM in long sessions (v27 shows gray instead of black when full): card windows 512, compaction.
Measure every change with: city walk pairs (alternate, 2x2), city soak 15 min, city spot standing; keep
console-like quality (no render scale below native 1440p, no ray tracing, no skipped passes).

## NEXT SESSION START HERE (written 2026-11-30 ~07:15, end of session 6)
Best build Play-v26.cmd (see HANDOFF). Goal: 1% low >= 25 in the city. Now: standing 24.0 (almost), walking ~11,
15-min soak 15.5 overall / ~20 after the first minutes. Order:
1. Player test of v26: black road signs / textures? (no-wait was off since v7b for a black sign.) City fps, 1% low.
2. Moving frames: cut the buffer-copy refreshes on the submitting thread ("submit: refreshes ahead of writes",
   14-18 ms in heavy stretches; host.rs Batch::refresh_front / refresh_spans, Shadow::update / copy_stale): measure
   bytes per refresh vs bytes the title wrote (page-granular copy amplification), move more of it off the
   submitting thread (start a submission's refreshes while the previous one is being sent), and cut the per-flush
   wake-ups (~31 a frame).
3. The load-in burst (first 2 minutes): spread texture/buffer work over more frames while the backlog drains.
   Tried at the end of session 6: VICTORY_TEXTURE_CATCHUP=0 on v26 (city walk, settle 5 s so loading screens were
   in the window): frames > 50 ms 146 / 152 vs 174 / 166 with catch-up, 1% low 12.5 / 11.8 vs 11.9 / 13.5 - within
   noise, not shipped; re-test with a load-in-only metric (first 120 s after the world's first frame).
4. Black textures: VRAM full in long sessions -> stand-in small copy on refusal, compaction of texture block holes,
   card windows 512.
5. GPU: shader 39f0e9aeb156a61c (3.5 ms), async compute only if its 7 lists carry real card time.
Tools: city benches (Bench-AB with VICTORY_DATA_DIR=work\city-test restored from work\city-pristine; walk keys
'75-140:W,80-86:L,95-104:J,112-118:L,124-132:J'), diag timeline (VICTORY_TIMELINE="80+84+88,15,<file>.json" -> .txt
critical paths), per-1k-draw prep metric for noisy walks, alternate A/B pairs (walk noise +-2 fps, +-2 1% low).

## SESSION 6 (2026-11-30) - player v23 city run and 1% low work
v23 city run (runs\v23-20261129-222907-678, 24.6 min, ChatGPT open in the background): 23.9 avg / 7.9 1% low
(v22: 20.2 / 4.4), 47% of frames > 40 ms, 3.4% > 66 ms, 161 > 100 ms; free RAM min 1.38 GB avg 3.15 (v22 0.18):
the pool-discard change helped; no fps decline over 24 min. City frames 40-50 ms with the card 85-99% busy
(GPU-bound), prep 16-28 ms; at hitch seconds prep 45-55 ms (textures 15-23 ms + copies 11-13 ms).
KEY FINDING: hitch frames carry ~2x the draws (city: 9,958 vs median 4,923; walk 5,338-6,580 vs ~3,900) and cost
11 us/draw vs 7.8: the title draws extra passes in those frames. Suspect: the decoration BAKE (draws decals into
textures; ~1,100 bakes in 24 min, up to 16 a frame) and its texture pass (VICTORY_BAKE_TEXTURES_MS=10000 in the
base launcher, code default 1500; bake_exact also takes slots due later). Missing textures at bake time also
bake BLACK for good -> likely cause of the black road patches / dirt mounds.
RULED OUT today: renderer port 1 off (standing 29.6 / 10.2 vs 32.3 / 18.6, free RAM 0.5 GB); texture pass caps
(VICTORY_TEXTURE_STAGE_MS=8 never reaches the world; 16: walk 37.5 / 14.6 vs default 38.5 / 17.4).
City test save: work\city-pristine (copy of the player's v23 end save; restore to work\city-test per run).
RESULTS: city-spot standing (work\city-pristine), v23 settings: 31.4 / 9.5 fps, worst 283 ms, 10 frames > 50 ms;
spikes while standing with normal draws lined up with "first bind" pipelines. `victory warm --used --again` with
the v23 settings (5,393 pipelines in 16 s: median 1.5 ms = driver cache hit, p99 509 ms, worst 9.2 s = the ~1%
compiled mid-game) -> same spot 32.8 / 22.7 fps, worst 50.7 ms, 1 frame > 50 ms. FIX SHIPPED: Run-Stability.ps1
warms (warm --used) before every start (-NoWarm skips), Play-v24.cmd = v23 + VICTORY_PIPELINE_BOOK=1 (new
pipelines met in play are recorded for the next warm-up; the book was last written Nov 26).
City GPU profile (v22-diag, timing run): lists 68.5 ms = title 60.9 (commands 43.2, ours/barriers 17.7) + preludes
6.2 (was 12.5 before CAST_ALIAS) ; heaviest: compute 39f0e9aeb156a61c 3.5 ms (one dispatch), 2dc364df5d3278b8 1.1,
34fb51b8a0312e82 1.07, df11dcd012cd7382 1.04, c7feccae4e01e454 0.85. Translated shaders saved (11,556) in the
session scratchpad for DXIL analysis (dxc in Windows Kits 10.0.26100).
Bake budget A/B (200/1500/10000 ms): no difference in 1% low (walk route went off-script: not comparable).
CITY WALK bench (city save + keys 75-140:W with turns; tag cw-*): v24 settings 27.1 / 9.1, 222 frames > 50 ms.
Moving = CPU-BOUND on the submitting thread: card only 62-74% busy, idle 6-15 ms a frame behind us; preparing
20-31 ms (copies 8-17 ms, textures 4-13 ms). Hitch frames carry 8,000-15,700 draws (median 7,100) at the normal
~8 us/draw. Diag breakdown of the submitting thread per frame (cw-diag): asking the write watch 3.5-4 ms; the
lists' steps 10-19 ms, of it refreshes 5-11 ms in ~31 flushes of 6,000-9,000 refresh checks (7,000-8,000 known
to copy nothing; with port 6 all go to the wide threads); copies in the card's memory ~2.5 ms; sending 0.8.
Switch tests on the city walk are within run-to-run noise (25-29 avg, 8.9-11 1% low for the SAME settings;
prep per 1k draws 3.25-3.99 ms): WIDE_THREADS=10 (28.8 / 10.9 then 25.1 / 8.9), +THIN_THREADS=12, no look cap,
HEAP_RECHECK=0 - none clearly better; not shipped. VICTORY_ASK_EARLY measured earlier as no gain.
BLACK TEXTURES = VRAM FULL (player v23 run): card 14.05 of 14.29 GB from minute ~4 on, 2,621 "no room" refusals
(slots stay null/neutral); texture blocks 4.2 GB with 1.0-2.0 GB free holes; and TEXTURES THE HOST RENDERS TO OR
WRITES GROW ALL SESSION: 672 / 2.6 GB at 2 min -> 1,005 / 3.5 GB at 6 min -> 1,225 / 3.8 GB at 23 min (light standing
scene: 65 / 0.4 GB). The sweep never lets those go (copystat "host copies the sweep never lets go"); diag also
counts ~200 MB of host copies of placed textures whose title memory is unmapped. CHECKED (diag city walk, copystat "sweep never lets go"): 635 of them, 2.37 GB, 0 placed, 0 with unmapped
memory, 0 unused for 30 s and unreferenced -> NOT A LEAK: the title holds them (its own targets / bake atlases).
VRAM fills because the title's textures + our host copies do not fit; fills get refused -> black. Next options:
card windows 512 MB (+~0.5 GB for fills), smaller card-buffer budget, compaction of block holes, and on refusal
a small stand-in copy instead of a null slot (crbns TEXTURE_RESCUE idea, written fresh for our tree).
OLD LEAD (kept for reference): find which of them the title
no longer uses (title object released, memory unmapped or re-placed with another texture, not shown by any slot,
not used for N s) and free them; then compaction of the texture blocks' holes. Card windows 512 vs 1024 MB on the
city walk: 26.7 / 10.5 vs 26.1 / 9.3, refusals 1 vs 3 in 60 s (too short to see the long-run fill), more title
textures alive with 512 (33.6k vs 29.0k), free RAM 2.4 vs 2.9 GB - a candidate once the leak is understood.
TIMELINE (diag, VICTORY_TIMELINE="<s>,<frames>,<file>.json" -> .json + .txt with each frame's CRITICAL PATH by
cause; city walk, 20 frames 27-46 ms): title's own CPU code 34%, host Present (GPU) 19%, card 8%, a texture's
refresh 5%, title page-mapping threads 4%, landing 2%, card-copy steps 2%, heaps' records 1.5%, GetWriteWatch 1.4%.
One heavy 62 ms frame: title code 36%, ONE texture refresh 16%, "woken, not running yet" 10% (threads ready but
no free fast core: 16 fast logical cores vs pools of 12 pipeline workers, land 8, under 6, wide 6, thin 8, views
4-6, records 6, 28 DirectStorage), landing 7%, mapping threads 10%. Console-only instructions (MONITORX/MWAITX,
CLZERO, SSE4a INSERTQ) are already patched at their first fault (console_insn.rs) - not a cost.
NEXT CHEAP TEST: fewer threads competing for the 16 fast cores (VICTORY_PIPELINE_WORKERS 12 -> 4 after the
warm-up, VICTORY_PIPELINE_LOWEST=1, LAND_THREADS 8 -> 6) and texture refresh split for big textures.
FOUND (2026-11-30 ~06:00): in moving frames texture refreshes spent up to 87% of their time "waiting for title
memory to hold still" (watch::title_memory_reading: the MAPPING lock the runtime takes alone while it remaps; 47-87
ms a frame summed over threads), and those refreshes sat on the frames' critical path. VICTORY_TEXTURE_NO_WAIT=1
(read through the kernel instead while the runtime remaps; a texture that cannot be read keeps its old contents and
is read again next refresh; one never filled takes the pages there) - our launchers had it at 0 since v7b (a black
road sign on an older build). City walk, two alternating pairs (v25 exe): no-wait 26.7 / 11.5 and 26.8 / 11.6 fps,
frames > 50 ms 128 / 142, p99 75-78 ms, texture prep 1.4 ms; wait 25.9 / 8.8 and 24.3 / 7.3, 200 / 243, 100-111 ms,
5.3-5.4 ms. SHIPPED as Play-v26.cmd (player must check for black signs/textures; fallback Play-v24.cmd).
Also tried: VICTORY_TEXTURE_SPLIT (big subresources detiled in row bands, versions\v25, on by default): only 0.2
subresources a frame are >= 2 MiB - no measurable effect (the cost was the waits, not the detile).
STRUCTURAL WORK for the moving hitches (next): (1) split big texture refreshes (copy_mapped + detile per
subresource in texture.rs Staging::detile, today one thread per texture: the longest texture bounds the flush);
(2) cut the per-flush thread wake-ups (31 flushes a frame) - batch the refresh flushes of a submission, or run
small flushes inline; (3) the write-watch asks (3.5-4 ms) off the submitting thread; (4) the player's v24 run
tells how much the warm-up already removed in real play (5,755 first binds in the v23 run).

## NEXT SESSION - RAM / STUTTER FIX, STEP BY STEP (written 2026-11-29 ~20:45)
Goal: city run with free RAM >= 3 GB all the time, no frames > 100 ms from paging, then GPU work.
Baseline to beat: player v22 city run 20.2 avg / 4.4 1% low, free RAM min 0.18 GB, shared GPU 9.9 GB.

S0 PROVE THE CAUSE + MAKE A REPEATABLE CITY TEST (before any fix):
   a. Correlate stalls with paging: sample "\Memory\Pages Input/sec", "\Process(victory)\Page Faults/sec",
      "\Memory\Available MBytes", "\GPU Process Memory(*)\Shared Usage" every 250 ms beside the frame
      trace (Get-Counter in Run-Stability.ps1, new -Counters switch); a stall is "paging" only if hard faults
      spike in the same 250 ms. If not paging: look at texture bursts / pipeline compiles / settles instead.
   b. Breakdown snapshot with Sysinternals VMMap/RAMMap at minute 4 of a city run (private, mapped file,
      shareable section = page pool, driver/WDDM) - answers "is it title, pool, our copies or the driver".
   c. City save: copy the player's current data (work\city-data from stability-state\data, never touch the
      original) and a scripted drive (VICTORY_KEYS hold W + turns, 90 s) so every candidate gets the same
      city route unattended: Bench-AB -Tag city-<x>. Metrics: avg, 1% low, frames > 100 ms, free RAM min,
      hard faults/s max, shared GPU max, VRAM max, texlate "after waiting for memory" p90.
   DECISION GATE: continue with S1-S2 only if hard faults line up with the stalls; record the evidence.
S1 MEASURE IN THE CITY (no guessing). Make a release-cheap memory line every 5 s (copy the diag-only
   copystat "memory:" summary into release: host copies of title memory by place [card / BAR / system RAM],
   windows outside buffers [count, MB, unsized], shared/upload/readback heaps alive, pool pages resident,
   texture blocks used/free, staging, our allocations, process working set). Build v24-probe, player drives the
   same route 5 min with Play-v23 settings. Output: a table of who holds the ~23.5 GB and the 9.9 GB shared.
S2 IN-PLACE WINDOWS OVER THE PAGE POOL (biggest expected cut, ~2-4 GB):
   a. Switch VICTORY_POOL_SEC_COMMIT=1: xmem.rs ~704 create the pool section with SEC_COMMIT (as on Wine).
      Check: pool discard (MEM_RESET + VirtualUnlock on views) still frees RAM; commit charge +pool size OK.
   b. inplace.rs: open the section once with OpenExistingHeapFromFileMapping (locks nothing).
   c. shadow.rs window creation: if the window's VA range maps ONE consecutive run of section pages
      (xmem knows VA -> section offset; port 1's "arrange" already lays slices consecutively), make the window
      a buffer placed in that heap at the section offset (ALLOW_CROSS_ADAPTER, no host copy, no refresh,
      no compare/landing); else keep the host copy as now.
   d. On title remap/unmap of those pages (watch::title_memory_remapping / unmapping): drop the placed buffer
      and fall back to a host copy (as port 1's title_memory_freeing does).
   e. Test: standing + walking A/B (fps, free RAM, shared GPU memory), flicker/black check with diag captures,
      then player city run. Keep only if free RAM rises and fps holds.
S3 VRAM (black patches/flashes + spills into shared memory): port crbns/victory-tapin r35
   VICTORY_POOL_DRAIN / _COMPACT (remake textures from sparse blocks into full ones, free empty blocks: 1.1-1.5 GB
   of our 4.6 GB blocks are free fragments) and VICTORY_TEXTURE_PRESSURE_SKIP / _RESCUE (small copy instead of a
   black slot when the card is full). Read their diff (gh api repos/crbns/victory-tapin/commits/3dba942c), port
   behind the same switch names, A/B walking (texlate "after waiting for memory" times, VRAM, fps).
S4 SMALLER WINS if still short: pool discard at 8192 (tested safe); unsized 4 MB windows sized from the view
   (1.9 GB); Shyun86 1b4b6cd4 idle list trimming / scratch release at landing / fetch buffer shrinking;
   VICTORY_SCRATCH_KEEP=0 (1 GiB scratch pool -> 128 MiB) if the S1 table shows it full.
S4b IF RAM STILL SHORT AFTER S2-S4: (1) VICTORY_CARD_WINDOWS_MB 1024 -> 2048 only if S3 freed VRAM (moves
   windows from system RAM to VRAM); (2) cap the host's own staging/upload pools under pressure
   (UPLOAD_POOL_LIMIT 128 MB, SPARE_PLACED_CBV, texture staging) via residency::pressured(); (3) pipelines:
   count live PSOs (driver memory ~0.1-1 MB each) and drop ones unused for minutes; (4) as a last resort a
   documented player tip (close browsers) - not a fix.
RISKS / ROLLBACK: every switch default off until a city run proves it; SEC_COMMIT changes commit charge
   (check "\Memory\Committed Bytes" vs limit), placed windows must never get tile mappings (device removal),
   watch for black/flicker regressions with diag captures (Flicker-AB, 10-frame groups) before shipping.
S5 THEN FPS: time the title's 7 compute-queue lists in the GPU timing run (decides async compute), heaviest
   shaders (39f0e9aeb156a61c etc.), frame-spike correlation for the 1% lows.
Rules: one change per build behind a switch, frozen exe per version (versions\vNN), launcher in BOTH
cool_fox-door and cool_fox-stability tools\amd-tuning, push to private main + fix branches, update HANDOFF.

## RAM PLAN (deep, 2026-11-29 ~20:10) - why the city stalls and how to fix it
FACTS (player v22 city run, runs\v22-20261129-191554-331): private bytes 33.0 GB, working set max 23.5 GB
-> ~9.5 GB of the process lives in the PAGE FILE; free RAM min 0.18 GB; shared GPU memory 9.9 GB; VRAM 13.7
of 14.5 GB; 110 frames > 100 ms. Every touch of a paged-out page is a disk read: the "slow motion".
The old fix (VICTORY_POOL_DISCARD) works (6.5 GB discarded / 5 min) but the demand is ~8-10 GB too high.

HYPOTHESES (biggest first), each with a test and a fix:
H1 Soft views (VICTORY_SOFT_VIEWS=copies, base launcher): copies of GPU page mappings kept in "books":
   47k live, 22k kept per 5 s, book_reads 12.9 GB per 5 s (2.5 GB/s memory traffic), copy_calls 350 ms / 5 s.
   If each is a 64 KiB copy: ~3 GB of duplicated pages + CPU/memory-bandwidth load.
   Test: read xmem/soft.rs for what a kept copy holds and the modes; A/B the mode in the walk/city test
   (free RAM, private bytes, fps). Fix: a mode that maps the real pages (no copy) or caps the books.
H2 Host copies of title memory in SYSTEM RAM (windows outside buffers ~3.1 GB, 480 of them whole 4 MB):
   duplicates of title RAM that the card reads over PCIe anyway. Fix: open those title pages IN PLACE
   (inplace.rs: OpenExistingHeapFromAddress1 on a view of the title's section, as renderer port 1 does for
   its 185 MB): same PCIe reads, zero duplicate RAM, no CPU sync. Watch: an opened heap pins the pages
   (title cannot unmap/protect them) - only for long-lived regions.
H3 Shared GPU memory 9.9 GB = H2 + upload/readback heaps + VRAM demotions (VRAM at budget). Measure with a
   release memory line (the copystat "memory:" lines are diagnostics-only: make a light release version).
H4 VRAM at budget -> texture refusals (black) and demotion to system RAM: port crbns r35
   VICTORY_POOL_DRAIN/COMPACT (1.1-1.5 GB free fragments in texture blocks) and TEXTURE_PRESSURE_SKIP/RESCUE.
H5 Streaming pool: v23 starts the discard at 6 GB free (standing free RAM 4.0 -> 5.35 GB); 8192 tested safe.
RESULTS (2026-11-29 ~20:30):
- H1 ruled out as a RAM cause: soft views are book entries pointing at the section's lasting view, not copies
  (they exist to stop 400-1,600 ms kernel mapping freezes while driving: keep them). Their book_reads are the
  layer reading title memory for refreshes (CPU/memory traffic, not RAM).
- Private 33 GB vs working set 23.5 GB is partly commit never touched (costs no RAM); the real signal is free
  RAM 0.18 GB: ~23.5 GB resident + other programs > 32 GB.
- H2 first try: VICTORY_INPLACE=1 (stage 1: windows over title PRIVATE memory opened in place) on v23:
  standing 32.0 / 21.4, free RAM 4.84 GB, shared 6.8 GB; walking 39.5 / 17.0 vs 39.7 / 15.8 without, free RAM
  4.31 vs 4.33 GB: no change - only port 1's 185 MB region is in place; the windows lie over VIEW memory
  (the page pool's section, SEC_RESERVE), which stage 1 turns down. NEXT for H2: make the page pool's section
  openable (SEC_COMMIT, or OpenExistingHeapFromAddress1 on the lasting view of committed runs) so windows over
  pool pages can be in place; watch the pinning (the title remaps pool pages constantly).
- H2 path found: the page pool's section is made SEC_RESERVE on Windows (xmem.rs ~704; SEC_COMMIT on Wine).
  inplace.rs notes: OpenExistingHeapFromFileMapping takes a SEC_COMMIT section, the heap IS the section, and
  opening it locks nothing (no working set, title views stay free to remap). Plan: switch
  (VICTORY_POOL_SEC_COMMIT=1) to make the section SEC_COMMIT (commit charge only; pages resident when touched;
  pool discard's MEM_RESET still works on views), open it once as a host heap, and place a window over pool
  memory as a buffer at the section offset when its VA range maps ONE consecutive run of section pages
  (renderer port 1's "arrange" already gives consecutive slices); otherwise keep the host copy. Saves the
  host copies over pool memory (part of the ~3-4 GB of copies in system RAM / shared GPU memory), cuts
  refresh traffic. Risks: windows whose pages the title remaps (re-place on remap: watch::title_memory_remapping),
  commit charge +pool size (user has ~16 GB commit headroom).
- Walking with v23 settings: 39.5-39.7 avg / 15.8-17.0 1% low (v20 exe walking earlier: 34.8 / 15.9): v22/v23
  are ~14% faster walking too.
ORDER: H1 (cheapest switch-level test) -> release memory line (H3) -> H2 in-place windows -> H4 -> re-run city.
SUCCESS: private bytes <= ~24 GB in the city, free RAM >= 3 GB, no frames > 100 ms from paging.

BEST BUILD NOW: Play-v22.cmd (player told 2026-11-29). OLD RAM FIX (VICTORY_POOL_DISCARD) IS ON AND WORKING
(6.5 GB discarded in 5 min) - not enough on its own.
DONE (2026-11-29 20:00): Play-v23.cmd = v22 + VICTORY_POOL_DISCARD_BELOW_MB=6144: free RAM 4.0 -> 5.35 GB standing,
same fps, nothing rewritten. 8192 also tested standing: 32.2 / 22.2 fps, 0 frames > 50 ms, free RAM 5.35 GB
(this scene has only ~1 GB of pool to discard; the city has ~5 GB): if v23 still pages in the city, set 8192.
TRIED (2026-11-29 19:50): VICTORY_WINDOW_KB=1024 on v22, standing bench: 32.2 / 22.3 fps, shared GPU
memory 7.8 GB vs 7.0 without, free RAM 4.0 GB both (the pool discard holds it at ~4 GB here): no RAM
gain in this scene - test in the city before keeping; the real cut needs code (unsized 4 MB windows,
host copies in system RAM).
PLAYER v22 CITY RUN (2026-11-29 19:16, 5.4 min, runs\v22-20261129-191554-331): 20.2 avg / 4.4 1% low,
69% of frames > 40 ms, 10% > 66 ms, 110 frames > 100 ms ("slow motion"); draws 8,923 a frame (v19 run:
6,693); FREE RAM MIN 0.18 GB (process eats the 32 GB: Windows pages -> the long stalls), VRAM 13.7 GB,
shared GPU memory 9.9 GB. Black road patches still there (screenshot). FIRST THING NEXT SESSION: cut RAM
(item 1 and 2e: whole 4 MB windows 1.9 GB, host copies in system RAM, shared memory 9.9 GB, crbns compaction),
then re-run; GPU work alone cannot fix 100+ ms stalls caused by paging.

DONE: tree / foliage / prop flicker (v20, player-confirmed). Best build `Play-v20.cmd`.

GOAL (player, 2026-11-29): a steady 30 fps with 1% lows of 25 or better, native 1440p. Now:
standing 30 / 19-20, driving 23 / 10 (GPU 88-98% busy): driving needs ~35-40% less GPU time a frame.
Player checks long sessions himself; priority is frame time and RAM / VRAM / GPU use.

1. **Black surfaces = RAM / VRAM budget** (HANDOFF "Memory"): port crbns/victory-tapin r35's
   `VICTORY_TEXTURE_PRESSURE_SKIP` / `_RESCUE` (small copy instead of a black slot when the card is
   full), `VICTORY_POOL_DRAIN` / `_COMPACT` (1.1-1.5 GB of free fragments in our texture blocks) and
   `_SAFE_SHOW`; cut RAM so `residency::pressured()` (free < 3 GiB) stops throttling the texture pass
   (whole 4 MB windows "asked for without a length" 1.9 GB; Shyun86's list trimming / fetch buffer
   shrinking). `Play-v21.cmd` (look cap 250 ms + no stale crash list) is a small step only.
2. **FPS (GPU-bound, card ~95% busy)** - v22 done: `VICTORY_WC_NO_BACK` (+~2 fps) and
   `VICTORY_CAST_ALIAS` (alias copies 26.5 -> 5.3 a frame, ~+6% draws/s). Ruled out 2026-11-29:
   precise barriers (`VICTORY_BARRIER_TEST=groups` on v20-diag: 27.9 / 18.8 fps without the title's
   barrier groups vs 28.8 / 19.8 with them: barriers cost nothing measurable).
   a. **ASYNC COMPUTE QUEUE (player's pick, next).** How it works today (queue.rs, host.rs, fence.rs):
      title fences are CPU memory; `queue::signal` completes when the host's ONE direct queue has run
      the submission (`host::late_signal`); `queue::wait` on a value not reached HOLDS the queue's
      later submissions on the CPU (`Held::Wait`, `release_held`) until the value is reached, i.e.
      after the GPU finished and our thread saw it - a GPU bubble at every cross-queue wait; all lists
      go through `queue::behind` (async submit thread) into `Host::submit` on `host.queue`.
      Design, behind `VICTORY_ASYNC_COMPUTE=1`:
      1. MEASURED (2026-11-29, v22 standing, frame line "title queues per frame"): direct queue 10
         submissions / ~195 lists a frame, compute queue 7 submissions / 7 lists, copy 0; queue-level
         fence waits 0 (cross-queue order goes through memory-value waits inside lists:
         `list::wait_for`, `VALUE_WAITS`, cuts). So only ~3.5% of the lists are the title's async
         compute. NEXT: in the timing run (`v22-diag`, `VICTORY_GPU_TIMING=1 VICTORY_D3D12_DRED=1`)
         sum the card time of those 7 lists (mark runs by queue kind in `copystat::Timed`); if it is
         a few ms (the heavy compute shaders `39f0e9aeb156a61c` / `2dc364df5d3278b8` may be there),
         go on with 2-5 below; if it is small, async compute is not the lever: go to 2b (shaders).
      2. Cheapest win before a 2nd queue: turn a cross-queue wait into a host GPU wait. Give each
         title fence the host submission number that will signal it; a held submission whose waits are
         all on values the host has ALREADY SUBMITTED (not yet completed) is sent at once behind a
         `host.queue.Wait(host.fence, n)` (same queue: ordering already holds, so simply not holding
         it). This alone removes the CPU round trip at each wait.
      3. Second host queue `D3D12_COMMAND_LIST_TYPE_COMPUTE` + its fence; lists of title queue kind 2
         recorded as COMPUTE lists (only dispatches, copies, compute-legal barriers; anything else
         falls back to the direct queue); title signals on it map to the compute fence, waits across
         queues to `ID3D12CommandQueue::Wait` on the other queue's fence.
      4. The layer's own steps stay on the direct queue, ordered by fences: refreshes of card copies
         before a compute submission that reads them (direct signals, compute waits), landing / compares
         after it (compute signals, direct waits); `flights` / relay bookkeeping per queue.
      5. Resource states: textures and buffers a compute list touches must be in states both queues
         accept (COMMON / UNORDERED_ACCESS / NON_PIXEL_SHADER_RESOURCE / COPY_*): the per-list state
         tracker (`list::ensure_state`) needs a queue kind, and graphics-only states are moved to COMMON
         at the end of direct lists that hand a resource to compute (or use enhanced barriers, which this
         card supports, with layouts COMMON / UNORDERED_ACCESS / SHADER_RESOURCE).
      6. Bench standing + walking + player city run; flicker / corruption check with diag captures.
      Expected: 10-20% in GPU-bound scenes if the title's compute queue carries real work (step 1 says).
   b. Heaviest title shaders: `39f0e9aeb156a61c` (3.8 ms in one dispatch), `34fb51b8a0312e82`,
      `2dc364df5d3278b8`, `df11dcd012cd7382`: dump translated DXIL, look for scratch spills / waterfalls.
   c. Layer GPU work left: ~330 compare passes, 5 alias copies, 1 depth-twin copy, ~2,300 indirect
      clamps (batched), mesh output counts (`VICTORY_MESH_COUNTS=1` once its stray triangles are fixed).
   d. Frame-time spikes (1% lows): correlate 45-70 ms frames with log events (pipeline compiles,
      texture bursts, settles, residency throttling); `tools\amd-tuning\perfcorr.py`.
   e. RAM / VRAM: see item 1 (crbns texture compaction / rescue, whole 4 MB windows, Shyun86 trims),
      port 1's 185 MB region in system RAM.
   f. CPU after the GPU: heap sync ~10 ms a frame, thin translation ~124 ms on all threads, landing.
3. Address-0 placed texture views (BC formats, ~16k per session): find what the title means (watch
   the record of one such slot over frames), then mirror.
4. Pink distant terrain/foliage (low priority, player).

(History below.)

# NEXT PLAN - start here (updated 2026-11-29 ~02:35, session 4)
Status and launchers: `HANDOFF.md` "READ FIRST". Detailed backlog: `REMAINING.md` "CURRENT STATUS".
Work strictly in priority order while preserving native `2560x1440` (`1.00`) 3D quality (`VICTORY_OUTPUT=3840x2160` + `-RenderScale 0.6666667`, borderless, `--console series-x`, NO `0.75` downscale, NO slow full BVH ray tracing):

1. **Priority #1 (ACTIVE): Fix foliage & clutter flicker (`VS_OctaVsplitWind` / `MS_VS_PropFoliageDeferred`)**
   - Always refresh `stability-state\work\walk-data` from `stability-state\data` via `robocopy /MIR` before every `Flicker-AB.ps1 -From 225 -Count 95` test (`diag` build `..\stability-build\diag\victory.exe`), keeping the game window visible.
   - `VICTORY_HOST_WAVE=32` is already ruled out (`flick-wave32-save`: `1734` full vs `1735` missing left hillside trees), and all 7 culling/HZB shaders (`4fb416369fc50b6e`, `c1488f485ad606fb`, `b83629b90cd2b7bc`, `91b10a73e48b2192`, `24317e785c8688e3`, `89d08e561897d4e5`, `2dc602192abf6288`) are captured (`VICTORY_SHADER_SAVE`).
   - Disassemble (`dxc.exe -dumpbin`) and inspect translated IR/ISA of `4fb416369fc50b6e`, `c1488f485ad606fb`, `b83629b90cd2b7bc`, `89d08e561897d4e5` for `wave*`, `barrier`, or `DepthPyramid` (`f41`) bugs.
   - Run single-variable `Flicker-AB.ps1` isolation tests on `VICTORY_BARRIER_TEST`, `VICTORY_QUEUE_WAIT=0`, `VICTORY_CUT_WAITS=0`, `VICTORY_WAIT_FORCE=1`, `VICTORY_SHADER_OPT=0`, `VICTORY_WAVE_WIDE=0`, `VICTORY_WAVE_DEEP_SKIPS=0`, `VICTORY_INPLACE=0`, `VICTORY_DEPTH_TWINS`, and `VICTORY_D3D12_GBV=1` + `VICTORY_D3D12_DEBUG=1` to pinpoint the missing barrier, queue/HZB race, or shader lowering bug until `OCTA`/`FOLI` hit `0` toggles.
2. **Priority #2: Fix flat interiors (`ambient.rs`) + check garage reflections**
   - Inspect `crates/victory-gpu/src/ambient.rs` around `VICTORY_AMBIENT_ROOM` (`found = max(found, float3(1.0, 0.97, 0.92) * (room * lit * level * open))`) where flat scalar clamping erases directional harmonics and contrast; also inspect the bright brake-rotor artifact in `frame-2976` and player feedback on `Play-v15.cmd` (`VICTORY_REFLECT_CAP=1.5`).
3. **Priority #3: Fix close-up black car panels (`descriptor/host.rs`)**
   - Inspect the 14 `placed unordered texture view not mirrored` BC1/BC7 textures (`formats 71, 72, 83, 98, 99`); implement `R32G32B32A32_UINT` twin UAV write mirroring + copy back into the BC texture (compare `C:\Games\victory\VIctory-Fast-RT-test` if helpful; capture close-up panel with `Play-v13-capture.cmd` / `F9` if needed).
4. **Priority #4: Benchmark & optimize FPS, RAM, VRAM, CPU, GPU, stability**
   - Bench `Play-v15.cmd` (`PORT_CBV=0`) vs `Play-v13-interiors.cmd` (`PORT_CBV=1`) at identical spot on `Bench-AB.ps1`; if `PORT_CBV=0` costs fps, scope it to the tables carrying vehicle part transforms.
   - Profile/cut `preparing` CPU overhead, `barrier_groups`, heap sync, and VRAM pressure to remove 13-14 fps dips and push smooth performance toward 30 fps.
5. **Cleanup & final release push:** Clean up temporary `VICTORY_CAPTURE_INDIRECT_ARGS`/`RUN_OPS` probes (or ensure zero release overhead), lock winning `v16+` release build + launcher (sync `C:\Games\victory\Play-cool_fox-AMD.cmd`), run full `--workspace` tests + `xtask`, update `HANDOFF.md`/`README.md`, push ONLY to remote `private`.

(History below.)

# NEXT PLAN - start here (updated 2026-11-29 ~01:30)
Status, builds and fps: HANDOFF.md "READ FIRST - final status". Ordered work list: REMAINING.md
"CURRENT STATUS". Next session, in order:
000. Flicker residual (HANDOFF "~14:30"): v19 fixed most (LDS accumulators); a tree still vanishes
     for single frames every 2-3 s. Capture the counter 0xd9991fef0 + 4fb41636 args in a bad v19 frame.
00. Door + fps: Play-v17.cmd (branch fix/door-cbv-watch) - player door test pending; merge the
    branch into fix/long-session-stability once the other agent's edits there are committed.
0. fps: HANDOFF "UPDATE ~04:00". Play-v16-fps.cmd (port 5 on + card windows) is fastest;
   fix the double door without turning port 5 off (copy only vehicle-part root CBs at submission).
1. Player result for Play-v15.cmd (garage reflections; tune VICTORY_REFLECT_CAP).
2. Bench Play-v15 vs Play-v13 at the same spot (cost of VICTORY_PORT_CBV=0); if large, find the
   tables that carry vehicle part transforms and exempt only those from port 5.
3. Black car panels up close: F9 capture (Play-v13-capture.cmd) next to such a car; if the panel
   texture is one of the "not mirrored" placed BC textures, implement a R32G32B32A32_UINT twin for
   UAV writes and copy it into the BC host copy after the dispatch.
4. Shadows: F9 capture in the parking lot; check the shadow-mask target (RT shadows missing).
5. Then the rest of REMAINING.md.

(History below.)

# Next session plan (written 2026-11-28 ~21:00, before the usage reset)

Baseline to start from: `Play-v7b-native.cmd` = v6 exe (`stability-build\versions\v6`) + settings
`VICTORY_MESH_COUNTS=0` (stray triangles gone), `VICTORY_PIPELINE_WORKERS=12` +
`VICTORY_PIPELINE_LOWEST=0` (Nov 26 fix), `VICTORY_TEXTURE_NO_WAIT=0` (black sign fixed),
`VICTORY_AMBIENT=1.0`, `VICTORY_AMBIENT_COLOR=0.6`, `VICTORY_MAX_STEP_MS=100`.

Ruled out for tree flicker (player-tested): half-streamed textures, pipeline drops, in-place
culling order (strict), dynamic mesh counts, card windows, render scale.
Player clue: flicker sits in a distance band that follows the player in (far trees first, then
grass/bushes/trash close by) = LOD transition distance. None right after boot while standing.
Rule for every step: one change per test, a launcher per test, frozen exe, player judges visuals.

---------------------------------------------------------------------------------------------
## Phase 1 - Tree / clutter flicker (do first, ~60% of the session)

### 1.1 Switch sweep (no code; ~15 min to prepare, player runs 3-4 min each)
Make `tools\amd-tuning\Play-v8-t<N>-<name>.cmd`, each = v7b + ONE change:

| # | Setting | Why it can cause LOD-band flicker |
|---|---|---|
| t1 | `VICTORY_PORT_CBV=0` | Port 5 reads tables' constant buffers in place (8,865/frame). A per-frame constant (LOD fade, dither frame index, camera) read while the title rewrites it for the next frame -> wrong fade -> both/neither LOD drawn. Upstream pop-10: ports 1+5 off = palms stable. Strict only covered port 1 arguments. |
| t2 | `VICTORY_PORT_CONSTANTS=0` | Port 1 off entirely (title graphics memory not in place). |
| t3 | t1 + t2 | Both ports off (upstream's pop-10 configuration). |
| t4 | `VICTORY_INDIRECT_BATCH=0` + `VICTORY_INDIRECT_WINDOW=0` | Batched/windowed clamps of all indirect records (not only in-place ones). |
| t5 | `VICTORY_COPIES_IN_PLACE=0` | Title buffer copies placed in lists; an instance list copied at the wrong place. |
| t6 | `VICTORY_LATE_WAIT=0` and `=1` | How shader writes land in title memory the CPU reads next frame. |
| t7 | `VICTORY_PLANE_NOW=0` | Depth planes updated before tiled lighting. |
| t8 | `VICTORY_LIST_ALIAS_EXACT=0` | Alias reads within a list. |
Expect t1/t3 costs in fps (ports were perf work); first find the cause, then make it cheap.
Success: player reports no popping at the LOD band while walking/driving 2+ minutes.

### 1.2 Our own evidence (in parallel with 1.1, diag build)
1. Route: walking keys `95-260:W` from the save spot toward the tree line (already shows flicker
   in the player's clips ~10 s in). Add `A`/`D` holds to sweep the camera across trees.
2. `Flicker-AB.ps1 -From <world+~1500> -Count 60 -Set @{VICTORY_CAPTURE_FULL='1'}` (full res).
3. Classify each toggling object in consecutive frames:
   - A. object absent in a whole frame -> draw or cull problem (go 1.3a)
   - B. object present but its dither/fade pattern stuck or inverted -> cross-fade (go 1.3b)
   - C. shape constant, only brightness changes -> lighting/shadow (go 1.3c)
4. Ops diff: `VICTORY_CAPTURE_FRAMES=<n>,<n+1>` writes `frame-<n>-ops.txt` (every draw, its
   pipeline, list, counts). Script: align by pipeline hash + order, list draws whose
   indirect group count/instance count/bound buffers differ between n and n+1, and draws present in
   one only. Name the tree pipelines (mesh/pixel hashes) from the frame where they are visible.
5. For those pipelines: dump their translated shaders (`victory shader-info`), check stage inputs
   (fade constant offsets, instance buffer bindings) and wave size chosen on AMD.

### 1.3 Fixes by class
a) Draw/cull (A):
   - Find the culling compute passes (names via the pipeline log, e.g. *Cull*, *HiZ*, *Instance*,
     *Lod*). Check their outputs are read on the card (port 1 in place or host copy refreshed
     after the write) - with `VICTORY_LATE_WAIT`/copies logs.
   - Occlusion pyramid (HZB): verify it is built from THIS frame's depth (or the title's intended
     previous frame) on the card, not a stale host copy of a depth twin; check depth twin copies
     (`twin copies per frame` in the frame line).
   - Wave size: force `WaveSize(64)` for those compute shaders on AMD as a test (translator
     switch; needs `victory shaders` + `warm --used` with the same settings, ~2.5 min).
b) Cross-fade (B):
   - Find the pixel shader clipping by screen pattern + frame index (look for `discard` fed by
     a 4x4/8x8 pattern and a constant). Trace that constant's source: port 5 in-place CBV vs copied.
     If port 5 is the cause, exclude only those tables from port 5 (by root parameter/size) to keep
     its perf for the rest.
   - Check TAA history: the title's temporal pass must see the previous frame's colour and
     motion vectors; a cleared/stale history makes dithered fades visible.
c) Lighting (C): shadow cascade updates (cached cascades every other frame), the ambient
   stand-in (`VICTORY_AMBIENT_STABLE` variants), probe resolve.
Then: port upstream 9b0157b (release logs why draws are dropped) so the player's runs show it.

---------------------------------------------------------------------------------------------
## Phase 2 - FPS while keeping or raising quality

2.1 Measure v7b on the walking bench (`Bench-AB.ps1`, same keys) at native and 0.75: costs of
    mesh counts off and texture-refresh waits vs v6 (29.1 / 20.5 fast, 23.5 / 16.3 native).
2.2 Fix mesh counts instead of off: in `plan_mesh_alloc` (victory-shader emit/lower.rs), guard
    `emitIndices`/primitive export so no primitive indexes a vertex >= emitted count `v` (or
    clamp `v` to the max index + 1); unit test with a mesh that indexes past `v`. Re-translate,
    re-warm, player confirms no stray triangles, bench the regained GPU time.
2.3 Texture waits: if v7b costs frames, wait only for textures whose pages were written in the
    last N ms (the black sign case), not all refreshes.
2.4 GPU: batch refresh preludes (64 lists/frame, 6-8 ms real at 0.75) into fewer lists; keep
    barriers correct; WARP tests + walking bench.
2.5 CPU "preparing" (18-46 ms): profile refreshes that copy nothing (9,010 of 10,117 earlier),
    card-compare setup (8 ms), descriptor heap sync (680k slots looked at/frame, 9 ms).
2.6 Keep native 1.00 as the quality default; 0.75 + card windows as the fast option; never ship
    a default that halves fps (strict) or skips lighting passes.

## Phase 3 - VRAM / RAM / long sessions
3.1 Player's next 40+ minute run on the best build: per 5-minute 1% lows, free RAM, the
    `the card's memory by kind` lines, pool discard lines, audio stutter notes.
3.2 Attribute write-combined commit growth (~170 MB/min early) and heap growth (diag memory map
    every 30 s: `VICTORY_MEMORY_MAP=6`): list allocators, upload pools, by-address shadows.
3.3 Bound placed-view shapes (buffer sizes; generation-safe reuse) - ~370 MB/40 min.
3.4 Verify the RAM-aware texture rule fires under 2 GB free and doesn't cause re-upload thrash.

## Phase 4 - Quality
4.1 Re-check black glossy surfaces (garbage bag, road patches, wet sand) under v7b; if still black:
    reflection miss path with `VICTORY_PROBE_RAYS=2` - find the reflection resolve pass and what it
    returns on a miss; fall back to the sky/probe term.
4.2 Night/indoor: tune `VICTORY_AMBIENT_ROOM`, skin under bounced light, compare with DF's Series X
    shots; never skip lighting passes.
4.3 UI: map centre up-left / overlapping text: find the UI path reading 1920x1080 defaults
    (+0x5b37a20) and patch it with the output size (resolution.rs site, byte-compared).

## Phase 5 - Stability and housekeeping
5.1 Full test suites serial after every code change; freeze `versions\vN`; launcher per build.
5.2 Update HANDOFF with each result (player verdicts verbatim), push to private only.
5.3 Merge the best settings into one `Play-best.cmd` once the player confirms.

---------------------------------------------------------------------------------------------
## Update after more player screenshots (same evening)

Flicker set is: trees, bushes, grass, trash, FENCES - all alpha-tested (cut-out) geometry, in a
distance band that follows the player = where texture mip levels change.
NEW TOP HYPOTHESIS (test before the switch sweep): texture LOD (derivatives) wrong in translated
pixel shaders for cut-out geometry - helper lanes / whole-quad mode (GCN `s_wqm_b64`, exec masks
before `image_sample`), `discard` killing helper lanes before a derivative, or quad layout on
AMD wave32/wave64 - so alpha is sampled at the wrong mip and the cut-out shape shimmers.
Steps:
1. Find a fence/foliage pixel shader (capture ops in a frame with the fence; mesh/pixel hashes).
2. Read its GFX10 code: `s_wqm`, `image_sample` vs `image_sample_l`/`_b`, `v_cmpx`/`s_andn2 exec`
   before the sample, alpha compare + discard.
3. Check the translator's lowering of WQM/helper lanes and derivatives (victory-shader emit:
   search wqm, helper, ddx/ddy, sample with implicit LOD); WARP test with a quad where one lane is
   discarded before the sample.
4. Quick experiment switch: force explicit LOD from derivatives computed before any discard, or
   mark helper lanes alive for the sample.
Also: shadows - hard polygon shadow edges on the parking lot with a lit rectangle inside, car paint
split by a sharp line: check shadow cascade selection / stale shadow map (diag capture of the shadow
pass, cascade matrices per frame). v7c (`VICTORY_AMBIENT_SHADE=0`) tests black grass/dirt in shadow.
UI (crosshair offset, overlapping menu text, map offset): one cause, layout for another size.
Alt+F4: end the process cleanly when the window closes (after saves finish).

---------------------------------------------------------------------------------------------
## Session 2 status and plan (2026-11-29, after the reset)

Done this session: XAsync completion race fixed (candidate for the frozen-controls lock-up),
Alt+F4 now ends the process (verified live: exit 0.3 s after close), v8 frozen with both.
Long-session RAM fixes confirmed by the player (47-minute run).
Waiting on the player: `Play-v8-native.cmd` (does the garage lock-up still happen?),
`Play-v8-t1-nocbv.cmd` (LOD-band flicker: port 5 constants read in place), `Play-v7c-native.cmd`
(black grass/dirt in shadow: crease shade). t2/t3 are slow diagnostics (ports off: 12.7 fps).

Flicker: poles, cones and signs flicker too (solid, not cut-outs), so LOD cross-fade, not alpha
mips, is now first. If t1 fixes it: exempt only the fade/frame constants' tables from port 5.

Order after the player's verdicts:
1. Lock-up: if v8 still freezes, capture where the title waits (diag, VICTORY_LOG=debug on xasync,
   storage, xgamesave; thread stacks with crashstack.py) at the garage.
2. Flicker per t1 result (then moving captures + ops diff, see Phase 1).
3. Black grass/dirt in shadow per v7c; then shadows (hard polygon edges, lit rectangle inside a
   shadow, car split): shadow cascade selection / stale shadow map.
4. Purple bushes at a distance that fix themselves up close: distant LOD material/texture view
   (format or swizzle of low mips) or the ambient tint; capture one.
5. Interiors flat: VICTORY_AMBIENT_ROOM, bounce from lamps; compare with DF Series X shots.
6. UI: interface lays out for another size (crosshair, overlapping text, map). Not the swap
   chain (DXGI default stretch keeps the centre). Find the UI resolution source in the title.
   Also: stretch squashes 16:9 into a shorter client area by ~5%; offer borderless/fullscreen.
7. FPS dips to 13-14 in dense areas: profile the heavy scene (GPU timing + preparing split).
8. Player requests: checkpoint saves (mission checkpoints are not stored by the title's save;
   needs mission-script work, likely not feasible); cash/wanted key (an existing community
   trainer, oakboat/gta6master, says it supports VIctory 1.0.2.1 - vet it with the player's
   permission before anything is downloaded).

### Session 2 results (player + our runs)
- v8-native: garage lock-up FIXED (XAsync completion race). Keep.
- v7c (`VICTORY_AMBIENT_SHADE=0,0.6`): black grass/dirt in shadow FIXED. Keep in every launcher;
  later: a crease shade that cannot reach black on foliage.
- v8-t1 (port 5 off): flicker unchanged. Ports ruled out (t3 both off = 12.7 fps, diagnostic).
- fps "feels lower": the isolated save moved (mission finished near the garage): ~8,700 draws vs
  ~3,500 before. Walking v8 with texture waits / mesh counts / old workers each reverted: all
  ~19 fps, 1% low ~14: none of those settings is the cost. Re-baseline benches at the new spot.
- FidelityFX (`VICTORY_UPSCALER=7`): at 1440p the title aborts ("FSR4 configuration mismatch:
  maxUpscaleSize must be 1920x1080"); at 1080p it runs but presents black. Not usable as an AA
  comparison or option.
- 1080p own-TAA run (mesh counts off): player saw stray triangles again (near the garage), so mesh
  counts off reduced but may not remove them. Captured frames: the character's hair turned cyan for
  one frame. New save starts in an idle cinematic camera: standing captures need a fixed camera.

### Next flicker hypothesis: GPU-written textures overwritten from title memory
199 "a texture picked by index changed after its upload ... uploaded again" per 47 minutes. If a
texture the GPU renders into (TAA history, material targets) is refreshed from stale title
memory, TAA never converges (thin/cut-out geometry and LOD dither shimmer) and materials flash
(cyan hair). Steps: log the resources those warnings name and whether they are host-written
(render target / UAV); test refusing title-memory refreshes for textures the host has written
since their last upload; find the TAA history resource (temporal pass inputs) and check it is
never refreshed or recreated between frames.

---------------------------------------------------------------------------------------------
## Session 3 (2026-11-28 late): render-target dumps analysed, v10 switch sweep

Findings (our captures, bench save):
- flick-targets (standing, frames 3110/3111): the 280 vs 211 target gap is a CAPTURE ARTIFACT, not
  rendering. `note_target` keys on `presented()+1` while the CPU records frame N+1 before N is
  presented, so N+1's early passes (shadow maps, 2048 cascades, half-res chains: 69 resources) are
  credited to N and de-duplicated out of N+1 (ops: 3110 has 6 lines, 3111 has 67,397). The 210 common
  targets differ only by TAA jitter at edges (albedo diff = edges everywhere), per-frame noise
  textures, and nothing appears/vanishes. Standing = no pop, matching the player.
  Fix for the tool (later): key notes on the frame a list is recorded for, not presented()+1.
- flick-walk-targets (walking, frames 1808-1811 dumped): the walk ran into a parked truck (trees
  hidden) and captures dropped the game to ~8 fps, so no foliage pop was caught. Used it to test
  culling-data lag instead: the half-res depth (1280x720) and the 1024x512 R32F occlusion pyramid in
  frame N both match frame N's depth (corr 0.997-0.998, vs 0.77-0.87 for N-1). Stale HZB/depth
  twins: unlikely.
- Side lead: device methods 0x1c8 / 0x218 (unknown pipeline creation, `device.rs unknown_pipeline`)
  are called ~16k times in 3 minutes and always fail ("the title goes without this pipeline").
  Not yet linked to flicker; 0x218 looks ray-tracing related (rays are off). Worth reversing later.
- "Texture changed after its upload": in the targets run nearly all came in menus/loading
  (1920x1080x4 targets), a handful in the world: not a per-frame cause.

Player sweep ready (v9 + ONE change each, v8 exe, tools\amd-tuning):
  Play-v10-t4-noindirectbatch.cmd  VICTORY_INDIRECT_BATCH=0 + VICTORY_INDIRECT_WINDOW=0
  Play-v10-t5-nocopiesinplace.cmd  VICTORY_COPIES_IN_PLACE=0
  Play-v10-t6-nolatewait.cmd       VICTORY_LATE_WAIT=0 (baseline is stage 3 via the relay: the card
                                   sees title memory rewritten after submission -> per-frame LOD/
                                   instance data of N+1 read by N's draws only while moving) <- try first
  Play-v10-t7-noplanenow.cmd       VICTORY_PLANE_NOW=0
  Play-v10-t8-noaliasexact.cmd     VICTORY_LIST_ALIAS_EXACT=0
If one removes the flicker: narrow it in code (which buffers), keep the fps. If none: fix the dump
tool's frame keying and capture a walk on an open road toward trees in daylight (route without the
truck: A/D sweep while standing at the save spot), then find the pass where a popping object differs.

### v10-t6 result (player, 2026-11-28 ~23:45)
`Play-v10-t6-nolatewait.cmd` (VICTORY_LATE_WAIT=0): flicker SAME. FPS atrocious: trace (70 s
session, world frames only) 5.7 fps avg, every frame > 100 ms, stalls up to 5.5 s. Late-wait stage 3
is ruled out as the flicker cause and must stay on. Next player test: t4 (indirect batch/window off).

### v10-t4 result (player)
`Play-v10-t4-noindirectbatch.cmd` (INDIRECT_BATCH=0 + INDIRECT_WINDOW=0): flicker SAME, fps
atrocious (55 s session: 8.5 fps world avg vs 12.6-16.1 for v7c/v8 in their first 40 s). Ruled out.
To save the player's time, t5 + t7 + t8 are combined in `Play-v10-t9-combo.cmd`: if flicker stays,
all three are out at once; if it goes, split them.

### v10-t9 result (player): t5+t7+t8 combined: flicker SAME (15.4 fps, normal). All cheap switches
### are now ruled out (ports 1/5, strict order, late wait, indirect batch/window, copies in place,
### plane-now, alias-exact, mesh counts, texture waits, pipeline workers).

### FLICKER CLASSIFIED from the player's daytime recording (Recording 2026-11-28 200421.mp4, 30 fps)
Laid out 20 consecutive recording frames (706-725, the player's idea: 5+ frames side by side):
the picture alternates between a FULL state (a near bush on the left, extra trees and leaf
clusters: 708-709, 711-712, 715, 721-722) and a SPARSE state (that whole group missing: the
others). The game ran ~19 fps, so each game frame spans 1-2 recording frames: full and sparse
alternate almost every game frame, in short runs. Class A: whole groups of instances absent for
whole frames (near ones too), NOT dither/fade and NOT lighting. The CPU-side draw lists of
consecutive frames are the same (~4,000 indirect draws on the same ~825 pipelines, ops files), so
the missing set comes from GPU-side data: indirect arguments / instance lists written by culling,
most likely a per-frame DOUBLE-BUFFERED buffer whose one copy is stale/incomplete on the host
(parity pattern). Next: dump targets + the indirect argument buffers for 6 consecutive daytime
frames facing trees; check whether group counts of the foliage pipelines alternate with frame
parity, and which buffer (address) the arguments come from in the "sparse" frames.
Toolkit: scratchpad toggle.py (frames that differ from both neighbours while the neighbours agree).

### Stale driver-crash list
cache\pipelines\warm-bad.txt (110 keys, Nov 27, made while mesh counts were on) makes 3 pipelines
"refused" every frame (21-64 draws/frame: mesh 674e860f/pixel fb93cb23, 321d411b/4e1ca500,
ceac53a1/901ba025). Our walking test with VICTORY_WARM_BAD=0 (v8 exe, mesh counts off): 0 driver
compiler crashes, 24.2 fps avg / 16.5 1% low, bad list unchanged (backup warm-bad.txt.bak-20261128).
Player test: Play-v10-t10-warmbad0.cmd (objects that were never drawn; may not be the flicker).
The other ~200 "dropped without a host pipeline" per frame are ray-tracing builder stages (rays off).

### FLICKER PARKED (player decision, 2026-11-29 ~00:00)
Player asked to stop on flicker and fix the other items. Resume from "FLICKER CLASSIFIED" above:
tool tools\amd-tuning\flicker-toggle.py; t10 (WARM_BAD=0) untested by the player.

## Session 3b (2026-11-29 ~00:30): UI / window / lighting
- UI: player picked the console arrangement (output 4K, render 2/3 = 2560x1440) as the correct UI
  size. New VICTORY_BORDERLESS=1 (lifecycle.rs: title's top-level window WS_POPUP over the primary
  screen; the host.rs make_window variant is for the host's own window). v12 frozen
  (stability-build\versions\v12): Play-v12-4k.cmd (recommended), Play-v12-light.cmd (stand-in light
  steadier: lamp cap 2x, settle 0.8 s, room 0.25). Release walking bench v12-4k: 25.6 / 17.8 fps.
- Diag/Flicker-AB runs stutter by design (full-size captures saved synchronously): never judge fps there.
- Car paint: player refuses ray tracing (halves fps). Next for cars: why reflections give black
  instead of sky on a miss (capture a car scene); car split lines with the shadow work.
- The earlier user map screenshot with the cursor at 1/3: at 1440p/scale 1.0 our capture showed the
  cursor centred; at the default 2/3 with 1440p output it sat at 1/3. Not chased further (v12 uses 4K).
- Player 2026-11-29: v12-4k UI CONFIRMED GOOD. Their v12-4k run (1.2 min of world): 22.3 fps avg,
  10.1 1% low (v8's long run: 20.3 / 6.3): no fps loss from 4K output. v12-light needs a night test.
  New: road marker between dashed lines turns black up close (REMAINING 4c).
- 2026-11-29: player prefers working from screenshots (no automated runs while they play).
  v13 (crease shade floor `least`, ambient.rs) + Play-v13-interiors.cmd. Shadows: sampler filters
  verified; RT shadow masks (rays off) are the leading cause - needs one parking-lot capture.
  Day test data: work\day-data (a COPY of the player's save; the real one is never touched).
