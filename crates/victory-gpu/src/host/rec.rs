//! A host list's D3D12 list, with barrier calls joined
//! (`VICTORY_JOIN_BARRIERS=1`; off by default; A/B-able with
//! `VICTORY_AB=<s>,VICTORY_JOIN_BARRIERS`).
//!
//! The state changes the host asks for (`crate::list::ensure_state`, the
//! aliasing before a texture's first upload) and the title's own barriers
//! wait here instead of going to the list at once; they go, in the order
//! they were asked for, in one call, at the next use of the list for
//! anything else. Every use goes through [`Rec`]'s `Deref`, so nothing is
//! recorded before a barrier asked for earlier. In a replay of capture
//! replay5 joining the calls that had no work between them saved 2.4 ms of
//! 79.5 (2,490 calls joined, 1,619 of them a texture's state change after
//! its upload followed by the next texture's aliasing).

use std::sync::Mutex;
use std::sync::atomic::{AtomicBool, Ordering::Relaxed};

use windows::Win32::Graphics::Direct3D12::*;

/// Whether barriers are held now (`VICTORY_JOIN_BARRIERS=1`, or its phase
/// of `VICTORY_AB`).
pub(crate) fn on() -> bool {
    #[cfg(feature = "diagnostics")]
    if let Some(on) = crate::ab::pick("VICTORY_JOIN_BARRIERS") {
        return on;
    }
    static ON: std::sync::OnceLock<bool> = std::sync::OnceLock::new();
    *ON.get_or_init(|| std::env::var_os("VICTORY_JOIN_BARRIERS").is_some_and(|v| v == "1"))
}

/// Barriers held. Their resources are borrowed: the list's states hold the
/// textures (`HostList::transition`), and the title's barriers name what
/// the title keeps alive until the list has run.
struct Held(Vec<D3D12_RESOURCE_BARRIER>);

// SAFETY: borrowed interface pointers of free-threaded objects.
unsafe impl Send for Held {}

/// Since the last frame-rate line: barrier calls asked for while held, and
/// calls made of them.
pub(crate) static STATS: [std::sync::atomic::AtomicU64; 2] = [const { std::sync::atomic::AtomicU64::new(0) }; 2];

pub(crate) struct Rec {
    list: ID3D12GraphicsCommandList,
    any: AtomicBool,
    held: Mutex<Held>,
    /// Recorded command calls since the last reset (for `VICTORY_ALLOCATOR_RENEW`).
    calls: std::sync::atomic::AtomicU32,
}

impl Rec {
    pub(crate) fn new(list: ID3D12GraphicsCommandList) -> Self {
        Self {
            list,
            any: AtomicBool::new(false),
            held: Mutex::new(Held(Vec::new())),
            calls: std::sync::atomic::AtomicU32::new(0),
        }
    }

    pub(crate) fn take_calls(&self) -> u32 {
        self.calls.swap(0, Relaxed)
    }

    /// Records `barriers` now, or holds them for the next use of the list.
    ///
    /// # Safety
    /// As `ResourceBarrier`'s: an open list, live resources.
    pub(crate) unsafe fn barriers(&self, barriers: &[D3D12_RESOURCE_BARRIER]) {
        if barriers.is_empty() {
            return;
        }
        if !on() {
            // (What was held while it was on goes first.)
            if self.any.load(Relaxed) {
                self.flush();
            }
            // SAFETY: the caller's.
            unsafe { self.list.ResourceBarrier(barriers) };
            return;
        }
        let mut held = self.held.lock().unwrap_or_else(|e| e.into_inner());
        STATS[0].fetch_add(1, Relaxed);
        for b in barriers {
            // SAFETY: a plain copy of the description; nothing is released
            // through it (its pointers are borrowed, `ManuallyDrop`).
            let next = unsafe { std::ptr::read(b) };
            match coalesce_into(&mut held.0, next) {
                Coalesce::Done => {}
                Coalesce::NeedFlush(next) => {
                    // SAFETY: as in `flush`.
                    unsafe { self.list.ResourceBarrier(&held.0) };
                    held.0.clear();
                    STATS[1].fetch_add(1, Relaxed);
                    held.0.push(next);
                }
            }
        }
        self.any.store(!held.0.is_empty(), Relaxed);
    }

    /// What is held goes to the list, in one call.
    fn flush(&self) {
        let mut held = self.held.lock().unwrap_or_else(|e| e.into_inner());
        self.any.store(false, Relaxed);
        if held.0.is_empty() {
            return;
        }
        // SAFETY: the barriers were asked for on this open list, in order;
        // their resources are alive (`Held`).
        unsafe { self.list.ResourceBarrier(&held.0) };
        held.0.clear();
        STATS[1].fetch_add(1, Relaxed);
    }
}

