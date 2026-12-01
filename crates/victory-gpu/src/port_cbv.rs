//! Renderer port #5: the title's constant buffers read by the card where the
//! title has them (`VICTORY_PORT_CBV=1`, off by default; read in [`on`]).
//!
//! What the console allows: a constant buffer anywhere on 16 bytes. What
//! D3D12 asks: a constant buffer view on 256. So the layer made every
//! constant buffer a draw's tables name afresh at each submission: a copy of
//! its bytes (out of title memory, on the CPU) into upload memory of its own
//! on 256, and a view of that ([`crate::draw`]'s tables, `defer_constants`):
//! ~23,000 a frame of the city, ~9 MB, and as many steps of the submitting
//! thread. With renderer port 1 (`VICTORY_PORT_CONSTANTS=1`) the memory they
//! are copied out of is the card's to read in place already.
//!
//! What is done here instead: shaders are translated to read constant buffers
//! as raw bytes (`victory_shader::emit::constants_raw`): a table's through
//! the raw twin of its slot, a root one as a root SRV. A raw view starts on 16
//! bytes, a root SRV on 4. So a constant buffer of a table in title memory in
//! place is a raw view of the title's bytes, made in the twin of its slot,
//! and nothing is copied or done at submission; a root one is bound at its
//! address as root SRVs are. Constant buffers anywhere else are copied as
//! before (the twin of their slot is a raw view of the copy, as it was).
//! The twin of a title slot that holds a constant buffer view is a raw view
//! of its bytes too (it was a constant buffer view: a raw read through one
//! on AMD has no end).
//!
//! What it assumes: what the card reads of a constant buffer at a draw is
//! what the title's CPU wrote before it submitted, as for every other title
//! buffer in place (renderer port 1): before, the copy at submission was
//! taken then whatever the title wrote after. The title writes its constants
//! into a ring it waits on its fences for.

use std::sync::atomic::{AtomicU64, Ordering::Relaxed};

/// Whether renderer port #5 is on: the shaders' side
/// (`victory_shader::emit::constants_raw`) and the host's views follow the
/// same switch.
pub(crate) fn on() -> bool {
    victory_shader::emit::constants_raw()
}

/// Whether a table's constant buffer in title memory in place is given to the
/// card where it is (on with the port; `VICTORY_PORT_CBV_PLACE=0`: copied as
/// before, and read through the raw twin all the same). With
/// `VICTORY_AB=<s>,VICTORY_PORT_CBV_PLACE` (diagnostics builds) on and off
/// while the title runs: both sides measured in one run.
pub(crate) fn in_place_on() -> bool {
    on() && crate::toggled!("VICTORY_PORT_CBV_PLACE")
}

/// `VICTORY_PORT_CBV_WATCH` (on with the port in place; `0`: off): the
/// tables' constant buffers the title rewrites after submitting the list
/// that reads them are found and copied when their list is submitted, the
/// rest read in place.
///
/// Read in place, a constant buffer is read when the card runs the list,
/// later than the console's card would. The title rewrites some of them in
/// between: the transform of a car door's outer panel read the closed door's
/// while the door's other parts were drawn open (player, v13 capture frame
/// 2489); with every one copied at submission (`VICTORY_PORT_CBV_PLACE=0`)
/// that cost ~2.5 fps of the port's ~3.5 (standing bench, card windows: 28.2
/// against 30.7, ~8,200 read in place a frame). So one in [`SAMPLE`] read in
/// place is looked at: its bytes as recorded against its bytes once the
/// card has run the list ([`HostList::reset`](crate::host::HostList::reset)).
/// Changed, the title pipeline, root parameter and table entry it was read
/// for ([`key`]) is marked ([`VOLATILE`]) and copied from then on.
pub(crate) fn watch_on() -> bool {
    in_place_on() && crate::toggled!("VICTORY_PORT_CBV_WATCH")
}

/// One read in place in this many is looked at.
const SAMPLE: u64 = 64;

/// The bytes of a constant buffer a look compares, at most.
const LOOKED: usize = 1024;

/// What a constant buffer read in place is read for: the title pipeline of
/// the draw that built the table, the table's root parameter, the entry.
pub(crate) fn key(pipeline: usize, slot: u8, entry: u32) -> u64 {
    (pipeline as u64).rotate_left(17) ^ u64::from(slot) << 40 ^ u64::from(entry)
}

/// The keys found rewritten, as bits of a hash (a collision only copies
/// another one too).
static VOLATILE: [AtomicU64; 1024] = [const { AtomicU64::new(0) }; 1024];

fn bit(key: u64) -> (usize, u64) {
    let h = key.wrapping_mul(0x9e37_79b9_7f4a_7c15) >> 48;
    ((h >> 6) as usize, 1 << (h & 63))
}

/// Whether the constant buffer read for `key` was found rewritten.
pub(crate) fn volatile(key: u64) -> bool {
    let (word, mask) = bit(key);
    VOLATILE[word].load(Relaxed) & mask != 0
}

/// Whether this read in place is one to look at ([`SAMPLE`]).
pub(crate) fn look_now() -> bool {
    LOOKS.fetch_add(1, Relaxed).is_multiple_of(SAMPLE)
}
static LOOKS: AtomicU64 = AtomicU64::new(0);

