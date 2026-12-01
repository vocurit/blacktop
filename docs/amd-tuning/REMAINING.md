# What is left to fix

SESSION 5 (2026-11-29 ~19:10): tree / foliage / prop flicker FIXED in v20 (player-confirmed).
Best confirmed `Play-v20.cmd`; fastest candidate `Play-v22.cmd` (standing 32.6-34.9 fps vs 29.5-30.4),
player test pending; `Play-v21.cmd` for the black surfaces (small step). Left, in order:
1. Black car panels up close / black road patches / black dirt mounds: v21 (`VICTORY_TEXTURE_LOOK_MS=250`:
   streamed-in textures were found seconds late and their slots were null = black meanwhile;
   `VICTORY_WARM_BAD=0`: stale crash list). Player test pending. Then: event-driven wake on mapping.
2. FPS toward a locked 30: GPU-bound (88-98% busy). Async compute on a host compute queue (biggest),
   preludes (texture re-uploads on the copy queue, twin/alias copies), heaviest translated shaders.
3. Address-0 placed BC texture views ("not mirrored" warnings): meaning unknown.
4. Flat interiors, hard shadows, pink distant terrain (low priority).
Details: HANDOFF "READ FIRST - session 5", NEXT-PLAN top.

NEW (player, 2026-11-29 15:00): tree flicker still visible in play on v19; distant terrain/foliage PINK;
BLACK road patches and BLACK dirt mounds (same family as black car panels: GPU-written BC textures
left null, "not mirrored" x15). See HANDOFF "~15:00".

## CURRENT STATUS (2026-11-29 ~01:30) - read this first
BEST BUILD: `Play-v19.cmd` (v17 + tree-culling LDS fix: flicker from constant to an occasional single-frame drop; residual still open). Before: `Play-v17.cmd` - player confirmed the double car door fixed (by the card windows with port 5 on; the watch is a safety net). 25.6 avg / 16.6 1% low in play.
Best build to play (fps): `tools\amd-tuning\Play-v16-fps.cmd` (30.0 / 25.9 standing; double door returns); door fixed: `Play-v16-door.cmd` (27.2 / 19.6). Previous:
`tools\amd-tuning\Play-v15.cmd` (v15 exe; 4K output / 2560x1440 3D, borderless).

Fixed and confirmed by the player: garage control freeze, Alt+F4, black grass/dirt in shadow,
black sign, long-session memory, big stray triangles near cars, UI size (v12-4k), double car
door (v14: VICTORY_PORT_CBV=0 - port 5 read per-object constants in place, the paint layer of
the door kept its rest transform).

Waiting on the player: v15 reflection cap (v14 never applied it: the reflection denoiser runs
as an INDIRECT dispatch; v15 hooks that path), night lighting (v12-light settings, in v15).

Left, in order:
1. Car paint close up: some cars turn black with white patches up close, fine far away
   (player shots 2026-11-29, white sedan). Lead: the 14 "placed unordered texture view not
   mirrored (writes lost)" BC1/BC7 textures the title compresses on the GPU at run time
   (vehicle paint/dirt maps?) - needs a uint twin + copy into the BC texture. Confirm with an
   F9 capture next to such a car first.
2. Indoor/garage reflections: test v15 (cap k=1.5, tune k).
3. Interiors flat: v13 crease shade + room 0.3 helped a little; bounce light is missing.
4. Shadows: hard edges / lit rectangle / split car: likely RT shadow masks missing; F9 capture.
5. FPS: v14 run 17.5 avg / 6.1 1% low in a busy lot (6,750 draws) vs v13 21.4 / 7.9 in the
   garage (4,500 draws): port 5 off may cost some; measure on the bench (same spot).
6. Road marker black up close; distant bushes too green/purple; cyan hair flash.
7. Flicker (parked): foliage groups vanish for whole frames (see NEXT-PLAN).
8. Remaining stray triangles near the garage (mesh-count translation fix).

---------------------------------------------------------------------------------------------

Best confirmed build: `tools\amd-tuning\Play-v9-native.cmd` (v8 exe). Details and history: NEXT-PLAN.md, HANDOFF.md.

