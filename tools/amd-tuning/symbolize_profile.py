"""Turns a VICTORY_PROFILE file (frames as module+rva) into the hottest functions
per thread, using dbghelp and the build's PDB.

    python -I symbolize_profile.py <profile.txt> <victory.exe> [threads=3] [top=25]

Prints, for the busiest threads: the functions where samples sit (innermost,
"self") and the functions on the stack (inclusive), with their share."""
import ctypes, ctypes.wintypes as wt, collections, os, re, sys

prof, exe = sys.argv[1], sys.argv[2]
threads_wanted = int(sys.argv[3]) if len(sys.argv) > 3 else 3
top = int(sys.argv[4]) if len(sys.argv) > 4 else 25

dbghelp = ctypes.WinDLL("dbghelp")
proc = ctypes.c_void_p(0x1234)  # a pseudo handle: dbghelp only needs a unique value
dbghelp.SymSetOptions(0x2 | 0x10)  # UNDNAME | DEFERRED_LOADS | LOAD_LINES
if not dbghelp.SymInitializeW(proc, ctypes.c_wchar_p(os.path.dirname(os.path.abspath(exe))), False):
    sys.exit("SymInitialize failed")
dbghelp.SymLoadModuleExW.restype = ctypes.c_uint64
dbghelp.SymLoadModuleExW.argtypes = [ctypes.c_void_p, wt.HANDLE, ctypes.c_wchar_p, ctypes.c_wchar_p,
                                     ctypes.c_uint64, wt.DWORD, ctypes.c_void_p, wt.DWORD]
dbghelp.SymFromAddrW.argtypes = [ctypes.c_void_p, ctypes.c_uint64, ctypes.POINTER(ctypes.c_uint64), ctypes.c_void_p]
BASE = 0x10000000
if not dbghelp.SymLoadModuleExW(proc, None, os.path.abspath(exe), None, BASE, 0, None, 0):
    sys.exit("SymLoadModuleEx failed")

class SYMBOL_INFOW(ctypes.Structure):
    _fields_ = [("SizeOfStruct", wt.ULONG), ("TypeIndex", wt.ULONG), ("Reserved", ctypes.c_uint64 * 2),
                ("Index", wt.ULONG), ("Size", wt.ULONG), ("ModBase", ctypes.c_uint64), ("Flags", wt.ULONG),
                ("Value", ctypes.c_uint64), ("Address", ctypes.c_uint64), ("Register", wt.ULONG),
                ("Scope", wt.ULONG), ("Tag", wt.ULONG), ("NameLen", wt.ULONG), ("MaxNameLen", wt.ULONG),
                ("Name", ctypes.c_wchar * 512)]

cache = {}
exe_name = os.path.splitext(os.path.basename(exe))[0].lower()

def name(frame):
    if frame in cache:
        return cache[frame]
    mod, _, rva = frame.rpartition("+")
    result = frame
    if exe_name in mod.lower() and rva:
        info = SYMBOL_INFOW()
        info.SizeOfStruct = 88  # sizeof(SYMBOL_INFOW) with a one-character name
        info.MaxNameLen = 511
        disp = ctypes.c_uint64(0)
        if dbghelp.SymFromAddrW(proc, BASE + int(rva, 16), ctypes.byref(disp), ctypes.addressof(info)):
            n = info.Name
            n = re.sub(r"<[^<>]*>", "", re.sub(r"<[^<>]*>", "", n))  # drop generics, two levels
            result = n
    else:
        result = mod.split("\\")[-1]  # system module: just its name
    cache[frame] = result
    return result

threads = {}
stacks = collections.defaultdict(list)
for line in open(prof, encoding="utf-8", errors="replace"):
    parts = line.rstrip("\n").split(" ", 5)
    if parts[0] == "thread" and len(parts) >= 5:
        threads[parts[1]] = (int(parts[4]), float(parts[3]), parts[5] if len(parts) > 5 else "")
    elif parts[0] == "stack" and len(parts) >= 5:
        tid, phase, count = parts[1], parts[2], int(parts[3])
        frames = parts[4].split(";") if len(parts) == 5 else (parts[4] + " " + parts[5]).split(";")
        stacks[tid].append((count, phase, frames))

busiest = sorted(threads, key=lambda t: -threads[t][1])[:threads_wanted]
for tid in busiest:
    samples, cpu, tname = threads[tid]
    total = sum(c for c, _, _ in stacks[tid]) or 1
    self_c, incl = collections.Counter(), collections.Counter()
    phases = collections.Counter()
    for count, phase, frames in stacks[tid]:
        names = [name(f) for f in frames if f]
        if names:
            self_c[names[0]] += count
        for n in set(names):
            incl[n] += count
        phases[phase] += count
    print(f"\n=== thread {tid} {tname!r}: {cpu:.0f} ms CPU, {total} samples")
    print("  phases: " + ", ".join(f"{p} {c * 100 / total:.0f}%" for p, c in phases.most_common(6)))
    print("  self (where samples sit):")
    for n, c in self_c.most_common(top):
        print(f"    {c * 100 / total:5.1f}%  {n[:150]}")
    print("  inclusive (on the stack):")
    for n, c in incl.most_common(top):
        print(f"    {c * 100 / total:5.1f}%  {n[:150]}")