enum Coalesce {
    Done,
    NeedFlush(D3D12_RESOURCE_BARRIER),
}

/// Attempts to append `next` to `held` without flushing, coalescing redundant
/// back-to-back transitions on the same `(resource, subresource)` when no GPU
/// commands ran between them:
/// - `A -> B` followed by `B -> C` (`A != C`) becomes `A -> C`.
/// - `UAV -> B` followed by `B -> UAV` becomes a resource-specific UAV barrier.
/// - `A -> B` followed by `B -> A` (`A != UAV`) cancels out completely.
/// Any other conflict on the same resource returns `NeedFlush(next)`.
fn coalesce_into(held: &mut Vec<D3D12_RESOURCE_BARRIER>, next: D3D12_RESOURCE_BARRIER) -> Coalesce {
    // Aliasing changes which resource owns overlapping heap memory (and may
    // initialize texture metadata). Resource pointers alone cannot prove that
    // transitions or UAV barriers on either side are independent. In particular
    // a NULL alias names *any* resource, not no resource. Keep both sides in
    // API order instead of cancelling a transition or absorbing a UAV barrier
    // across the activation. The caller flushes `held` before queuing `next`.
    if !held.is_empty()
        && (next.Type == D3D12_RESOURCE_BARRIER_TYPE_ALIASING
            || held.iter().any(|b| b.Type == D3D12_RESOURCE_BARRIER_TYPE_ALIASING))
    {
        return Coalesce::NeedFlush(next);
    }
    let is_null_uav = |b: &D3D12_RESOURCE_BARRIER| {
        b.Type == D3D12_RESOURCE_BARRIER_TYPE_UAV && named(b).is_none()
    };
    if is_null_uav(&next) {
        // Deduplicate redundant back-to-back global UAV barriers and supersede
        // any resource-specific UAV barriers already queued with no work between.
        if held.iter().any(is_null_uav) {
            return Coalesce::Done;
        }
        held.retain(|h| h.Type != D3D12_RESOURCE_BARRIER_TYPE_UAV);
        held.push(next);
        return Coalesce::Done;
    }
    if next.Type == D3D12_RESOURCE_BARRIER_TYPE_UAV && held.iter().any(is_null_uav) {
        return Coalesce::Done;
    }
    let Some(res) = named(&next) else {
        held.push(next);
        return Coalesce::Done;
    };
    let Some(pos) = held.iter().position(|h| named(h) == Some(res)) else {
        held.push(next);
        return Coalesce::Done;
    };
    // Only coalesce plain (non-split) transitions or duplicate UAV barriers on
    // the exact same resource when it appears only once in `held`.
    let only_one = held[pos + 1..].iter().all(|h| named(h) != Some(res));
    if only_one
        && held[pos].Type == D3D12_RESOURCE_BARRIER_TYPE_UAV
        && next.Type == D3D12_RESOURCE_BARRIER_TYPE_UAV
    {
        return Coalesce::Done;
    }
    if only_one
        && held[pos].Type == D3D12_RESOURCE_BARRIER_TYPE_TRANSITION
        && next.Type == D3D12_RESOURCE_BARRIER_TYPE_TRANSITION
        && held[pos].Flags == D3D12_RESOURCE_BARRIER_FLAG_NONE
        && next.Flags == D3D12_RESOURCE_BARRIER_FLAG_NONE
    {
        // SAFETY: both entries have `Type == TRANSITION`.
        let (prev_sub, prev_before, prev_after, next_sub, next_before, next_after) = unsafe {
            let p = &held[pos].Anonymous.Transition;
            let n = &next.Anonymous.Transition;
            (p.Subresource, p.StateBefore, p.StateAfter, n.Subresource, n.StateBefore, n.StateAfter)
        };
        if prev_sub == next_sub && prev_after == next_before {
            if prev_before == next_after {
                if prev_before == D3D12_RESOURCE_STATE_UNORDERED_ACCESS {
                    if held.iter().any(is_null_uav) {
                        // Already covered by a queued global UAV barrier.
                        held.remove(pos);
                    } else {
                        // Replace UAV -> X -> UAV ping-pong with a single resource UAV barrier.
                        // SAFETY: `pResource` pointer is borrowed (`ManuallyDrop`).
                        let p_res = unsafe { std::ptr::read(&held[pos].Anonymous.Transition.pResource) };
                        held[pos] = D3D12_RESOURCE_BARRIER {
                            Type: D3D12_RESOURCE_BARRIER_TYPE_UAV,
                            Flags: D3D12_RESOURCE_BARRIER_FLAG_NONE,
                            Anonymous: D3D12_RESOURCE_BARRIER_0 {
                                UAV: std::mem::ManuallyDrop::new(D3D12_RESOURCE_UAV_BARRIER {
                                    pResource: p_res,
                                }),
                            },
                        };
                    }
                } else {
                    // Pure no-op round-trip with no GPU work in the intermediate state.
                    held.remove(pos);
                }
            } else {
                // SAFETY: `held[pos]` has `Type == TRANSITION`.
                unsafe {
                    (*held[pos].Anonymous.Transition).StateAfter = next_after;
                }
            }
            return Coalesce::Done;
        }
    }
    Coalesce::NeedFlush(next)
}

