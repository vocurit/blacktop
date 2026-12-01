//! A stand-in for the indirect light the title traces rays for.
//!
//! With the ray-tracing structure builder off (`crate::pipeline::builder_runs`)
//! the title's rays find nothing. Its program that resolves the diffuse light
//! of its screen probes (`CS_ScreenProbes_TemporalResolve_*`) then leaves the
//! sky's light outdoors, nothing indoors (walls are black where no lamp or
//! sun reaches) and, in blocks of the picture's tiles, what the probes'
//! memory held. Right after that program the light is raised to an estimate
//! and bounded by a multiple of it.
//!
//! That a stand-in can be put there, and in which of the program's images,
//! is beloooo's find (VIctory-Belobug-AMD, 06031237, 4f45ab88, cd9f78ce,
//! GPL-3.0-or-later), which puts a constant there, shaded in creases from the
//! scene's depth. The estimate here is worked out from the frame instead, so
//! it follows the hour, the room and its lamps by itself: the light the
//! visible surfaces send out (the title keeps it for its own screen traces:
//! `CS_CacheScreenSpaceRadiance`, the frame before) is averaged in 64x36
//! cells, and every point gets the mean of the cells weighted by the share of
//! its surroundings they cover, as a directional value (first-order harmonics
//! at 160x90 points, taken between them by depth).
//!
//! What it assumes: what is not on screen sends out what is (with a slow
//! mean of the last seconds, so that turning into a dark corner is not black
//! at once). No occlusion but the creases'.
//!
//! `VICTORY_AMBIENT`:
//! - unset or `0`/`off`: the title's own output.
//! - a number: that share of the estimate (1: all of it).
//! - `constant:<level>`: the constant, as beloooo's fork has it.
//!
//! `VICTORY_AMBIENT_SHADE=<strength>,<radius in metres>` sets the creases.
//!
//! The air of a room is lit by the same probes: without rays they hold the
//! sky's light indoors too, a brown veil at sunset. `VICTORY_AMBIENT_AIR`
//! bounds what the air scatters by a multiple of the light around.

use std::sync::{Mutex, OnceLock};

use windows::Win32::Graphics::Direct3D12::*;
use windows::core::s;

use crate::host::{HostList, host};

/// Programs of the title the stand-in follows.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub(crate) enum Role {
    /// Resolves the diffuse light.
    Resolve,
    /// Keeps the light visible surfaces send out.
    Radiance,
    /// Adds the lamps' light to what the air scatters (the last program
    /// that writes that volume before it is summed up along the view).
    Air,
    /// The reflections' denoiser (`sr_denoising:CS_SpatialFilter[_Std]`),
    /// which writes the specular reflection signal. With rays off every
    /// reflection ray misses and is shaded with the sky, so wet floors,
    /// metal and car paint indoors show bright sky; after it, the signal is
    /// capped at `VICTORY_REFLECT_CAP` times the light around that the
    /// stand-in found there.
    Reflect,
}

/// The program's part in this, by its name in the container.
pub(crate) fn role(container: &[u8]) -> Option<Role> {
    let has = |name: &[u8]| container.windows(name.len()).any(|w| w == name);
    if has(b"CS_ScreenProbes_TemporalResolve") {
        Some(Role::Resolve)
    } else if has(b"CS_CacheScreenSpaceRadiance") {
        Some(Role::Radiance)
    } else if has(b"CS_AccumulateLocalLightInscatteringVolume") {
        Some(Role::Air)
    } else if has(b"CS_SpatialFilter_") {
        // (Not `CS_SpatialFilterAlpha`, the light probes' filter.)
        Some(Role::Reflect)
    } else {
        None
    }
}

/// Where the resolve writes the diffuse light (R9G9B9E5 as 32-bit integers)
/// and reads the scene's depth, and where the other writes the light of
/// visible surfaces: root parameter and place in its table, in dwords.
pub(crate) const LIGHT: (u8, u32) = (1, 176);
pub(crate) const DEPTH: (u8, u32) = (0, 464);
pub(crate) const RADIANCE: (u8, u32) = (1, 16);
/// Where the light the air scatters is.
pub(crate) const AIR: (u8, u32) = (1, 32);
/// Where the reflections' denoiser writes the reflection signal
/// (R11G11B10_FLOAT, the output size).
pub(crate) const REFLECT: (u8, u32) = (1, 72);

/// `VICTORY_REFLECT_CAP=<k>` (unset or 0: off): the reflection signal is at
/// most `k` times the light around (see [`Role::Reflect`]).
fn reflect_cap() -> f32 {
    static SET: OnceLock<f32> = OnceLock::new();
    *SET.get_or_init(|| {
        let k = std::env::var("VICTORY_REFLECT_CAP")
            .ok()
            .and_then(|v| v.trim().parse::<f32>().ok())
            .filter(|v| v.is_finite() && *v > 0.0)
            .unwrap_or(0.0);
        if k > 0.0 {
            tracing::info!(k, "reflections capped at k times the light around (VICTORY_REFLECT_CAP)");
        }
        k
    })
}

#[derive(Clone, Copy, PartialEq, Debug)]
enum Set {
    Off,
    Estimate(f32),
    Constant(f32),
}

fn parse(set: &str) -> Set {
    let set = set.trim();
    let number = |t: &str| t.trim().parse::<f32>().ok().filter(|v| v.is_finite() && *v > 0.0);
    match set.strip_prefix("constant:") {
        Some(level) => number(level).map_or(Set::Off, Set::Constant),
        None => number(set).map_or(Set::Off, Set::Estimate),
    }
}

