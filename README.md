# Blacktop

![Blacktop gameplay preview showing Lucia beside a concrete wall](docs/images/blacktop-v29.png)

Blacktop is a Windows graphics and performance tuning project based on VIctory. This repository starts with the v29 source snapshot and launcher.

## How to run

### 1. Install the build tools

- Windows 10 or 11 (64-bit), an AVX2-capable CPU, and a Direct3D 12 GPU with Shader Model 6.6 and mesh shader support.
- Git, Rust via `rustup`, and Visual Studio Build Tools with **Desktop development with C++** and a Windows SDK. The checkout pins the Rust toolchain.
- Your own compatible Series X game files. Keep the full game folder outside the repository.

### 2. Build Blacktop

In PowerShell, run these commands from the folder where you want to clone the repository.

```powershell
git clone https://github.com/vocurit/blacktop.git
Set-Location .\blacktop
cargo build --release --locked -p victory
```

### 3. Set up the v29 launcher

Put your game files in `C:\Games\victory\game` with `game_scarlett_master.exe` at the top of that folder. `Play-v29.cmd` uses this path by default.

From the `blacktop` folder, run the following after the build succeeds. This copies the v29 executable to the location the launcher expects and installs the baseline settings if you do not already have a settings file there.

```powershell
$buildDir = '..\stability-build\versions\v29'
$stateDir = '..\stability-state'
New-Item -ItemType Directory -Force -Path $buildDir, $stateDir | Out-Null
Copy-Item .\target\release\victory.exe (Join-Path $buildDir 'victory.exe')

$settings = 'C:\Games\victory\Play-cool_fox-AMD.cmd'
if (-not (Test-Path -LiteralPath $settings)) {
    Copy-Item .\tools\amd-tuning\v29-baseline.cmd $settings
}
```

### 4. Launch

Close any running `victory.exe` before starting Blacktop from PowerShell.

```powershell
.\tools\amd-tuning\Play-v29.cmd
```

The v29 preset uses the Series X profile with a 1440p internal resolution, 4K output, and ray tracing off. Allow time for pipeline warm-up on the first run. Exit with **Alt+F4**. Saves and caches live in `..\stability-state`, and each session writes logs and frame times under `..\stability-state\runs`.

