"""Per-second breakdown of a VIctory diag log: pairs each frame-rate line with the
other per-frame statistics logged in the same second, then compares slow seconds
(under 10 fps) with fast ones (15 fps or more). Usage: python -I seconds.py <log>"""
import re, sys, statistics as st

ANSI = re.compile(r"\x1b\[[0-9;]*m")
STAMP = re.compile(r"T(\d\d:\d\d:\d\d)")
PATTERNS = {
    "fps": r" ([\d.]+) fps, [\d.]+ ms/frame",
    "frame_ms": r" fps, ([\d.]+) ms/frame",
    "prep_ms": r"ms/frame \(([\d.]+) preparing",
    "copy_MB": r"preparing: copies [\d.]+ ms ([\d.]+) MB",
    "tex_MB": r"textures [\d.]+ ms ([\d.]+) MB;",
    "gpu_wait_ms": r"MB; ([\d.]+) on the GPU",
    "back_ms": r"on the GPU; ([\d.]+) copying back",
    "guard_wait_ms": r"([\d.]+) ms waiting for the guards",
    "protect_ms": r"([\d.]+) ms changing protections",
    "blocks_ro": r"(\d+) blocks made read-only",
    "kernel_asks": r"all threads: (\d+) kernel askings",
    "settle_ms": r"settles \([\d.]+ flights each time\), ([\d.]+) ms waiting for the card",
    "title_wait_present_ms": r"threads of the title waited [\d.]+ ms for room in the line, ([\d.]+) ms at presents",
    "submit_thread_ms": r"that thread worked ([\d.]+) ms",
    "submit_lock_ms": r"([\d.]+) ms waiting for the submission lock",
    "after_present_ms": r"after a present ([\d.]+) ms until the first list call",
    "heap_records_ms": r"at the end ([\d.]+) waiting for the heaps' records",
    "tex_kernel_reads": r"\(VICTORY_TEXTURE_NO_WAIT=1\): ([\d.]+) read through the kernel",
    "insn_faults_s": r"console CPU instructions that fault, a second: extrq/insertq (\d+)",
    "process_user_ms": r"the process ran (\d+) ms user",
    "process_kernel_ms": r"ms user \+ (\d+) ms kernel",
}
PATTERNS = {k: re.compile(v) for k, v in PATTERNS.items()}

seconds = {}
for raw in open(sys.argv[1], encoding="utf-8", errors="replace"):
    line = ANSI.sub("", raw)
    m = STAMP.search(line)
    if not m:
        continue
    row = seconds.setdefault(m.group(1), {})
    for key, pat in PATTERNS.items():
        if key not in row:
            hit = pat.search(line)
            if hit:
                row[key] = float(hit.group(1))

rows = [r for r in seconds.values() if "fps" in r and r["fps"] < 29]
slow = [r for r in rows if r["fps"] < 10]
fast = [r for r in rows if r["fps"] >= 15]
print(f"{len(rows)} seconds of play: {len(slow)} under 10 fps, {len(fast)} at 15 fps or more\n")
print(f"{'per frame (or per second)':28} {'slow <10':>10} {'fast >=15':>10} {'change':>8}")
for key in PATTERNS:
    a = [r[key] for r in slow if key in r]
    b = [r[key] for r in fast if key in r]
    if not a or not b:
        continue
    ma, mb = st.mean(a), st.mean(b)
    ratio = f"x{ma / mb:.1f}" if mb > 0.05 else ""
    print(f"{key:28} {ma:10.1f} {mb:10.1f} {ratio:>8}")