fn set() -> Set {
    static SET: OnceLock<Set> = OnceLock::new();
    *SET.get_or_init(|| parse(&std::env::var("VICTORY_AMBIENT").unwrap_or_default()))
}

/// Whether the stand-in is on: set, and the title's rays find nothing.
pub(crate) fn on() -> bool {
    set() != Set::Off && !crate::pipeline::builder_runs()
}

/// The most the air scatters, as a multiple of the light around
/// (`VICTORY_AMBIENT_AIR=<multiple>`; unset or 0: what the title has).
fn air() -> f32 {
    static SET: OnceLock<f32> = OnceLock::new();
    *SET.get_or_init(|| {
        let set = std::env::var("VICTORY_AMBIENT_AIR").unwrap_or_default();
        set.trim().parse().ok().filter(|v: &f32| v.is_finite() && *v > 0.0).unwrap_or(0.0)
    })
}

/// How much of the estimate's colour is kept, 0 to 1
/// (`VICTORY_AMBIENT_COLOR`; unset: 1, all of it). The estimate takes its tint
/// from what the screen shows, so at sunset a purple sky lit the trees purple;
/// below 1 the light keeps its brightness and direction (the shading) and
/// moves toward grey.
fn colour() -> f32 {
    static SET: OnceLock<f32> = OnceLock::new();
    *SET.get_or_init(|| {
        let set = std::env::var("VICTORY_AMBIENT_COLOR").unwrap_or_default();
        set.trim().parse().ok().filter(|v: &f32| v.is_finite()).map_or(1.0, |v: f32| v.clamp(0.0, 1.0))
    })
}

/// How the slow mean of the light around follows the frames
/// (`VICTORY_AMBIENT_SETTLE=<time constant in ms>[,<jump factor>[,<fresh
/// seconds>]]`; unset: 250,3; 0: 0.04 of the way a frame, as before, which is 25
/// frames: 0.8 s at the console's 30 frames a second, 2-4 s at 7-13). Set,
/// it is the same share of the way a second whatever the frame rate, and a
/// change by more than the jump factor (default 3; 0: none) is taken at
/// once. Fresh seconds (default 0: none): for that long after such a jump
/// the light the title's own resolve left is bounded by the estimate, not
/// four times it, rising back to four times by the end.
#[derive(Clone, Copy)]
struct Settle {
    ms: f32,
    jump: f32,
    fresh: f32,
}

fn settle() -> Option<Settle> {
    static SET: OnceLock<Option<Settle>> = OnceLock::new();
    *SET.get_or_init(|| {
        // Default on (250 ms, jump factor 3: reports/LIGHT-POPIN.md); `0`
        // gives the old 0.04 of the way a frame.
        let set = std::env::var("VICTORY_AMBIENT_SETTLE").unwrap_or_else(|_| "250,3".to_owned());
        let mut parts = set.split(',').map(|p| p.trim().parse::<f32>().ok());
        let ms = parts.next().flatten().filter(|v| v.is_finite() && *v > 0.0)?;
        let jump = parts.next().flatten().filter(|v| v.is_finite() && *v >= 0.0).unwrap_or(3.0);
        let fresh = parts.next().flatten().filter(|v| v.is_finite() && *v >= 0.0).unwrap_or(0.0);
        tracing::info!(
            ms,
            jump,
            fresh,
            "the stand-in's mean of the light around settles by the clock (VICTORY_AMBIENT_SETTLE)"
        );
        Some(Settle { ms, jump, fresh })
    })
}

/// The share of the way the slow mean goes at this frame's keeping
/// ([`Role::Radiance`]; the other passes do not read it).
fn follow(role: Role) -> f32 {
    match settle() {
        Some(settle) if role == Role::Radiance => 1.0 - (-frame_ms(role) / settle.ms).exp(),
        _ => 0.04,
    }
}

/// Milliseconds since the last keeping ([`Role::Radiance`], once a frame);
/// the first, and after a pause of over a second, as a frame of 30. Other
/// roles: the last answer.
fn frame_ms(role: Role) -> f32 {
    use std::sync::atomic::{AtomicU32, AtomicU64, Ordering::Relaxed};
    static LAST: AtomicU64 = AtomicU64::new(0);
    static DT: AtomicU32 = AtomicU32::new(0x4204_0000); // 33.0
    if role != Role::Radiance {
        return f32::from_bits(DT.load(Relaxed));
    }
    // (Asked twice in a keeping: the words and the share.)
    static ASKED: AtomicU64 = AtomicU64::new(0);
    let now = crate::host::now_ms();
    if ASKED.swap(now, Relaxed) == now {
        return f32::from_bits(DT.load(Relaxed));
    }
    let last = LAST.swap(now, Relaxed);
    let dt = match now.saturating_sub(last) {
        0 => 1.0,
        dt if last == 0 || dt > 1000 => 33.0,
        dt => dt as f32,
    };
    DT.store(dt.to_bits(), Relaxed);
    dt
}

/// `VICTORY_AMBIENT_STABLE=<hot>,<steady>,<edge>` (unset: 4,0.6,0.03; `0`:
/// all off, as before): a sample of the light around counts for no more than
/// `hot` times its slow mean (one street lamp in view brightened the whole
/// picture, and turning from it darkened it again); `steady` of the last
/// frame's points is kept where the depth agrees (cells' light flickered as
/// leaves moved); past a depth step of `edge` of the distance a pixel's
/// normal from depth is not trusted (foliage and poles flickered with the
/// camera's jitter).
fn stability() -> [f32; 3] {
    static SET: OnceLock<[f32; 3]> = OnceLock::new();
    *SET.get_or_init(|| parse_stability(&std::env::var("VICTORY_AMBIENT_STABLE").unwrap_or_default()))
}

