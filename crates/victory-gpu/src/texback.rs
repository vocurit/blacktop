//! Textures shaders write that the title's own code then reads on the CPU.
//! On the console the CPU and the GPU share memory, so what a compute pass
//! stores into a texture is in title memory for the CPU to read. Here it stays
//! in the texture's host copy. The title's ocean is one: its wave passes write
//! a 256x256 height map (R32_FLOAT) and a displacement map (R32G32_FLOAT), and
//! its CPU code samples both, which is what boats float on; it read memory
//! nothing had written (run rw1, `VICTORY_READ_WATCH=1`: about 30 places in
//! the title read those two kinds), and boats sank.
//!
//! For textures of the kinds in `VICTORY_TEXTURE_BACK` (comma-separated
//! `<width>x<height>f<format>`; unset or `1`: the four water formats found by
//! the upstream trace; `0`: none), a list in which shaders write one copies it
//! into a read-back buffer of ours when it closes, and once the list has run
//! the texels are tiled into the texture's title memory in the console's
//! layout, as the console's GPU would have left them.
//!
//! shortcut: by kind, not by texture: textures of those kinds the title never
//! reads are copied back too (about a megabyte per such list). The copy shows
//! what the list's last write left; a title read in between sees the frame
//! before, as it would before the console's GPU has run.

use std::cell::RefCell;
use std::collections::HashSet;
use std::sync::atomic::{AtomicBool, AtomicU64, Ordering};
use std::sync::{Arc, Mutex, OnceLock, RwLock, Weak};

use windows::Win32::Graphics::Direct3D12::*;

use crate::object::This;

/// Pool of reusable D3D12 readback buffers (`texback::record` otherwise creates
/// and destroys ~320 committed readback buffers/sec).
struct SpareReadbacks {
    buffers: Vec<(u64, ID3D12Resource)>,
    bytes: u64,
}
// SAFETY: D3D12 resources are free-threaded; entries are only returned after
// GPU completion (on `Back::drop` during `HostList::reset`).
unsafe impl Send for SpareReadbacks {}

static SPARE_READBACK: Mutex<SpareReadbacks> = Mutex::new(SpareReadbacks {
    buffers: Vec::new(),
    bytes: 0,
});
const SPARE_READBACK_CAP: u64 = 32 << 20;
const SPARE_READBACK_MAX_ITEM: u64 = 4 << 20;

fn take_readback_buffer(host: &crate::host::Host, size: u64) -> Option<ID3D12Resource> {
    let size = size.max(1);
    if size <= SPARE_READBACK_MAX_ITEM {
        let mut pool = SPARE_READBACK.lock().unwrap_or_else(|e| e.into_inner());
        if let Some(i) = pool.buffers.iter().rposition(|(s, _)| *s == size) {
            let (s, buf) = pool.buffers.swap_remove(i);
            pool.bytes = pool.bytes.saturating_sub(s);
            return Some(buf);
        }
    }
    host.read_back_buffer(size)
}

fn give_readback_buffer(size: u64, buffer: ID3D12Resource) {
    if size == 0 || size > SPARE_READBACK_MAX_ITEM {
        return;
    }
    let mut pool = SPARE_READBACK.lock().unwrap_or_else(|e| e.into_inner());
    if pool.bytes.saturating_add(size) <= SPARE_READBACK_CAP {
        pool.bytes += size;
        pool.buffers.push((size, buffer));
    }
}

/// The kinds copied back: (width, height, format).
fn kinds() -> &'static [(u64, u32, u32)] {
    static KINDS: OnceLock<Vec<(u64, u32, u32)>> = OnceLock::new();
    KINDS.get_or_init(|| {
        const DEFAULT: &str = "256x256f41,256x256f16,64x64f16,128x128f36";
        let list = match std::env::var("VICTORY_TEXTURE_BACK").as_deref() {
            Ok("1") | Err(_) => DEFAULT.to_owned(),
            Ok(spec) => spec.to_owned(),
        };
        let kinds: Vec<(u64, u32, u32)> = list
            .split(',')
            .filter_map(|k| {
                let (size, format) = k.trim().split_once('f')?;
                let (w, h) = size.split_once('x')?;
                Some((w.parse().ok()?, h.parse().ok()?, format.parse().ok()?))
            })
            .collect();
        if !kinds.is_empty() {
            tracing::info!(?kinds, "textures of these kinds that shaders write are copied back into title memory (VICTORY_TEXTURE_BACK)");
        }
        kinds
    })
}