/// The resource a state change, UAV barrier or aliasing names (its interface pointer).
fn named(b: &D3D12_RESOURCE_BARRIER) -> Option<usize> {
    // SAFETY: the union's member is the one `Type` says; a pointer read.
    unsafe {
        let p: Option<&ID3D12Resource> = match b.Type {
            D3D12_RESOURCE_BARRIER_TYPE_TRANSITION => b.Anonymous.Transition.pResource.as_ref(),
            D3D12_RESOURCE_BARRIER_TYPE_ALIASING => b.Anonymous.Aliasing.pResourceAfter.as_ref(),
            D3D12_RESOURCE_BARRIER_TYPE_UAV => b.Anonymous.UAV.pResource.as_ref(),
            _ => None,
        };
        p.map(|r| windows::core::Interface::as_raw(r) as usize)
    }
}

impl std::ops::Deref for Rec {
    type Target = ID3D12GraphicsCommandList;

    /// The list, with what is held recorded first.
    fn deref(&self) -> &ID3D12GraphicsCommandList {
        if self.any.load(Relaxed) {
            self.flush();
        }
        // Single-writer per open list: plain Relaxed load+store avoids `lock xadd`.
        self.calls.store(self.calls.load(Relaxed).wrapping_add(1), Relaxed);
        &self.list
    }
}