fn parse_stability(set: &str) -> [f32; 3] {
    let set = set.trim();
    if set == "0" || set.eq_ignore_ascii_case("off") {
        return [0.0; 3];
    }
    let mut out = [4.0, 0.6, 0.03];
    for (to, v) in out.iter_mut().zip(set.split(',')) {
        if let Ok(v) = v.trim().parse::<f32>()
            && v.is_finite()
            && v >= 0.0
        {
            *to = v;
        }
    }
    out[1] = out[1].min(0.95);
    out
}

/// `VICTORY_AMBIENT_ROOM=<share>` (unset: 0.12; 0: off): rooms get at least
/// that share of the light of the day as last seen around (outdoors, it
/// falls over ten minutes), as bounced fill. Indoors at noon read as dark as
/// at night, the estimate following direct light only.
fn room() -> f32 {
    static SET: OnceLock<f32> = OnceLock::new();
    *SET.get_or_init(|| {
        std::env::var("VICTORY_AMBIENT_ROOM")
            .ok()
            .and_then(|v| v.trim().parse::<f32>().ok())
            .filter(|v| v.is_finite() && *v >= 0.0)
            .map_or(0.12, |v| v.min(1.0))
    })
}

/// Strength, radius and least openness of the creases' shade
/// (`VICTORY_AMBIENT_SHADE=<strength>,<radius>,<least>`, unset 1,0.6,0): with
/// `least` above 0 a crease keeps at least that share of the light around,
/// so dense foliage in shadow cannot go black while rooms keep their
/// contact shading.
fn shade() -> [f32; 3] {
    static SET: OnceLock<[f32; 3]> = OnceLock::new();
    *SET.get_or_init(|| {
        let mut shade = [1.0, 0.6, 0.0];
        let set = std::env::var("VICTORY_AMBIENT_SHADE").unwrap_or_default();
        for (to, v) in shade.iter_mut().zip(set.split(',')) {
            if let Ok(v) = v.trim().parse() {
                *to = v;
            }
        }
        shade
    })
}

const SOURCE: &str = r#"
#define RS "RootConstants(num32BitConstants=21, b0), DescriptorTable(SRV(t0)), DescriptorTable(UAV(u0)), UAV(u1), UAV(u2), UAV(u3)"
#define CX 64
#define CY 36
#define CELLS (CX * CY)
#define PX 160
#define PY 90
cbuffer Set : register(b0) {
    float level; float constant; float strength; float radius;
    float near; float tan_y; uint width; uint height;
    float follow; float most; float air; uint probe;
    float jump; float fresh; float dt; float colour;
    // `hot`: a sample counts for at most this multiple of the slow mean (0:
    // the old fixed cap alone); `steady`: share of the last frame's points
    // kept (0: none); `edge`: depth step (share of the distance) past which
    // a pixel's normal from depth is not trusted; `pad`.
    float hot; float steady; float edge; float room;
    // `least`: the creases' shade never takes away more than 1 - least of
    // the light (0: it may reach black).
    float least;
};
Texture2D<float> depth : register(t0);
// Cells: the light they send out (then, at CELLS, the slow mean), from
// CELLS + 1 on where they are.
RWStructuredBuffer<float4> cells : register(u1);
// Three a point: red, green and blue, each a mean and a direction.
RWStructuredBuffer<float4> points : register(u2);
// For the light probe (`crate::lightprobe`): sampled pixels, and the sums of
// what the title's resolve left, what was found and what was written.
RWByteAddressBuffer stats : register(u3);
static const float3 LUMA = float3(0.2126, 0.7152, 0.0722);

// The point seen at a texel, in metres from the eye (x right, y up, z away).
float3 seen(int2 p, float2 size) {
    float d = depth.Load(int3(clamp(p, int2(0, 0), int2(size) - 1), 0));
    float z = min(near / max(d, 1e-7), 1000.0);
    float2 ndc = (float2(p) + 0.5) / size * 2.0 - 1.0;
    return float3(ndc.x * tan_y * size.x / size.y * z, -ndc.y * tan_y * z, z);
}