## Confirmed fixed (player-tested)
- Garage control freeze (XAsync completion race) - v8
- Alt+F4 ends the process - v8
- Black grass/dirt in shadow (`VICTORY_AMBIENT_SHADE=0,0.6`) - v7c
- Black road sign (`VICTORY_TEXTURE_NO_WAIT=0`) - v7b
- Long-session memory growth (47-minute run) - earlier builds
- Big one-frame stray triangles near cars (`VICTORY_MESH_COUNTS=0`) - v6-nomc (a workaround; see 2)

## Left to fix, in the planned order

### 1. UI laid out for the wrong size - FIXED in v12-4k (player confirmed 2026-11-29)
2026-11-29: map captures (diag, bench save) in three setups: output 1440p at scale 1.0 (ours),
output 1440p at the default 2/3, output 3840x2160 at 2/3 (console arrangement: renders 2560x1440,
upscales to 4K). The player judged the 4K-output one the correct UI size (the title's UI is laid
out for 4K). v12 = output 3840x2160 + render scale 2/3 (3D still 2560x1440) + new
VICTORY_BORDERLESS=1 (title window frameless over the whole screen: no squash into the work area;
lifecycle.rs `borderless`). Walking bench (release): 25.6 fps avg / 17.8 1% low (the 1440p-output
run earlier: 24.2 / 16.5): no fps cost. Launcher: Play-v12-4k.cmd.
Older notes:
Symptoms: crosshair off-centre, overlapping menu text, map centred up-left.
Known: fits a UI path still laying out for 1920x1080 (the defaults the output patch overwrites
at title+0x5b37a20) while drawing at 2560x1440. Not the swap chain (stretch keeps the centre).
Also: the window's client area squashes 16:9 by ~5%.
Plan: find the title's UI-resolution source, patch it with the output size (resolution.rs,
byte-compared). Offer borderless/fullscreen so the picture isn't squashed.
Quick check for the player: does it happen at 1920x1080 output? (If not, this is confirmed.)

### 2. Remaining stray triangles (near the garage)
Known: mesh counts off removed the big ones; some remain near the garage.
Plan (NEXT-PLAN 2.2): in `plan_mesh_alloc` (victory-shader emit/lower.rs) make sure no triangle
indexes a vertex >= the emitted vertex count (guard or clamp), unit test, re-translate +
`warm --used`, then turn mesh counts back on (also returns GPU time).

### 3. Wrong shadows (notes 2026-11-29)
Checked: console and host sampler descriptions and the translator's immediate samplers keep the
comparison (PCF) filter, so hard edges are not a lost shadow-sampler filter. Leading explanation:
on Series X part of the shadowing is ray-traced shadow masks (docs/fork-ray-tracing.md; five
shadow-mask trace programs do not even translate); with rays off every shadow ray misses, so
those regions fall back to the shadow map (hard polygon edges) or read as lit (lit rectangle
inside a shadow, car split by a sharp line). Needs one capture (shadow passes + shadow-mask
target) of the parking lot to confirm; a cheap fallback would be a soft filter on the mask.
Older plan:
Symptoms: hard polygon shadow edges on the parking lot, a lit rectangle inside a shadow, a car
split by a sharp line.
Plan: diag capture of the shadow passes (cascade maps 2048x2048 / 1024x1024 seen in the dumps):
check cascade selection, a cascade not updated that frame (cached cascades), and depth-plane
twins of the shadow maps.

### 3b. Cars not rendering properly (player screenshots 2026-11-28 20:38-20:39, 21:10)
- Silver sedan (20:38:56, 20:39:22): hood a darker matte grey than the body with a hard edge,
  dark straight bands across the roof; the beige car behind is split along its side by a sharp
  line. Same family as the wrong shadows (item 3): fix together.
- Bugatti (21:10:02): rear body flat matte black (no shine), a stretched blue smear on the rear
  bumper. Glossy paint gets its look from ray-traced reflections; rays are off
  (`VICTORY_PROBE_RAYS=2`, every ray "misses"). A miss should give sky/probe colour, not black, so
  check which pass writes the reflection term and what the composite reads when it is skipped
  (capture a car). Full fix with the title's own RT: `VICTORY_BVH_BUILDER=1` (docs/fork-ray-
  tracing.md: works for rooms, ~40 ms more GPU time a frame, would roughly halve fps).
  The blue smear: check for a stray triangle (item 2) or a texture refreshed late.
- Also in those shots: the minimap is a blank pale panel (no roads/terrain) - add to the UI item.