/// A fingerprint of the first bytes (up to [`LOOKED`]) of the constant
/// buffer at title address `address`, if they can be read.
pub(crate) fn fingerprint(address: u64, size: u32) -> Option<u64> {
    let mut bytes = [0u8; LOOKED];
    let bytes = &mut bytes[..(size as usize).min(LOOKED)];
    #[cfg(windows)]
    if !crate::host::read_into(address as *const u8, bytes) {
        return None;
    }
    #[cfg(not(windows))]
    let _ = address;
    Some(bytes.iter().fold(0xcbf2_9ce4_8422_2325u64, |h, &b| (h ^ u64::from(b)).wrapping_mul(0x100_0000_01b3)))
}

/// A look ([`watch_on`]): what the constant buffer at `address` held when
/// its table was built.
pub(crate) struct Look {
    pub(crate) key: u64,
    pub(crate) address: u64,
    pub(crate) size: u32,
    pub(crate) print: u64,
}

/// The card has run the list a look was taken for: compared again, and the
/// key marked if the title wrote other bytes in between.
pub(crate) fn landed(look: &Look) {
    STATS[5].fetch_add(1, Relaxed);
    let Some(now) = fingerprint(look.address, look.size) else {
        return;
    };
    if now == look.print || volatile(look.key) {
        return;
    }
    let (word, mask) = bit(look.key);
    VOLATILE[word].fetch_or(mask, Relaxed);
    let n = MARKED.fetch_add(1, Relaxed) + 1;
    if n <= 32 || n.is_power_of_two() {
        tracing::info!(
            key = format_args!("{:#x}", look.key),
            address = format_args!("{:#x}", look.address),
            size = look.size,
            marked = n,
            "renderer port 5: a constant buffer read in place was rewritten before the card had run its list: copied from now on (VICTORY_PORT_CBV_WATCH)"
        );
    }
}
static MARKED: AtomicU64 = AtomicU64::new(0);

/// A constant buffer in place was copied because its key was found
/// rewritten.
pub(crate) fn copied_volatile() {
    STATS[6].fetch_add(1, Relaxed);
}

/// Since the last line: tables' constant buffers given in place, their bytes;
/// copied as before because not in place, because not on 16 bytes; title
/// slots' constant buffers whose twin is a raw view; looks compared; copied
/// because found rewritten ([`watch_on`]).
static STATS: [AtomicU64; 7] = [const { AtomicU64::new(0) }; 7];

/// A table's constant buffer of `size` bytes was given in place.
pub(crate) fn in_place(size: u32) {
    STATS[0].fetch_add(1, Relaxed);
    STATS[1].fetch_add(u64::from(size), Relaxed);
}

/// A table's constant buffer was copied as before: `aligned` false when it
/// is in place but not on 16 bytes.
pub(crate) fn copied(aligned: bool) {
    STATS[if aligned { 2 } else { 3 }].fetch_add(1, Relaxed);
}

/// A title slot's constant buffer view got a raw twin.
pub(crate) fn twinned() {
    STATS[4].fetch_add(1, Relaxed);
}

/// Whether a constant buffer at host address `gpu` can be a raw view of
/// those bytes: on 16 bytes.
pub(crate) fn raw_ok(gpu: u64) -> bool {
    gpu.is_multiple_of(16)
}

/// For the frame-rate line.
pub(crate) fn log(frames: f64) {
    if !on() {
        return;
    }
    let s: Vec<f64> = STATS.iter().map(|s| s.swap(0, Relaxed) as f64 / frames.max(1e-9)).collect();
    tracing::info!(
        "renderer port 5 (VICTORY_PORT_CBV=1) per frame: {:.0} tables' constant buffers read by the card in place ({:.1} KB not copied, \
         no step at submission); copied as before: {:.0} not in place, {:.0} not on 16 bytes; {:.0} title slots' constant buffers with a raw twin;          watch: {:.0} looks compared, {:.0} copied as found rewritten ({} keys marked so far)",
        s[0],
        s[1] / 1024.0,
        s[2],
        s[3],
        s[4],
        s[5],
        s[6],
        MARKED.load(Relaxed),
    );
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_rewritten_key_is_marked_and_others_are_not() {
        let mine = key(0x2_1345_bb57, 3, 7);
        let other = key(0x2_1345_bb57, 3, 8);
        assert_ne!(mine, other);
        let (word, mask) = bit(mine);
        VOLATILE[word].fetch_or(mask, Relaxed);
        assert!(volatile(mine));
        let (w2, m2) = bit(other);
        assert!(!volatile(other) || (w2, m2) == (word, mask));
    }

    #[cfg(windows)]
    #[test]
    fn a_fingerprint_follows_the_bytes() {
        let mut buffer = [7u8; 256];
        let at = buffer.as_ptr() as u64;
        let before = fingerprint(at, 256).expect("readable");
        assert_eq!(fingerprint(at, 256), Some(before));
        buffer[100] = 8;
        let at = std::hint::black_box(buffer.as_ptr()) as u64;
        assert_ne!(fingerprint(at, 256), Some(before));
    }

    #[test]
    fn raw_views_need_sixteen_bytes() {
        assert!(raw_ok(0x3500_0010));
        assert!(raw_ok(0x3500_0100));
        assert!(!raw_ok(0x3500_0008));
        assert!(!raw_ok(0x3500_0004));
    }
}