#ifdef KEEP
RWTexture2D<float3> radiance : register(u0);
[RootSignature(RS)]
[numthreads(8, 4, 1)]
void keep(uint3 at : SV_DispatchThreadID) {
    uint w, h;
    radiance.GetDimensions(w, h);
    float3 sum = 0;
    // A lamp, a lit sign or a glint in view must not light the whole
    // picture: each sample counts for no more than `hot` times the slow mean
    // of the light around (once there is one), as well as the old cap.
    float4 slow = cells[CELLS];
    float cap = 20.0;
    if (hot > 0.0 && slow.a > 0.0) cap = min(cap, max(hot * dot(slow.rgb, LUMA), 1e-4));
    for (uint y = 0; y < 5; y++) for (uint x = 0; x < 5; x++) {
        uint2 p = uint2((float2(at.xy) + (float2(x, y) + 0.5) / 5.0) * float2(w, h) / float2(CX, CY));
        float3 c = max(radiance[p], 0.0);
        c = any(isnan(c)) || any(isinf(c)) ? 0.0 : c;
        // Lamps and glints count, but not for everything.
        sum += c / max(1.0, dot(c, LUMA) / cap);
    }
    cells[at.y * CX + at.x] = float4(sum / 25.0, 1.0);
}
[RootSignature(RS)]
[numthreads(1, 1, 1)]
void mean() {
    float3 sum = 0;
    for (uint i = 0; i < CELLS; i++) sum += cells[i].rgb;
    float4 was = cells[CELLS];
    float3 now = sum / CELLS;
    // (`jump` > 0: a change of more than that factor either way is
    // followed at once, as a new room is.)
    float a = max(dot(now, LUMA), 1e-5), b = max(dot(was.rgb, LUMA), 1e-5);
    bool jumped = jump > 0.0 && max(a / b, b / a) > jump;
    // Its fourth part: seconds since the light around last jumped (from
    // 0.001; 0: nothing kept yet).
    float age = was.a > 0.0 && !jumped ? was.a + dt : 0.001;
    cells[CELLS] = float4(was.a > 0.0 ? lerp(was.rgb, now, jumped ? 1.0 : follow) : now, age);
    // The light of the day as last seen: it rises to the light around at
    // once and falls with a time constant of ten minutes, so a room walked
    // into at noon keeps a share of the day's light as bounced fill
    // (`room`), and at night that share is the night's.
    float4 day = cells[2 * CELLS + 1];
    float fade = exp(-max(dt, 0.0) / 600.0);
    float3 kept = day.a > 0.0 ? day.rgb * fade : now;
    cells[2 * CELLS + 1] = float4(dot(now, LUMA) > dot(kept, LUMA) ? now : kept, 1.0);
}
#endif

#ifdef PLACE
[RootSignature(RS)]
[numthreads(8, 4, 1)]
void place(uint3 at : SV_DispatchThreadID) {
    float2 size = float2(width, height);
    float3 p = seen(int2((float2(at.xy) + 0.5) * size / float2(CX, CY)), size);
    cells[CELLS + 1 + at.y * CX + at.x] = float4(p, p.z * p.z);
}
#endif

#ifdef GATHER
groupshared float4 s_pos[64];
groupshared float3 s_col[64];
[RootSignature(RS)]
[numthreads(8, 8, 1)]
void gather(uint3 at : SV_DispatchThreadID, uint tid : SV_GroupIndex) {
    float2 size = float2(width, height);
    bool valid = at.x < PX && at.y < PY;
    float3 p = valid ? seen(int2((float2(at.xy) + 0.5) * size / float2(PX, PY)), size) : float3(0, 0, 1);
    float r2 = 0.25 + 0.0025 * p.z * p.z;
    float qr2 = 0.25 * r2;
    float whole = 0;
    float3 toward = 0, light = 0, red = 0, green = 0, blue = 0;
    for (uint base = 0; base < CELLS; base += 64) {
        uint idx = base + tid;
        s_pos[tid] = cells[CELLS + 1 + idx];
        s_col[tid] = cells[idx].rgb;
        GroupMemoryBarrierWithGroupSync();
        if (valid) {
            [unroll(8)]
            for (uint j = 0; j < 64; j++) {
                float4 c = s_pos[j];
                float3 L = s_col[j];
                float3 d = c.xyz - p;
                float dd = dot(d, d);
                float w = c.w / (dd + r2);
                float3 dir = d * rsqrt(dd + qr2);
                whole += w;
                toward += w * dir;
                light += w * L;
                red += w * L.r * dir;
                green += w * L.g * dir;
                blue += w * L.b * dir;
            }
        }
        GroupMemoryBarrierWithGroupSync();
    }
    if (!valid) return;
    float inv_whole = rcp(max(whole, 1e-6));
    light *= inv_whole;
    toward *= inv_whole;
    uint at0 = (at.y * PX + at.x) * 3;
    float4 nr = float4(red * inv_whole - light.r * toward, light.r);
    float4 ng = float4(green * inv_whole - light.g * toward, light.g);
    float4 nb = float4(blue * inv_whole - light.b * toward, light.b);
    // Kept from the frame before where the point sees about the same depth
    // and the light around has not just jumped (a new room): leaves and
    // lamps moving in and out of cells no longer flicker the estimate.
    uint dat = PX * PY * 3 + at.y * PX + at.x;
    float was_z = points[dat].x;
    float keep_share = steady;
    if (!(was_z > 0.0) || abs(was_z - p.z) > 0.1 * p.z || cells[CELLS].a < 0.1) keep_share = 0.0;
    float4 or_ = points[at0], og = points[at0 + 1], ob = points[at0 + 2];
    if (any(isnan(or_)) || any(isnan(og)) || any(isnan(ob))) keep_share = 0.0;
    points[at0] = lerp(nr, or_, keep_share);
    points[at0 + 1] = lerp(ng, og, keep_share);
    points[at0 + 2] = lerp(nb, ob, keep_share);
    // Cache grid-point depth so `raise` skips 4 scattered depth loads/pixel.
    points[dat] = float4(p.z, 0.0, 0.0, 0.0);
}
#endif

#ifdef AIR
RWTexture3D<float3> scattered : register(u0);
// No more than a multiple of the light around: of the room as the last
// seconds showed it, and of the surface seen in this direction (towards a
// window the air outside may be as bright as the sky is).
[RootSignature(RS)]
[numthreads(8, 8, 2)]
void clear_air(uint3 at : SV_DispatchThreadID) {
    uint w, h, d;
    scattered.GetDimensions(w, h, d);
    if (at.x >= w || at.y >= h || at.z >= d) return;
    uint2 q = min(uint2((float2(at.xy) + 0.5) / float2(w, h) * float2(PX, PY)), uint2(PX - 1, PY - 1));
    uint at0 = (q.y * PX + q.x) * 3;
    float3 seen_there = float3(points[at0].w, points[at0 + 1].w, points[at0 + 2].w);
    float far = float(at.z) / float(d);
    float cap = air * lerp(dot(cells[CELLS].rgb, LUMA), dot(seen_there, LUMA), far);
    float3 c = scattered[at];
    float has = dot(c, LUMA);
    if (has > cap) scattered[at] = c * (cap / has);
}
#endif