### 4. Distant bushes: purple, now perhaps too-bright green
Known: `VICTORY_AMBIENT_COLOR` 0.6 -> 0.4 changed purple to (maybe) too green: the ambient
stand-in takes the dusk sky's tint. Close up they are fine.
Plan: capture one at distance; check the distant LOD's material/texture view (low-mip format or
swizzle) vs the ambient tint; tune or fix whichever it is. Needs a player screenshot of the
current look.

### 4b. Night lighting follows what is on screen (player screenshots 2026-11-29 00:2x)
Away from street lamps everything is near-black, and the whole picture brightens/darkens with a
lamp in or out of view. The stand-in light (rays off) estimates bounce light from the screen.
Test launcher Play-v12-light.cmd: VICTORY_AMBIENT_STABLE=2,0.6,0.03 (lamp counts <= 2x the mean,
was 4x), VICTORY_AMBIENT_SETTLE=800,3,1.5 (settles over 0.8 s, was 0.25 s), VICTORY_AMBIENT_ROOM=0.25
(rooms >= 25% of daylight, was 12%). If still view-dependent: VICTORY_AMBIENT=constant:<x> removes
the dependence entirely (flatter); or a night floor in ambient.rs.

### 4c. Road marker between the dashed lines turns black up close (player, 2026-11-29)
A small object on the road between the dashed lane lines (reflector / marker) renders fine far
away and turns solid black when the player gets close (screenshot: black blob on the lane, day).
Same family as the black garbage bag / road patches / back of the sign: probably a close-range
material or LOD whose reflection/texture comes back black. Check with a capture standing next to
one: which pass writes black (texture refresh like the sign, or the reflection miss path).

### 5a. Interiors: v13 test (2026-11-29)
Cars: player says they look fine near and far now; interiors still look "PS3" (flat).
v13 exe: VICTORY_AMBIENT_SHADE gains a third value `least` (crease shade keeps at least that share
of the light: ambient.rs). Play-v13-interiors.cmd = v12-light + SHADE=1,0.6,0.45 (contact/crease
shading back on, cannot reach black, so the black-grass fix should hold) + ROOM=0.3.
Also seen in the garage shots: white glowing car outlines and white speckles on the floor and
jacket bolts (specular/reflection term garbage on edges) - check with the next garage capture.

### 5b. Indoor reflections show the sky (player garage shots, v13, 2026-11-29)
Blue-white patches on the wet garage floor, jacket bolts, brake disc, tyre-rack edges, car paint
edges. Rays off -> every reflection ray misses -> the title shades a miss with the sky. Fix idea:
on a miss use the stand-in's room light (ambient.rs) instead of the sky indoors. Needs one garage
capture to find the reflection resolve pass (player asked to approve the capture).
v13 run: 3.7 min garage/cutscenes, 19.8 fps avg / 7.2 1% low. Crease shade helps a little; the
missing bounce light is the bigger part of the flat look.

#### 5b CONFIRMED by F9 capture (stability-state\captures, frames 2974-2976, garage)
- Target 179 (1280x720 R32_UINT): mask of glossy pixels that ask for reflection rays (car paint,
  chrome, toolbox, wet floor patches) = exactly the blue-white patches.
- Target 0x...5e80 (2560x1440 R11G11B10F, dump index 206): the specular reflection signal, flat
  sky-grey-blue on every masked pixel (all rays miss). Albedo is NOT blue: the floor texture is fine.
