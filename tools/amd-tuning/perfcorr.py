"""Lines up a VIctory log's frame-rate lines (UTC, about every 5 s) with typeperf
counters (local time, every second). Usage: python -I perfcorr.py <log> <perf.csv> <utc-offset-hours>"""
import csv, re, sys, statistics as st
from datetime import datetime, timedelta

log, perf, offset = sys.argv[1], sys.argv[2], float(sys.argv[3])
ANSI = re.compile(r"\x1b\[[0-9;]*m")
FPS = re.compile(r"^(\S+?)Z .*? ([\d.]+) fps, ([\d.]+) ms/frame")

frames = []
for raw in open(log, encoding="utf-8", errors="replace"):
    m = FPS.search(ANSI.sub("", raw).strip())
    if m:
        t = datetime.fromisoformat(m.group(1)[:26]) + timedelta(hours=offset)
        frames.append((t, float(m.group(2))))

rows = list(csv.reader(open(perf, encoding="utf-8", errors="replace")))
head = [h.split("\\")[-1] + ("" if "Process" not in h else " (victory)") for h in rows[0]]
samples = []
for r in rows[1:]:
    try:
        t = datetime.strptime(r[0], "%m/%d/%Y %H:%M:%S.%f")
    except ValueError:
        continue
    vals = [float(v) if v.strip() not in ("", " ") else None for v in r[1:]]
    samples.append((t, vals))

def window(t0, t1):
    return [v for t, v in samples if t0 < t <= t1]

print(f"{'local time':10} {'fps':>5} {'pageins/s':>10} {'free MB':>8} {'disk MB/s':>9} {'faults/s':>9} {'WS GB':>6} {'priv GB':>7}")
idx = {name: i for i, name in enumerate(head[1:])}
pick = lambda vs, name: [v[idx[name]] for v in vs if v[idx[name]] is not None]
table = []
prev = None
for t, fps in frames:
    if prev is None:
        prev = t
        continue
    vs = window(prev, t)
    prev = t
    if not vs or fps >= 29.5:
        continue
    pin = st.mean(pick(vs, "Pages Input/sec") or [0])
    free = min(pick(vs, "Available MBytes") or [0])
    disk = st.mean(pick(vs, "Disk Read Bytes/sec") or [0]) / 2**20
    flt = st.mean(pick(vs, "Page Faults/sec (victory)") or [0])
    ws = max(pick(vs, "Working Set (victory)") or [0]) / 2**30
    pv = max(pick(vs, "Private Bytes (victory)") or [0]) / 2**30
    table.append((fps, pin, free, disk, flt))
    print(f"{t:%H:%M:%S} {fps:5.1f} {pin:10.0f} {free:8.0f} {disk:9.1f} {flt:9.0f} {ws:6.1f} {pv:7.1f}")

if len(table) > 4:
    slow = [r for r in table if r[0] < 10]
    fast = [r for r in table if r[0] >= 15]
    def avg(rs, i): return st.mean(r[i] for r in rs) if rs else float("nan")
    print(f"\nslow (<10 fps, {len(slow)} windows): page-ins {avg(slow,1):.0f}/s, free {avg(slow,2):.0f} MB, disk {avg(slow,3):.1f} MB/s, faults {avg(slow,4):.0f}/s")
    print(f"fast (>=15 fps, {len(fast)} windows): page-ins {avg(fast,1):.0f}/s, free {avg(fast,2):.0f} MB, disk {avg(fast,3):.1f} MB/s, faults {avg(fast,4):.0f}/s")
    try:
        print(f"correlation fps vs page-ins: {st.correlation([r[0] for r in table], [r[1] for r in table]):+.2f}")
        print(f"correlation fps vs free RAM: {st.correlation([r[0] for r in table], [r[2] for r in table]):+.2f}")
    except st.StatisticsError:
        pass