/// Whether title texture `resource` is of a kind copied back.
pub(crate) fn wanted(resource: This) -> bool {
    let kinds = kinds();
    !kinds.is_empty()
        && crate::resource::texture_kind(resource).is_some_and(|k| kinds.contains(&k))
}

/// An outstanding write to a specific allocation. Mapping and resource
/// changes invalidate only the writes that could touch the replaced memory.
struct Ticket {
    owner: usize,
    at: usize,
    end: usize,
    valid: AtomicBool,
}

static TICKETS: RwLock<Vec<Weak<Ticket>>> = RwLock::new(Vec::new());
static TRACKING: AtomicBool = AtomicBool::new(false);

fn track(owner: usize, at: usize, end: usize) -> Arc<Ticket> {
    let ticket = Arc::new(Ticket { owner, at, end, valid: AtomicBool::new(true) });
    let mut tickets = TICKETS.write().unwrap_or_else(|e| e.into_inner());
    tickets.retain(|weak| weak.strong_count() != 0);
    tickets.push(Arc::downgrade(&ticket));
    TRACKING.store(true, Ordering::Relaxed);
    ticket
}

fn invalidate(matches: impl Fn(&Ticket) -> bool) {
    if !TRACKING.load(Ordering::Relaxed) {
        return;
    }
    TICKETS.write().unwrap_or_else(|e| e.into_inner()).retain(|weak| {
        let Some(ticket) = weak.upgrade() else { return false };
        if matches(&ticket) {
            ticket.valid.store(false, Ordering::Release);
        }
        true
    });
}

pub(crate) fn released(owner: usize) {
    invalidate(|ticket| ticket.owner == owner);
}

pub(crate) fn replaced(at: usize) {
    invalidate(|ticket| ticket.at == at);
}

pub(crate) fn remapped(at: usize, len: usize) {
    let end = at.saturating_add(len);
    invalidate(|ticket| at < ticket.end && ticket.at < end);
}

pub(crate) struct Target {
    pub(crate) copy: Arc<crate::resource::HostTexture>,
    layout: victory_formats::texture::Layout,
    ticket: Arc<Ticket>,
}

impl Target {
    pub(crate) fn new(resource: This) -> Option<Self> {
        // Keep the host copy independently of the title's resource lifetime.
        let copy = crate::resource::host_copy(resource)?;
        let _mapping = crate::watch::title_memory_reading();
        let (layout, at, size) = crate::resource::title_texture(resource)?;
        let end = at.checked_add(size).filter(|&end| at != 0 && end > at)?;
        let ticket = track(resource as usize, at, end);
        Some(Self { copy, layout, ticket })
    }

    pub(crate) fn owner(&self) -> usize { self.ticket.owner }
}

/// The readback resources and the allocation the pixels belong to.
pub(crate) struct Back {
    buffer: Option<ID3D12Resource>,
    buffer_size: u64,
    footprints: Vec<D3D12_PLACED_SUBRESOURCE_FOOTPRINT>,
    rows: Vec<u32>,
    mips: u32,
    layout: victory_formats::texture::Layout,
    ticket: Arc<Ticket>,
}

// SAFETY: `Back` holds an immutable D3D12 readback buffer whose GPU copy has
// already finished before `land` / `land_batch` runs; `Map`/`Unmap` on distinct
// D3D12 resources is free-threaded.
unsafe impl Send for Back {}
unsafe impl Sync for Back {}

impl Drop for Back {
    fn drop(&mut self) {
        if let Some(buf) = self.buffer.take() {
            give_readback_buffer(self.buffer_size, buf);
        }
    }
}

impl Back {
    pub(crate) fn range(&self) -> (usize, usize) {
        (self.ticket.at, self.ticket.end)
    }
}