For an alternate game path or the optional FSR and diagnostic modes, see [advanced launch options](#advanced-launch-options).

## v29 on the Radeon RX 7800 XT

Target: Windows 11, Intel Core i7-14700K, Radeon RX 7800 XT, 32 GB RAM; `--console series-x`
profile with **native `2560x1440` (`1.00`) 3D rendering** inside a borderless `3840x2160` UI
output (`VICTORY_OUTPUT=3840x2160`, `VICTORY_RENDER_SCALE=0.6666667`, `VICTORY_BORDERLESS=1`),
keeping full console-faithful geometry/lighting without ray tracing enabled (`VICTORY_PROBE_RAYS=2`).
Stable 30 FPS everywhere remains an active goal, **not a finished result**.

### Build comparisons (`tools\amd-tuning`)

Frozen release executables live in `..\stability-build\versions\N` and write isolated saves,
caches, and frame traces into `..\stability-state` (never touching `C:\Games\victory` saves or
original launchers; expects the game dump at `C:\Games\victory\game\game_scarlett_master.exe`
with a valid `C:\Games\victory\Play-cool_fox-AMD.cmd`). Close any running `victory.exe` first and
quit cleanly with **Alt+F4**. All of them: native `2560x1440` 3D inside a `3840x2160` borderless UI.

| Launcher | What it runs | Measured / status |
|---|---|---|
| `tools\amd-tuning\Play-v29.cmd` | **v29 snapshot:** texture fallback and full-card crash fixes, terrain page-table fix, skips ray-tracing pipeline preparation | Two city walks: 27.94 and 26.69 avg FPS, with 11.92 and 10.90 FPS 1% lows |
| `tools\amd-tuning\Play-v27.cmd` | **BEST (session 7):** v26 + gray instead of black for texture slots the card has no room for | City spot standing `33.2 / 23.5`, city walk `~27 / 11-13`, 15-min soak `27.5 / 15.0` (heavier path); fallback `Play-v24.cmd` if black signs appear |
| `tools\amd-tuning\Play-v26.cmd` | **BEST (session 6):** v22/v25 exe + warm-up before every start + no-wait texture refreshes + earlier RAM discard | City spot standing `33.4 / 24.0` (avg / 1% low), 15-min city soak `31.0 / 15.5`; check for black signs (fallback `Play-v24.cmd`) |
| `tools\amd-tuning\Play-v22.cmd` | **Fastest candidate (`v22`):** v21 + `VICTORY_WC_NO_BACK=1` (GPU writes to write-combined buffers stay on the card) + `VICTORY_CAST_ALIAS` (R32 lighting buffers sampled as R9G9B9E5 with no copies) | Standing bench: `32.6 / 18.6` and `34.9 / 21.9` avg / 1% low (v20: `30.4 / 20.3`, `29.5 / 18.4`); player test pending |
| `tools\amd-tuning\Play-v20.cmd` | **BEST (`v20`):** tree / foliage / prop flicker fixed (player-confirmed), double car door fixed (port 5 + card windows), LDS culling fix, indoor reflection cap, steadier stand-in lighting | Standing bench (uncapped): `30.4 / 20.3` and `29.5 / 18.4` avg / 1% low |
| `tools\amd-tuning\Play-v21.cmd` | **Candidate (same exe as v20):** + `VICTORY_TEXTURE_LOOK_MS=250` (streamed-in textures found within 250 ms instead of seconds: their slots were black meanwhile, the black car panels / road patches lead) + `VICTORY_WARM_BAD=0` (stale driver-crash list no longer hides 13+ pipelines) | Walking A/B: same fps (35.5 / 14.7 vs 34.8 / 15.9); texture waits a little shorter only; needs the player's verdict on black surfaces |
| `tools\amd-tuning\Play-v19.cmd` | v17 + tree-culling LDS fix (most flicker) | Player: `22.8` avg / `9.9` 1% low at `6,693` draws/frame |
| `tools\amd-tuning\Play-v17.cmd` | Double car door fixed (port 5 on + card windows) | Player: `25.6` avg / `16.6` 1% low at `5,002` draws/frame |
| `tools\amd-tuning\Play-v13-capture.cmd` | Diagnostics capture launcher (`v13-diag`, press **F9** to dump 3 frames + render targets to `stability-state\captures`) | Diagnostic capture tool |

### Fixed vs. open issues (ordered)

- **Fixed / confirmed:** tree / foliage / prop flicker (`v20`), double car doors (`v17`), garage XAsync control lock-up (`v8`), clean Alt+F4 exit (`v8`), long-session RAM eviction & aliased barrier ordering, black grass/dirt in shadow, black road sign (`VICTORY_TEXTURE_NO_WAIT=0`), major stray triangles (`VICTORY_MESH_COUNTS=0`), console-proportion 4K UI + borderless (`v12-4k`), DSP convolutions for phone/TV/reverb.
- **Open (order in `docs\amd-tuning\NEXT-PLAN.md`):**
  1. **Black car panels up close, black road patches and dirt mounds:** `v21` candidate (streamed textures were found seconds late and shown black meanwhile).
  2. **FPS toward a locked 30:** the GPU is the limit (88-98% busy). Biggest lever: the title's async compute runs in line with graphics on one host queue; then the layer's preludes (texture re-uploads, twin/alias copies) and the heaviest translated shaders.
  3. Flat interiors, hard shadows, pink distant terrain (low priority).

See [the current handoff](docs/amd-tuning/HANDOFF.md), [the next plan](docs/amd-tuning/NEXT-PLAN.md),
and [the remaining items list](docs/amd-tuning/REMAINING.md).

The upstream description and historical performance figures below refer to
other hardware/runs and are not evidence that this candidate meets that target.

A fork of [VIctory](https://github.com/Marvisak/VIctory), a compatibility layer
that runs an Xbox Series title natively on Windows from files the user supplies.

## The goal

**A stable 30 fps or more without ray tracing, then as high a frame rate and as
low frame times as the PC allows**, on an AMD RX 7900 XTX first and on PCs with
32 GB (later 16 GB) of RAM.

The way there is **porting, not emulating**: patching the title's renderer so it
behaves the way a PC renderer does, rather than having the layer watch and copy
the console's shared memory every frame. Shaders are translated ahead of time
into a versioned store that is kept between builds. Ray tracing stays optional
and off by default. The picture comes after the frame rate: texture pop-in and
lighting that is too bright or too dark when walking indoors are next in line.

**You need your own copy of the game.** This repository distributes the layer's
source code and a gameplay screenshot. It is not affiliated with or endorsed by the game's developer
or publisher.

## Where it stands (2026-11-26)

Tested on one machine only: Windows 11, Intel i9-12900K, 64 GB RAM, Radeon
RX 7900 XTX, ray tracing off.

| | |
|---|---|
| City street, Series S profile, renderer patches 1, 2, 5, 6 and 7 on | about 45 ms a frame (about 22 fps, 44.9 ms in run merge-5) |
| Same, patches 1, 2, 5 and 6 | 45.6 ms, p95 47 ms |
| Same, patches 1, 2 and 5 | 47.3 ms (about 21 fps), p95 49 ms |
| Series X profile, patches 1+2 | about 53 ms (about 19 fps) |
| Same scene before the patches | 57-75 ms (13-17 fps) |
| Shaders the title uses that translate | all of them (25,790 of 25,985; the rest are unused geometry shaders) |
| Memory | about 30 GB of private memory, 10.5 GB of VRAM: **64 GB of RAM recommended** for now |

It started at 280 ms a frame in the same scenes three days earlier. What sets
the frame now is the one thread that submits the title's work to the card
(about 40 ms); the card itself needs about 36 ms and now waits about 7 ms a frame with nothing queued.

### Renderer patches (off by default while they are tested)

| Switch | What it does |
|---|---|
| `VICTORY_PORT_CONSTANTS=1` | The title's 174 MB constants heap is read by the card where the title writes it: no uploads, no fills |
| `VICTORY_PORT_DESCRIPTORS=1` | The title's descriptor-table stores are patched (byte-checked) to report the slots they write, instead of a scan of ~600,000 slots a frame |
| `VICTORY_PORT_CBV=1` | Translated shaders read constant buffers in place as raw bytes (~22,000 fills a frame to none; -4.7 ms) |
| `VICTORY_PORT_GUARD=1` | The write guards' lock is shared by faults and refreshes, with a claim per 64 KiB block; the submission's planning runs beside it (title threads' waits 29 ms to ~2 ms a frame; -2 ms) |
| `VICTORY_PORT_JOURNAL=1` | The heaps' records are asked for at the title's submit, and the journal's notes are split into 64 parts with locks of their own (the submit thread's waits ~5 ms + 1 ms to ~0.3 ms; -1 to -3 ms) |

### Other switches

| Switch | What it does |
|---|---|
| `--console series-s` | The Series S profile: 1080p output, about 5 ms faster, a softer picture |
| `VICTORY_OUTPUT=1920x1080` | The title renders to that output size itself (Series X profile; about 16 ms less card time) |
| `VICTORY_FRAME_INTERVAL_MS=16.667` | Lets the title go above 30 fps (menus and videos reach 60; the game's clock stays right) |
| `VICTORY_AMBIENT_SETTLE` | How fast light settles after walking indoors (on by default, `250,3`; `0` turns it off) |
| `VICTORY_TEXTURE_STORE=1` | Converted textures kept between runs (about 8 ms a frame for now: off) |

What is known to be wrong:

- Trees, signs and far objects flicker in the distance in some places.
- Lighting is too bright or too dark after walking indoors, until the title has
  run for a while; rooms with little direct light are too dark without `-RayTracing`.
- Textures of what just came into view appear late while the title streams.
- The first run of a new build stutters while the driver makes pipelines
  (`victory warm` makes them ahead).
- Recording a frame in the world makes the title's own watchdog end it.

## Advanced launch options

The alternative launcher accepts an explicit game path and uses a separate preset
from `Play-v29.cmd`. Run these commands from the checkout.

```powershell
if (-not (Test-Path .\victory.toml)) {
    Copy-Item .\victory.example.toml .\victory.toml
}
# Edit [paths] in victory.toml for your setup before launching.
cargo build --locked --profile diag -p victory --features diagnostics
.\scripts\play.ps1 -Exe 'D:\Games\YourGame\game_scarlett_master.exe'
```

`scripts\play.ps1 -Safe` leaves out the newest, faster ways; try it first when
something is wrong. `-RayTracing` turns the title's ray-traced indirect light on.

For PC FSR 4.1.2, set `[paths].fidelityfx_dir` in `victory.toml` or
`VICTORY_FIDELITYFX_DIR` to the folder containing AMD's signed
`amd_fidelityfx_upscaler_dx12.dll`. Use the DirectX 12 upscaler in
`Kits/FidelityFX/signedbin`. [AMD FSR SDK 2.4.0](https://github.com/GPUOpen-LibrariesAndSDKs/FidelityFX-SDK/tree/v2.4.0/Kits/FidelityFX/signedbin)

`scripts\play.ps1 -Exe <path> -Fsr4K quality` selects 2560×1440 input for
the retail 1.0.2.1 Series X 4K SDR profile. `balanced` selects 2258×1270
and `performance` selects 1920×1080. All three output 3840×2160. With
`victory run` directly, set `VICTORY_FSR_4K` to the preset name.
The log reports the provider at context creation and the actual input and
output sizes at the first successful temporal dispatch. The title profile
and PC FidelityFX bridge were ported from [DexNom/VIctory](https://github.com/DexNom/VIctory/commit/ab34a8b21477c94da2a6cf07249138e8bc84602e).

On a hybrid-graphics PC, the runtime and offline pipeline checks prefer a
high-performance adapter with Shader Model 6.6. The runtime logs its adapter
name, PCI vendor and device IDs, and dedicated VRAM. Set
`VICTORY_D3D12_ADAPTER` to a zero-based DXGI index or part of the adapter's
name to select it explicitly. With the launcher, pass
`-More @{VICTORY_D3D12_ADAPTER='NVIDIA'}`.

Before the first run, ahead of time (both can be stopped and go on later):

```powershell
target\diag\victory.exe shaders <the shader archives>   # every shader translated, minutes
target\diag\victory.exe warm --used                     # pipelines earlier runs drew with, for a new driver or build
```

Commands, debugging switches and upstream's own description:
[docs/README-fxceless.md](docs/README-fxceless.md). Every `VICTORY_...` switch is
described in a comment where it is read.

## What is different here

In short; the reasons and the measurements are in [docs/findings.md](docs/findings.md).

- **List calls are written down, not carried out, on the title's threads**
  (`VICTORY_THIN`): eight threads of ours translate them.
- **Submissions are prepared by a thread of ours and joined**
  (`VICTORY_ASYNC_SUBMIT`, `VICTORY_JOIN_PARTS`), with what can be spread over
  threads spread: refreshes, compares (AVX2), descriptor records, landings.
- **What shaders wrote comes back beside the write guards**, by the dwords that
  changed, on a thread of its own (`VICTORY_RELAY`, `VICTORY_LAND`).
- **Buffer fills that need bytes still on the card are done on the card**
  (`VICTORY_CARD_STEPS`) instead of waiting for it.
- **The title's writes are caught more cheaply**: one view opened at a fault,
  blocks that rest, places in the title's code that look before they write.
- **Textures go up on a copy queue of their own** and a slot shows one only after
  its upload ran, which also ended a device loss that came every 15 minutes or so.
- **Boats float**: textures that shaders write and the title's CPU reads go back
  to title memory (from fxceless and Geckomacabre, on by default here).
- **Frame record and replay** with per-pass times and shader variants compared
  turn by turn ([docs/replay.md](docs/replay.md)).

## Credits

Blacktop is based on the work of the projects and contributors listed below.

- **[VIctory](https://github.com/Marvisak/VIctory)** by Marvisak and its
  contributors: the loader, the runtime services, the Direct3D 12 back end and
  the shader recompiler.
- **[fxceless/victory-fork](https://github.com/fxceless/victory-fork)**: the fork
  this one started from, and the people whose pull requests it carries.
- **[DexNom/VIctory](https://github.com/DexNom/VIctory)**: ray tracing fixes,
  cube gradients, sparse textures.
- **[Belobug/VIctory-Belobug-AMD](https://github.com/Belobug/VIctory-Belobug-AMD)**:
  the ambient light idea, pipeline workers, and work by romainhedouin.
- **[FQY55kai/ZJOU-VICTORY](https://github.com/FQY55kai/ZJOU-VICTORY)**.
- **[myokex/victory-amd](https://github.com/myokex/victory-amd)**: the guard over
  every view of a page (with Spexivus, joroyt and tightfall), and Joshua Odom's
  reads into title memory.
- **Geckomacabre** and **cxy0072019-sketch**: the texture read-back.
- **[XCL](https://github.com/ivall/xcl)** (GPL-2.0-only) was read for how the same
  title behaves under another layer; no code of it is here.
- This fork's changes were made with [Claude Code](https://claude.com/claude-code).

## License

GPL-3.0-or-later, as VIctory. See [LICENSE](LICENSE) and the exclusions in
[docs/asset-policy.md](docs/asset-policy.md).