#ifdef CLAMP
// The reflection signal (R11G11B10_FLOAT): where it is brighter than
// `constant` (k) times the light around (the stand-in's point there, times
// `level`), it is scaled down to that and tinted toward the light around.
RWTexture2D<float3> refl : register(u0);
[RootSignature(RS)]
[numthreads(8, 8, 1)]
void cap_reflect(uint3 at : SV_DispatchThreadID) {
    if (at.x >= width || at.y >= height) return;
    float3 r = refl[at.xy];
    float lr = dot(r, LUMA);
    if (!(lr > 0.0)) return;
    int2 q = clamp(int2((float2(at.xy) + 0.5) / float2(width, height) * float2(PX, PY)), int2(0, 0), int2(PX, PY) - 1);
    uint i = (uint(q.y) * PX + uint(q.x)) * 3;
    float3 around = max(float3(points[i].w, points[i + 1].w, points[i + 2].w), 0.0) * level;
    float la = dot(around, LUMA);
    float cap = constant * la + 1e-4;
    if (lr <= cap) return;
    float s = cap / lr;
    float3 tint = la > 1e-6 ? around / la : float3(1.0, 1.0, 1.0);
    refl[at.xy] = lerp(r, tint * lr, 1.0 - s) * s;
}
#endif

#ifdef RAISE
RWTexture2D<uint> light : register(u0);
float3 unpack(uint v) {
    return float3(v & 511, (v >> 9) & 511, (v >> 18) & 511) * exp2(float(v >> 27) - 24.0);
}
uint pack(float3 c) {
    c = clamp(c, 0.0, 65408.0);
    float top = max(c.r, max(c.g, c.b));
    int e = clamp(int(floor(log2(max(top, 1e-9)))) + 16, 0, 31);
    float scale = exp2(float(24 - e));
    if (top * scale >= 511.5) { e = min(e + 1, 31); scale = exp2(float(24 - e)); }
    uint3 m = min(uint3(c * scale + 0.5), 511u);
    return m.r | (m.g << 9) | (m.b << 18) | (uint(e) << 27);
}
[RootSignature(RS)]
[numthreads(8, 8, 1)]
void raise(uint3 at : SV_DispatchThreadID) {
    float2 size = float2(width, height);
    if (at.x >= width || at.y >= height) return;
    int2 p = int2(at.xy);
    float3 c = seen(p, size);
    float3 l = seen(p + int2(-1, 0), size), r = seen(p + int2(1, 0), size);
    float3 u = seen(p + int2(0, -1), size), d = seen(p + int2(0, 1), size);
    float3 dx = abs(l.z - c.z) < abs(r.z - c.z) ? c - l : r - c;
    float3 dy = abs(u.z - c.z) < abs(d.z - c.z) ? c - u : d - c;
    float3 n = normalize(cross(dy, dx) + float3(0, 0, -1e-9));
    if (dot(n, c) > 0.0) n = -n;
    // On a silhouette (leaves, poles, wires: both neighbours on an axis a
    // depth step away) the normal from depth changes with every sub-pixel
    // shift of the camera's jitter and its light flickers: there the
    // surface is taken as facing the eye, its directional part dropped and
    // its creases' shade halved.
    float step_x = min(abs(l.z - c.z), abs(r.z - c.z)) / c.z;
    float step_y = min(abs(u.z - c.z), abs(d.z - c.z)) / c.z;
    float unsure = edge > 0.0 ? saturate((max(step_x, step_y) - edge) / edge) : 0.0;
    n = normalize(lerp(n, -normalize(c), unsure));
    // How open it is (as in beloooo's cd9f78ce).
    float open = 1.0;
    float px = min(radius * size.y / (2.0 * tan_y * c.z), 128.0);
    float noise = frac(52.9829189 * frac(dot(float2(p), float2(0.06711056, 0.00583715))));
    if (strength > 0.0 && px >= 1.5 && c.z < 400.0) {
        // Precomputed unit-circle Vogel spiral offsets: (cos(i*2.399963), sin(i*2.399963)) * sqrt((i+0.5)/12).
        static const float2 SPIRAL[12] = {
            float2( 0.20412415,  0.00000000),
            float2(-0.26073144,  0.23878676),
            float2( 0.03940797, -0.45473108),
            float2( 0.34909353,  0.41206792),
            float2(-0.60546952, -0.09168831),
            float2( 0.56241363, -0.37686116),
            float2(-0.18868860,  0.71145153),
            float2(-0.36943668, -0.69893956),
            float2( 0.80912858,  0.23161800),
            float2(-0.82405609,  0.33555633),
            float2( 0.36941585, -0.85937876),
            float2( 0.33720532,  0.91899353),
        };
        float sum = 0.0;
        const int N = 12;
        float inv_r2 = rcp(radius * radius);
        float sb, cb;
        sincos(noise * 6.2831853, sb, cb);
        float bias = 0.004 * c.z + 0.005;
        [unroll]
        for (int i = 0; i < N; i++) {
            float2 s = SPIRAL[i];
            float2 o = float2(s.x * cb - s.y * sb, s.x * sb + s.y * cb) * px;
            float3 v = seen(p + int2(round(o)), size) - c;
            float vv = dot(v, v);
            float over = dot(v, n) - bias;
            sum += max(over, 0.0) * rsqrt(vv + 1e-6) * saturate(1.0 - vv * inv_r2);
        }
        open = saturate(1.0 - strength * (1.0 - 0.5 * unsure) * (2.0 / N) * sum);
        open = max(open, least);
    }
    float3 found;
    if (constant > 0.0) {
        found = float3(1.0, 0.98, 0.94) * constant * open;
        light[p] = pack(found);
        return;
    }
    // Between the four points around, those at its own depth first; which
    // four is dithered a little.
    float2 g = (float2(p) + 0.5) / size * float2(PX, PY) - 0.5 + (noise - 0.5) * 0.5;
    int2 g0 = int2(floor(g));
    float2 f = g - float2(g0);
    float4 sr = 0, sg = 0, sb = 0;
    float sum = 0;
    [unroll]
    for (int k = 0; k < 4; k++) {
        int2 q = clamp(g0 + int2(k & 1, k >> 1), int2(0, 0), int2(PX, PY) - 1);
        uint qidx = uint(q.y) * PX + uint(q.x);
        float z = points[PX * PY * 3 + qidx].x;
        float2 b = float2(k & 1 ? f.x : 1 - f.x, k >> 1 ? f.y : 1 - f.y);
        float w = (b.x * b.y + 1e-3) / (0.02 + abs(z - c.z) / c.z);
        uint at0 = qidx * 3;
        sr += w * points[at0];
        sg += w * points[at0 + 1];
        sb += w * points[at0 + 2];
        sum += w;
    }
    float3 all = float3(sr.w, sg.w, sb.w) / sum;
    found = all + 1.2 * (1.0 - unsure) * float3(dot(sr.xyz, n), dot(sg.xyz, n), dot(sb.xyz, n)) / sum;
    found = clamp(found, 0.2 * all, 2.5 * all);
    found = lerp(found, cells[CELLS].rgb, 0.2) * level * open;
    // Break the indoor dark-wall-to-black feedback loop when looking away from
    // windows/lamps while preserving crease occlusion and outdoor lighting.
    found = max(found, float3(1.0, 0.98, 0.94) * (0.025 * level * open));
    // Rooms lit by bounced daylight: at least `room` of the day's light as
    // last seen outdoors (`VICTORY_AMBIENT_ROOM`), warm-grey, shaded in
    // creases. The estimate follows direct light only, so a room at noon
    // read as dark as the same room at night.
    if (room > 0.0) {
        float4 day = cells[2 * CELLS + 1];
        float lit = day.a > 0.0 ? dot(day.rgb, LUMA) : 0.0;
        found = max(found, float3(1.0, 0.97, 0.92) * (room * lit * level * open));
    }
    float3 was = unpack(light[p]);
    // Filter magenta garbage probes left by uninitialized/corrupted memory on AMD.
    if (was.g < 0.5 * min(was.r, was.b) && max(was.r, was.b) > 0.02) was = 0.0;
    float left = dot(was, LUMA);
    // What the program left counts as far as it can be true: the sky's light
    // outdoors, not the blocks of other memory.
    // For `fresh` seconds after the light around jumped (a new room) the
    // title's leftover counts for no more than the estimate, then up to
    // `most` times it again: its history holds the place before.
    float bound = fresh > 0.0 ? lerp(1.0, most, saturate(cells[CELLS].a / fresh)) : most;
    float top = max(dot(found, LUMA) * bound, 1e-6);
    float has = dot(was, LUMA);
    was *= min(1.0, top / max(has, 1e-6));
    float3 written = max(was, found);
    // Of the tint, `colour` (VICTORY_AMBIENT_COLOR): the brightness, and so
    // the shading, stays; a purple sky no longer turns the trees purple.
    float y = dot(written, LUMA);
    written = lerp(float3(y, y, y), written, colour);
    light[p] = pack(written);
    if (probe != 0 && (at.x & 15) == 0 && (at.y & 15) == 0) {
        uint ignored;
        stats.InterlockedAdd(0, 1, ignored);
        stats.InterlockedAdd(4, uint(min(left, 1000.0) * 256.0), ignored);
        stats.InterlockedAdd(8, uint(min(dot(found, LUMA), 1000.0) * 256.0), ignored);
        stats.InterlockedAdd(12, uint(min(dot(written, LUMA), 1000.0) * 256.0), ignored);
    }
}
#endif
"#;

