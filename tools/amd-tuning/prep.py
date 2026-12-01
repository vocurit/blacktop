"""Averages the parts of the submitting thread's 'preparing per frame' line over the
gameplay seconds of a diag log. Usage: python -I prep.py <log>"""
import re, sys, statistics as st

ANSI = re.compile(r"\x1b\[[0-9;]*m")
parts = {
    "write watch": r"preparing per frame, the submitting thread: ([\d.]+) ms asking the write watch",
    "title bytes under flights": r"([\d.]+) putting the title's bytes under flights' writes",
    "lists' steps (total)": r"([\d.]+) in the lists' steps",
    "  of it refreshes": r"\(refreshes ([\d.]+) in",
    "  of it copies and fills": r"copies and fills ([\d.]+)",
    "snapshots": r"\), ([\d.]+) snapshots",
    "copies in card memory": r"([\d.]+) for copies in the card's memory",
    "sending the lists": r"([\d.]+) sending the lists",
    "waiting for submission lock": r"ahead of these ([\d.]+) waiting for the submission lock",
    "planning card steps": r"([\d.]+) planning steps done on the card",
    "waiting for flights": r"([\d.]+) waiting for flights",
    "heaps' records + sweep": r"([\d.]+) the heaps' records and what is swept",
    "end: waiting for heaps' records": r"at the end ([\d.]+) waiting for the heaps' records",
}
frame = re.compile(r" ([\d.]+) fps, ([\d.]+) ms/frame \(([\d.]+) preparing")
other = {
    "heap pass: looking at slots": r"the pass over the heap's views per frame: ([\d.]+) ms looking at slots",
    "heap pass: textures": r"spans and refreshes, ([\d.]+) textures",
    "heap pass: waited at lists' close": r"\(VICTORY_HEAP_PASS_ASIDE\), ([\d.]+) ms waited for",
    "texture refreshes (all threads)": r"texture refreshes per frame, all threads: ([\d.]+) ms",
    "guard waits (all threads)": r"([\d.]+) ms waiting for the guards",
    "copy-back thread landing": r"and was ([\d.]+) ms landing in all",
    "async submit thread worked": r"that thread worked ([\d.]+) ms",
    "list recording (all threads, per frame)": r"recording per frame \(\d+ frames\): \d+ list calls ([\d.]+) ms",
}
vals = {k: [] for k in list(parts) + list(other)}
fps, prep = [], []
playing = False
for raw in open(sys.argv[1], encoding="utf-8", errors="replace"):
    line = ANSI.sub("", raw)
    m = frame.search(line)
    if m:
        playing = float(m.group(1)) < 29
        if playing:
            fps.append(float(m.group(1)))
            prep.append(float(m.group(3)))
        continue
    if not playing:
        continue
    for k, p in list(parts.items()) + list(other.items()):
        hit = re.search(p, line)
        if hit:
            vals[k].append(float(hit.group(1)))
print(f"{len(fps)} gameplay samples, avg {st.mean(fps):.1f} fps, preparing {st.mean(prep):.1f} ms/frame\n")
print("submitting thread, per frame (ms):")
for k in parts:
    if vals[k]:
        print(f"  {k:34} {st.mean(vals[k]):6.1f}")
print("\nother threads / passes, per frame (ms):")
for k in other:
    if vals[k]:
        print(f"  {k:40} {st.mean(vals[k]):6.1f}")