/// Records a host copy from a texture already in COPY_SOURCE.
pub(crate) fn record(list: &ID3D12GraphicsCommandList, target: Target) -> Option<Back> {
    if !target.ticket.valid.load(Ordering::Acquire) {
        return None;
    }
    let host = crate::host::host()?;
    let texture = &target.copy.texture;
    // SAFETY: a live texture kept through the command list's state tracking.
    let desc = unsafe { texture.GetDesc() };
    let mips = u32::from(desc.MipLevels.max(1));
    let subresources = mips * u32::from(desc.DepthOrArraySize.max(1));
    let n = subresources as usize;
    let mut footprints = vec![D3D12_PLACED_SUBRESOURCE_FOOTPRINT::default(); n];
    let mut rows = vec![0u32; n];
    let mut total = 0u64;
    // SAFETY: out arrays of `n` entries.
    unsafe {
        host.device.GetCopyableFootprints(
            &desc,
            0,
            subresources,
            0,
            Some(footprints.as_mut_ptr()),
            Some(rows.as_mut_ptr()),
            None,
            Some(&mut total),
        )
    };
    // The last footprint's advertised extent can omit row-end padding.
    // The tiler reads a pitched slice, so the mapped buffer must include it.
    for (footprint, &rows) in footprints.iter().zip(&rows) {
        let format = footprint.Footprint;
        let pitched = u64::from(format.RowPitch)
            .checked_mul(u64::from(rows))?
            .checked_mul(u64::from(format.Depth))?;
        total = total.max(footprint.Offset.checked_add(pitched)?);
    }
    let buffer = take_readback_buffer(host, total)?;
    for (i, footprint) in footprints.iter().enumerate() {
        let to = D3D12_TEXTURE_COPY_LOCATION {
            // SAFETY: a borrowed pointer the location never releases.
            pResource: unsafe { std::mem::transmute_copy(&buffer) },
            Type: D3D12_TEXTURE_COPY_TYPE_PLACED_FOOTPRINT,
            Anonymous: D3D12_TEXTURE_COPY_LOCATION_0 { PlacedFootprint: *footprint },
        };
        let from = D3D12_TEXTURE_COPY_LOCATION {
            // SAFETY: as above.
            pResource: unsafe { std::mem::transmute_copy(texture) },
            Type: D3D12_TEXTURE_COPY_TYPE_SUBRESOURCE_INDEX,
            Anonymous: D3D12_TEXTURE_COPY_LOCATION_0 { SubresourceIndex: i as u32 },
        };
        // SAFETY: an open list; the texture is in the copy-source state.
        unsafe { list.CopyTextureRegion(&to, 0, 0, 0, &from, None) };
    }
    Some(Back {
        buffer: Some(buffer),
        buffer_size: total.max(1),
        footprints,
        rows,
        mips,
        layout: target.layout,
        ticket: target.ticket,
    })
}

/// Filters superseded identical full-texture readbacks (keeping only the latest
/// per `(at, end, footprints_len)`) and groups the survivors into waves whose
/// `[at, end)` ranges are pairwise disjoint so each wave can tile in parallel.
fn plan_batch(items: &[(usize, usize, usize, bool)]) -> Vec<Vec<usize>> {
    let mut seen: HashSet<(usize, usize, usize)> = HashSet::with_capacity(items.len());
    let mut kept_rev: Vec<usize> = Vec::with_capacity(items.len());
    for i in (0..items.len()).rev() {
        let (at, end, subs, valid) = items[i];
        if !valid {
            continue;
        }
        if seen.insert((at, end, subs)) {
            kept_rev.push(i);
        }
    }
    kept_rev.reverse();
    let mut waves: Vec<Vec<usize>> = Vec::new();
    let mut wave_ranges: Vec<Vec<(usize, usize)>> = Vec::new();
    for idx in kept_rev {
        let (at, end, _, _) = items[idx];
        // A range can join the last wave only if it does not overlap any range
        // already in that wave; keeping strict wave order preserves submission
        // order for partially overlapping aliases.
        let fits_last = wave_ranges.last().is_some_and(|ranges| {
            ranges.iter().all(|&(a, b)| end <= a || b <= at)
        });
        if fits_last {
            waves.last_mut().unwrap().push(idx);
            wave_ranges.last_mut().unwrap().push((at, end));
        } else {
            waves.push(vec![idx]);
            wave_ranges.push(vec![(at, end)]);
        }
    }
    waves
}

/// Lands a submission-ordered slice of texture readbacks, deduplicating
/// superseded full-texture overwrites and tiling disjoint textures in parallel.
pub(crate) fn land_batch(backs: &[&Back]) {
    if backs.is_empty() {
        return;
    }
    if backs.len() == 1 {
        land(backs[0]);
        return;
    }
    static STALE: AtomicU64 = AtomicU64::new(0);
    let mut meta: Vec<(usize, usize, usize, bool)> = Vec::with_capacity(backs.len());
    for back in backs {
        let valid = back.ticket.valid.load(Ordering::Acquire);
        if !valid {
            let skipped = STALE.fetch_add(1, Ordering::Relaxed) + 1;
            if skipped.is_power_of_two() {
                tracing::info!(skipped, "skipping texture readbacks whose title allocation changed");
            }
        }
        let (at, end) = back.range();
        meta.push((at, end, back.footprints.len(), valid));
    }
    let waves = plan_batch(&meta);
    for wave in waves {
        if wave.len() == 1 || !crate::land::on() {
            for idx in wave {
                land(backs[idx]);
            }
        } else {
            // Run on `victory-land`'s own pool (idle during read-backs) so
            // `victory-relay` never head-of-line blocks `victory-submit` on
            // `shadow::WORKERS`.
            crate::land::each(wave.len(), &|i| {
                land(backs[wave[i]]);
            });
        }
    }
}