/// For the frame-rate line.
pub(crate) fn line(frames: f64) {
    let [asked, made] = [0, 1].map(|i| STATS[i].swap(0, Relaxed) as f64 / frames);
    if asked > 0.0 {
        tracing::info!(
            "barrier calls per frame (VICTORY_JOIN_BARRIERS): {asked:.0} asked for, {made:.0} made of them"
        );
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn aliasing_is_an_ordering_boundary_even_with_null_resources() {
        let global = || D3D12_RESOURCE_BARRIER {
            Type: D3D12_RESOURCE_BARRIER_TYPE_UAV,
            Flags: D3D12_RESOURCE_BARRIER_FLAG_NONE,
            Anonymous: D3D12_RESOURCE_BARRIER_0 {
                UAV: std::mem::ManuallyDrop::new(D3D12_RESOURCE_UAV_BARRIER {
                    pResource: std::mem::ManuallyDrop::new(None),
                }),
            },
        };
        let alias = || D3D12_RESOURCE_BARRIER {
            Type: D3D12_RESOURCE_BARRIER_TYPE_ALIASING,
            Flags: D3D12_RESOURCE_BARRIER_FLAG_NONE,
            Anonymous: D3D12_RESOURCE_BARRIER_0 {
                Aliasing: std::mem::ManuallyDrop::new(D3D12_RESOURCE_ALIASING_BARRIER {
                    pResourceBefore: std::mem::ManuallyDrop::new(None),
                    pResourceAfter: std::mem::ManuallyDrop::new(None),
                }),
            },
        };
        // Reusing a pooled texture allocation can change metadata. Neither
        // global UAV barrier may move across that change or absorb the other.
        let mut held = vec![global()];
        assert!(matches!(coalesce_into(&mut held, alias()), Coalesce::NeedFlush(_)));
        assert_eq!(held.len(), 1);
        let mut held = vec![alias()];
        assert!(matches!(coalesce_into(&mut held, global()), Coalesce::NeedFlush(_)));
        assert_eq!(held.len(), 1);
    }

    fn trans(
        res: &ID3D12Resource,
        sub: u32,
        before: D3D12_RESOURCE_STATES,
        after: D3D12_RESOURCE_STATES,
    ) -> D3D12_RESOURCE_BARRIER {
        D3D12_RESOURCE_BARRIER {
            Type: D3D12_RESOURCE_BARRIER_TYPE_TRANSITION,
            Flags: D3D12_RESOURCE_BARRIER_FLAG_NONE,
            Anonymous: D3D12_RESOURCE_BARRIER_0 {
                Transition: std::mem::ManuallyDrop::new(D3D12_RESOURCE_TRANSITION_BARRIER {
                    pResource: std::mem::ManuallyDrop::new(Some(res.clone())),
                    Subresource: sub,
                    StateBefore: before,
                    StateAfter: after,
                }),
            },
        }
    }

    #[test]
    fn coalesce_merges_and_cancels_redundant_transitions() {
        let Some(host) = crate::host::host() else {
            return;
        };
        let Some(buf) = host.uav_buffer(4096) else {
            return;
        };
        let uav = D3D12_RESOURCE_STATE_UNORDERED_ACCESS;
        let srv = D3D12_RESOURCE_STATE_NON_PIXEL_SHADER_RESOURCE
            | D3D12_RESOURCE_STATE_PIXEL_SHADER_RESOURCE;
        let copy_dst = D3D12_RESOURCE_STATE_COPY_DEST;

        // A -> B followed by B -> C coalesces into A -> C.
        let mut held = vec![trans(&buf, D3D12_RESOURCE_BARRIER_ALL_SUBRESOURCES, srv, uav)];
        assert!(matches!(
            coalesce_into(&mut held, trans(&buf, D3D12_RESOURCE_BARRIER_ALL_SUBRESOURCES, uav, copy_dst)),
            Coalesce::Done
        ));
        assert_eq!(held.len(), 1);
        assert_eq!(held[0].Type, D3D12_RESOURCE_BARRIER_TYPE_TRANSITION);
        unsafe {
            assert_eq!(held[0].Anonymous.Transition.StateBefore, srv);
            assert_eq!(held[0].Anonymous.Transition.StateAfter, copy_dst);
        }

        // SRV -> UAV -> SRV round-trip cancels completely.
        let mut held = vec![trans(&buf, D3D12_RESOURCE_BARRIER_ALL_SUBRESOURCES, srv, uav)];
        assert!(matches!(
            coalesce_into(&mut held, trans(&buf, D3D12_RESOURCE_BARRIER_ALL_SUBRESOURCES, uav, srv)),
            Coalesce::Done
        ));
        assert!(held.is_empty());

        // UAV -> SRV -> UAV ping-pong collapses to a single resource UAV barrier.
        let mut held = vec![trans(&buf, D3D12_RESOURCE_BARRIER_ALL_SUBRESOURCES, uav, srv)];
        assert!(matches!(
            coalesce_into(&mut held, trans(&buf, D3D12_RESOURCE_BARRIER_ALL_SUBRESOURCES, srv, uav)),
            Coalesce::Done
        ));
        assert_eq!(held.len(), 1);
        assert_eq!(held[0].Type, D3D12_RESOURCE_BARRIER_TYPE_UAV);
        assert_eq!(named(&held[0]), Some(windows::core::Interface::as_raw(&buf) as usize));

        // Subresource mismatch forces a flush instead of coalescing.
        let mut held = vec![trans(&buf, 0, srv, uav)];
        assert!(matches!(
            coalesce_into(&mut held, trans(&buf, 1, uav, srv)),
            Coalesce::NeedFlush(_)
        ));

        let uav_b = |res: Option<&ID3D12Resource>| D3D12_RESOURCE_BARRIER {
            Type: D3D12_RESOURCE_BARRIER_TYPE_UAV,
            Flags: D3D12_RESOURCE_BARRIER_FLAG_NONE,
            Anonymous: D3D12_RESOURCE_BARRIER_0 {
                UAV: std::mem::ManuallyDrop::new(D3D12_RESOURCE_UAV_BARRIER {
                    pResource: std::mem::ManuallyDrop::new(res.cloned()),
                }),
            },
        };
        // Duplicate resource-specific UAV barriers deduplicate without flushing.
        let mut held = vec![uav_b(Some(&buf))];
        assert!(matches!(coalesce_into(&mut held, uav_b(Some(&buf))), Coalesce::Done));
        assert_eq!(held.len(), 1);

        // Global NULL UAV barrier supersedes resource UAV barriers and deduplicates itself.
        assert!(matches!(coalesce_into(&mut held, uav_b(None)), Coalesce::Done));
        assert_eq!(held.len(), 1);
        assert_eq!(named(&held[0]), None);
        assert!(matches!(coalesce_into(&mut held, uav_b(Some(&buf))), Coalesce::Done));
        assert!(matches!(coalesce_into(&mut held, uav_b(None)), Coalesce::Done));
        assert_eq!(held.len(), 1);
    }
}