/// Bytes of the cells' buffer and of the points'.
const CELLS: u64 = 64 * 36;
/// The cells, the slow mean, the cells' places, and the day's light.
const CELL_BYTES: u64 = (2 * CELLS + 2) * 16;
/// 3 SH float4s + 1 cached depth float4 per 160x90 grid point.
const POINT_BYTES: u64 = 160 * 90 * 64;
/// Where the slow mean is among the cells (float4s).
pub(crate) const CELLS_AT: u32 = CELLS as u32;

struct Pass {
    root: ID3D12RootSignature,
    keep: ID3D12PipelineState,
    mean: ID3D12PipelineState,
    place: ID3D12PipelineState,
    gather: ID3D12PipelineState,
    raise: ID3D12PipelineState,
    air: ID3D12PipelineState,
    cap: ID3D12PipelineState,
    cells: ID3D12Resource,
    points: ID3D12Resource,
    stats: ID3D12Resource,
}
// SAFETY: D3D12 objects are free-threaded.
unsafe impl Send for Pass {}
// SAFETY: as above.
unsafe impl Sync for Pass {}

fn make(device: &ID3D12Device, buffer: impl Fn(u64) -> Option<ID3D12Resource>) -> windows::core::Result<Pass> {
    let mut root: Option<ID3D12RootSignature> = None;
    let mut pipeline = |part: &str, entry| -> windows::core::Result<ID3D12PipelineState> {
        let code = crate::host::compile(&format!("#define {part}\n{SOURCE}"), entry, s!("cs_5_1"))?;
        // SAFETY: the root signature is inside the shader; plain creations.
        unsafe {
            if root.is_none() {
                root = Some(device.CreateRootSignature(0, &code)?);
            }
            let desc = D3D12_COMPUTE_PIPELINE_STATE_DESC {
                pRootSignature: std::mem::transmute_copy(&root),
                CS: D3D12_SHADER_BYTECODE { pShaderBytecode: code.as_ptr().cast(), BytecodeLength: code.len() },
                ..Default::default()
            };
            device.CreateComputePipelineState(&desc)
        }
    };
    let keep = pipeline("KEEP", s!("keep"))?;
    let mean = pipeline("KEEP", s!("mean"))?;
    let place = pipeline("PLACE", s!("place"))?;
    let gather = pipeline("GATHER", s!("gather"))?;
    let raise = pipeline("RAISE", s!("raise"))?;
    let air = pipeline("AIR", s!("clear_air"))?;
    let cap = pipeline("CLAMP", s!("cap_reflect"))?;
    let made = |bytes| buffer(bytes).ok_or_else(windows::core::Error::empty);
    Ok(Pass {
        root: root.ok_or_else(windows::core::Error::empty)?,
        keep,
        mean,
        place,
        gather,
        raise,
        air,
        cap,
        cells: made(CELL_BYTES)?,
        points: made(POINT_BYTES)?,
        stats: made(256)?,
    })
}