/// Once the list has run, tile its texels back into the same title allocation.
pub(crate) fn land(back: &Back) {
    static COPIED: AtomicU64 = AtomicU64::new(0);
    static STALE: AtomicU64 = AtomicU64::new(0);
    thread_local! {
        static SCRATCH: RefCell<Vec<u8>> = const { RefCell::new(Vec::new()) };
    }
    let Some(buffer) = back.buffer.as_ref() else {
        return;
    };
    let _mapping = crate::watch::title_memory_reading();
    let _ticket_guard = TICKETS.read().unwrap_or_else(|e| e.into_inner());
    if !back.ticket.valid.load(Ordering::Acquire) {
        let skipped = STALE.fetch_add(1, Ordering::Relaxed) + 1;
        if skipped.is_power_of_two() {
            tracing::info!(skipped, "skipping texture readbacks whose title allocation changed");
        }
        return;
    }
    let (at, end) = back.range();
    let size = end - at;
    SCRATCH.with(|cell| {
        let mut tiled = cell.borrow_mut();
        tiled.resize(size, 0);
        // Keep title bytes the subresources do not cover.
        if !crate::host::read_into(at as *const u8, &mut tiled) {
            return;
        }
        let mut data = std::ptr::null_mut();
        // SAFETY: our read-back buffer, written by the list that has run.
        unsafe {
            if buffer.Map(0, None, Some(&mut data)).is_err() || data.is_null() {
                return;
            }
        }
        for (i, (footprint, &rows)) in back.footprints.iter().zip(&back.rows).enumerate() {
            let (mip, slice) = (i as u32 % back.mips, i as u32 / back.mips);
            let f = footprint.Footprint;
            let pitch = f.RowPitch as usize;
            let len = pitch * rows as usize * f.Depth as usize;
            // SAFETY: the subresource's part of the mapped buffer.
            let linear = unsafe {
                std::slice::from_raw_parts(data.cast::<u8>().add(footprint.Offset as usize), len)
            };
            if let Err(e) = back.layout.tile(&mut tiled, mip, slice, linear, pitch, pitch * rows as usize) {
                static ONCE: std::sync::Once = std::sync::Once::new();
                ONCE.call_once(|| tracing::warn!(?e, mip, slice, "a texture copied back could not be tiled"));
                // SAFETY: mapped above.
                unsafe { buffer.Unmap(0, None) };
                return;
            }
        }
        // SAFETY: mapped above.
        unsafe { buffer.Unmap(0, None) };
        crate::host::copy_mapped(at as *mut u8, tiled.as_ptr(), size, true);
        if tiled.capacity() > 4 << 20 {
            tiled.clear();
            tiled.shrink_to(1 << 20);
        }
        let copied = COPIED.fetch_add(1, Ordering::Relaxed) + 1;
        if copied == 1 || copied.is_multiple_of(128) {
            tracing::info!(copied, bytes = size, "texture readback landed");
        }
    });
}


#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn only_readbacks_for_changed_allocations_are_invalidated() {
        let first = track(91, 0x1000, 0x2000);
        let next = track(92, 0x2000, 0x3000);
        let far = track(93, 0x4000, 0x5000);

        remapped(0x0f00, 0x200);
        assert!(!first.valid.load(Ordering::Acquire));
        assert!(next.valid.load(Ordering::Acquire));
        replaced(0x2000);
        assert!(!next.valid.load(Ordering::Acquire));
        assert!(far.valid.load(Ordering::Acquire));

        released(93);
        assert!(!far.valid.load(Ordering::Acquire));
        assert!(track(94, 0x2000, 0x3000).valid.load(Ordering::Acquire));
    }

    #[test]
    fn batch_dedups_superseded_and_splits_overlaps() {
        let items = [
            (0x1000, 0x2000, 1, true), // superseded by index 2
            (0x3000, 0x4000, 1, true), // disjoint -> wave 0
            (0x1000, 0x2000, 1, true), // latest for 0x1000..0x2000 -> wave 0
            (0x3800, 0x4800, 1, true), // partial overlap with index 1 -> wave 1
            (0x5000, 0x6000, 1, false), // stale -> dropped
        ];
        assert_eq!(plan_batch(&items), vec![vec![1, 2], vec![3]]);
    }
}