- Writers: indirect_diffuse_lighting:CS_ScreenProbes_TemporalResolve_ReflectiveCaustics
  (#34fb51b8a0312e82, UAV s1+192), sr_denoising:CS_SpatialFilter_Std (#63381c3250b287fa, UAV s1+72),
  sr_denoising:CS_SpatialFilter (#ff6fdf23ce0b9048, UAV s1+72); reader
  sr_denoising:CS_TemporalResolve2_Opaque_FrameStatistics (#71883e40620a567a, SRV s1+104).
  (Names via `victory shader-info -v shaders.rpf`, list in scratchpad shader-info.txt.)
- Stand-in check: the ReflectiveCaustics variant also matches the Resolve role name; its s1+176 is
  the R9G9B9E5 diffuse light (correct), s1+192 the reflection buffer (untouched): no bug there.
- Fix plan: a new ambient role on sr_denoising CS_TemporalResolve2_Opaque: before it reads s1+104,
  clamp the reflection buffer to k x the stand-in's diffuse light at that pixel (indoors that is
  dim/warm, outdoors the sky-lit ground stays bright), switch VICTORY_AMBIENT_REFLECT_CAP=k.

#### 5b FIX CANDIDATE v14 (player to test)
ambient.rs Role::Reflect: after sr_denoising CS_SpatialFilter[_Std] (table (1,72), R11G11B10F)
a pass `cap_reflect` limits the reflection signal to k x the stand-in's light around at that
pixel (its 160x90 points, root UAV, no title descriptor needed), tinting toward that light.
VICTORY_REFLECT_CAP=k (off by default). Unit tests (roles + all passes compile) and the whole
victory-gpu lib suite (398) pass. Launcher Play-v14.cmd: k=1.5 + VICTORY_PORT_CBV=0 (door test).

#### 5c CONFIRMED by F9 capture (frames 2488-2490)
Frame 2489: door open on the left AND the closed front-door outer skin (paint + handle, no window
frame/glass) still at the car's side. So only the paint-layer draw of the door uses the rest
transform while trim/frame/glass draws use the animated one. Test launchers (v13 exe):
Play-v13-door-a.cmd (VICTORY_PORT_CBV=0: per-object constants copied, not read in place),
Play-v13-door-b.cmd (ports 1+5 off, slow). If a/b remove it: narrow which tables carry the door
transform; else find the paint draw in frame-2489-ops.txt by its pipeline (vehicle paint shader).

### 5c. Car doors / roofs drawn twice (player, 2026-11-29)
Opening a car door shows the opened door AND a closed door still in place (the player can get
out through it); same for roofs. An extra, un-animated copy of the part is drawn: candidates are
a stale bone/part-transform buffer for one of two draws of the part (body mesh vs the animated
part, or a lower LOD drawn alongside, as in the flicker's GPU-side culling/LOD data), or the
previous frame's instance data kept. Capture standing next to an open door: find the two draws
of the door and what transform each reads.

### Capture key (2026-11-29)
`Play-v13-capture.cmd` (diag build, versions\v13-diag): VICTORY_CAPTURE_KEY=1 - F9 in play saves
the 3 frames after the next one (pictures, ops, every render target) into stability-state\captures.
The player presses it at the double door / sky reflections / flicker. Analyse the middle frame.
Release log of the garage mission (v13): 14 "placed unordered texture view not mirrored (writes
lost)" on BC1/BC7 textures 128-2048 px (formats 71/72/98/99) the title compresses on the GPU at
run time: what it paints there never shows. Candidate for stale/blank runtime textures.

### 5. Interiors look flat
Known: ray-traced lighting is off (`VICTORY_PROBE_RAYS=2`); interiors get the ambient stand-in
plus `VICTORY_AMBIENT_ROOM=0.12`.
Plan: tune the room share and lamp bounce; compare with Digital Foundry's Series X shots.
Limit: true RT bounce light is not available; this is tuning, not a full fix.

### 6. FPS dips to 13-14 in dense areas, and 1% lows
Known: CPU "preparing" 18-46 ms/frame (copies 6-9 ms, copying back 11-14 ms, descriptor heap
sync), GPU 90-99% busy in the city at native. Uncapped 0.75 tops out ~33 fps (CPU-limited).
Plan: profile one dense scene (GPU timing + preparing split); batch refresh preludes (64 lists/
frame) into fewer lists; cut refreshes that copy nothing; descriptor heap sync; re-enable mesh
counts after fix 2; 0.75 scale stays the fast option.
"Slow motion": the title moves at most 1/15 s (1/10 s with MAX_STEP_MS=100) per frame, so below
10 fps it plays slow - fixed only by raising the fps.

### 7. (Parked) Tree/bush/grass/trash/fence/pole/cone flicker
Classified: whole groups of instances missing for whole frames, alternating ~every game frame
(GPU-side culling data, likely a double-buffered buffer stale on one side). All cheap switches
ruled out. Resume from NEXT-PLAN "FLICKER CLASSIFIED". Untested: `Play-v10-t10-warmbad0.cmd`.

### Also seen, not yet looked at
- Character hair flashed cyan for one frame (one capture).
- Black glossy surfaces (garbage bag, road patches, wet sand): may be the same as the black
  sign (fixed); needs a re-check on v9.
- Phone voice / plane voice, phone screen as blue glass, own car's tail light flicker: reported
  on v1, not re-checked since.