fn pass() -> Option<&'static Pass> {
    static PASS: OnceLock<Option<Pass>> = OnceLock::new();
    PASS.get_or_init(|| {
        let host = host()?;
        make(&host.device, |bytes| host.uav_buffer(bytes))
            .inspect_err(|e| tracing::warn!(error = %e, "no stand-in for the indirect light"))
            .ok()
    })
    .as_ref()
}

/// The probe's sums and the cells (with the slow mean), once the passes are
/// made and the stand-in is on.
pub(crate) fn probe_buffers() -> Option<(ID3D12Resource, ID3D12Resource)> {
    if !on() {
        return None;
    }
    pass().map(|p| (p.stats.clone(), p.cells.clone()))
}

fn uav_barrier(list: &ID3D12GraphicsCommandList, res: Option<&ID3D12Resource>) {
    let mut barrier = D3D12_RESOURCE_BARRIER {
        Type: D3D12_RESOURCE_BARRIER_TYPE_UAV,
        Flags: D3D12_RESOURCE_BARRIER_FLAG_NONE,
        Anonymous: D3D12_RESOURCE_BARRIER_0 {
            UAV: std::mem::ManuallyDrop::new(D3D12_RESOURCE_UAV_BARRIER {
                pResource: std::mem::ManuallyDrop::new(res.cloned()),
            }),
        },
    };
    // SAFETY: an open list; `res` (if any) is kept alive by the caller/list.
    unsafe { list.ResourceBarrier(std::slice::from_ref(&barrier)) };
    if res.is_some() {
        // SAFETY: `Type == UAV`, `pResource` holds our cloned COM ref.
        unsafe { std::mem::ManuallyDrop::drop(&mut (*barrier.Anonymous.UAV).pResource) };
    }
}

/// Whether the light of a frame has been kept: the estimate has something
/// to begin with.
static KEPT: std::sync::atomic::AtomicBool = std::sync::atomic::AtomicBool::new(false);

/// What the passes read and write, as views in the heap the list has set.
pub(crate) struct Views {
    /// The image the title's program just wrote.
    pub(crate) image: D3D12_GPU_DESCRIPTOR_HANDLE,
    /// The scene's depth, for [`Role::Resolve`].
    pub(crate) depth: D3D12_GPU_DESCRIPTOR_HANDLE,
    /// The size of the image, and how many slices it has.
    pub(crate) size: [u32; 2],
    pub(crate) slices: u32,
}

/// After the title's program of that role, in `list` with the program's view
/// heap set. Replaces the list's compute root signature and pipeline; false
/// if it recorded nothing.
pub(crate) fn after(list: &HostList, role: Role, views: &Views) -> bool {
    use std::sync::atomic::Ordering;
    let Some(pass) = pass() else {
        return false;
    };
    let (level, constant) = match set() {
        Set::Off => return false,
        Set::Estimate(level) => (level, 0.0f32),
        Set::Constant(level) => (0.0, level),
    };
    if role != Role::Radiance && constant == 0.0 && !KEPT.load(Ordering::Relaxed) {
        return false;
    }
    if role == Role::Air && (constant > 0.0 || air() == 0.0) {
        return false;
    }
    // The light around comes from the points the resolve gathered (the
    // estimate, not a constant level).
    if role == Role::Reflect && (constant > 0.0 || reflect_cap() == 0.0) {
        return false;
    }
    static SAID: Mutex<u32> = Mutex::new(0);
    {
        let mut said = SAID.lock().unwrap_or_else(|e| e.into_inner());
        if *said < 4 {
            *said += 1;
            tracing::info!(?role, size = ?views.size, level, constant, "a stand-in for the indirect light");
        }
    }
    list.keep(&pass.cells);
    list.keep(&pass.points);
    list.keep(&pass.stats);
    let [strength, radius, least] = shade();
    let floats = [level, constant, strength, radius, 0.1, 0.45];
    let mut words = [0u32; 21];
    for (to, v) in words.iter_mut().zip(floats) {
        *to = v.to_bits();
    }
    words[6] = views.size[0];
    words[7] = views.size[1];
    words[8] = follow(role).to_bits();
    words[9] = 4.0f32.to_bits();
    words[10] = air().to_bits();
    words[11] = u32::from(crate::lightprobe::on());
    words[12] = settle().map_or(0.0, |s| s.jump).to_bits();
    words[13] = settle().map_or(0.0, |s| s.fresh).to_bits();
    words[14] = (frame_ms(role) / 1000.0).to_bits();
    words[15] = colour().to_bits();
    let [hot, steady, edge] = stability();
    words[16] = hot.to_bits();
    words[17] = steady.to_bits();
    words[18] = edge.to_bits();
    words[19] = room().to_bits();
    if role == Role::Reflect {
        words[1] = reflect_cap().to_bits();
    }
    words[20] = least.clamp(0.0, 1.0).to_bits();
    let l = &list.list;
    // SAFETY: an open list with the heap of the views set; the title's
    // program has just used both views, so their textures are in the states
    // these views need; buffers the list keeps.
    unsafe {
        uav_barrier(l, None);
        l.SetComputeRootSignature(&pass.root);
        l.SetComputeRoot32BitConstants(0, 21, words.as_ptr().cast(), 0);
        // Only the resolve reads depth. The radiance and air roles have
        // only an image UAV there, which is not a valid descriptor for this
        // SRV range even when their shaders leave it unused (upstream
        // 3ba9541).
        if role == Role::Resolve {
            l.SetComputeRootDescriptorTable(1, views.depth);
        }
        l.SetComputeRootDescriptorTable(2, views.image);
        l.SetComputeRootUnorderedAccessView(3, pass.cells.GetGPUVirtualAddress());
        l.SetComputeRootUnorderedAccessView(4, pass.points.GetGPUVirtualAddress());
        l.SetComputeRootUnorderedAccessView(5, pass.stats.GetGPUVirtualAddress());
        let run = |pso: &ID3D12PipelineState, x, y, z, barrier_res: Option<&ID3D12Resource>| {
            l.SetPipelineState(pso);
            l.Dispatch(x, y, z);
            uav_barrier(l, barrier_res);
        };
        match role {
            Role::Radiance => {
                run(&pass.keep, 8, 9, 1, Some(&pass.cells));
                run(&pass.mean, 1, 1, 1, Some(&pass.cells));
                KEPT.store(true, Ordering::Relaxed);
            }
            Role::Air => run(&pass.air, views.size[0].div_ceil(8), views.size[1].div_ceil(8), views.slices.div_ceil(2), None),
            Role::Reflect => run(&pass.cap, views.size[0].div_ceil(8), views.size[1].div_ceil(8), 1, None),
            Role::Resolve => {
                if constant == 0.0 {
                    run(&pass.place, 8, 9, 1, Some(&pass.cells));
                    run(&pass.gather, 20, 12, 1, Some(&pass.points));
                }
                run(&pass.raise, views.size[0].div_ceil(8), views.size[1].div_ceil(8), 1, None);
            }
        }
    }
    true
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn settings() {
        assert_eq!(parse(""), Set::Off);
        assert_eq!(parse("off"), Set::Off);
        assert_eq!(parse("0"), Set::Off);
        assert_eq!(parse("0.8"), Set::Estimate(0.8));
        assert_eq!(parse("constant:0.3"), Set::Constant(0.3));
        assert_eq!(parse("constant:nan"), Set::Off);
    }

    #[test]
    fn stability_settings() {
        assert_eq!(parse_stability(""), [4.0, 0.6, 0.03]);
        assert_eq!(parse_stability("0"), [0.0; 3]);
        assert_eq!(parse_stability("off"), [0.0; 3]);
        assert_eq!(parse_stability("6,0.99"), [6.0, 0.95, 0.03]);
        assert_eq!(parse_stability("2,-1,0.05"), [2.0, 0.6, 0.05]);
    }

    #[test]
    fn roles_by_name() {
        assert_eq!(role(b"..CS_ScreenProbes_TemporalResolve_a911b49c_Wrapped.."), Some(Role::Resolve));
        assert_eq!(role(b"..CS_CacheScreenSpaceRadiance_eed2fc35.."), Some(Role::Radiance));
        assert_eq!(role(b"CS_AccumulateLocalLightInscatteringVolume_7e2f5eef"), Some(Role::Air));
        assert_eq!(role(b"..CS_SpatialFilter_Std_be0b86ce_Wrapped.."), Some(Role::Reflect));
        assert_eq!(role(b"..CS_SpatialFilter_be0b86ce_Wrapped.."), Some(Role::Reflect));
        assert_eq!(role(b"..CS_SpatialFilterAlpha_08e7839f_Wrapped.."), None);
        assert_eq!(role(b"CS_TemporalResolve"), None);
    }

    /// The passes compile with the system's compiler and the host takes them.
    #[test]
    fn the_passes_build() {
        let Some(host) = host() else {
            return;
        };
        make(&host.device, |bytes| host.uav_buffer(bytes)).expect("the passes");
    }
}
