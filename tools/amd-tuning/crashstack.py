"""Names the victory.exe frames of the last stack printed in a log.
Usage: python -I crashstack.py <log> <victory.exe>"""
import ctypes, ctypes.wintypes as wt, os, re, sys

log, exe = sys.argv[1], sys.argv[2]
lines = open(log, encoding="utf-8", errors="replace").read().splitlines()
frames = []
for line in reversed(lines):
    m = re.search(r"#(\d+)\s+(\S+)\+0x([0-9a-f]+)", line)
    if m:
        frames.append((int(m.group(1)), m.group(2), int(m.group(3), 16)))
    elif frames:
        break
frames.sort()

dbghelp = ctypes.WinDLL("dbghelp")
proc = ctypes.c_void_p(0x4321)
dbghelp.SymSetOptions(0x2 | 0x10)
dbghelp.SymInitializeW(proc, ctypes.c_wchar_p(os.path.dirname(os.path.abspath(exe))), False)
dbghelp.SymLoadModuleExW.restype = ctypes.c_uint64
dbghelp.SymLoadModuleExW.argtypes = [ctypes.c_void_p, wt.HANDLE, ctypes.c_wchar_p, ctypes.c_wchar_p,
                                     ctypes.c_uint64, wt.DWORD, ctypes.c_void_p, wt.DWORD]
dbghelp.SymFromAddrW.argtypes = [ctypes.c_void_p, ctypes.c_uint64, ctypes.POINTER(ctypes.c_uint64), ctypes.c_void_p]
BASE = 0x10000000
dbghelp.SymLoadModuleExW(proc, None, os.path.abspath(exe), None, BASE, 0, None, 0)

class SYMBOL_INFOW(ctypes.Structure):
    _fields_ = [("SizeOfStruct", wt.ULONG), ("TypeIndex", wt.ULONG), ("Reserved", ctypes.c_uint64 * 2),
                ("Index", wt.ULONG), ("Size", wt.ULONG), ("ModBase", ctypes.c_uint64), ("Flags", wt.ULONG),
                ("Value", ctypes.c_uint64), ("Address", ctypes.c_uint64), ("Register", wt.ULONG),
                ("Scope", wt.ULONG), ("Tag", wt.ULONG), ("NameLen", wt.ULONG), ("MaxNameLen", wt.ULONG),
                ("Name", ctypes.c_wchar * 512)]

for n, mod, rva in frames:
    text = f"{mod}+{rva:#x}"
    if mod.lower().startswith("victory"):
        info = SYMBOL_INFOW()
        info.SizeOfStruct = 88  # sizeof(SYMBOL_INFOW) with a one-character name
        info.MaxNameLen = 511
        disp = ctypes.c_uint64(0)
        if dbghelp.SymFromAddrW(proc, BASE + rva, ctypes.byref(disp), ctypes.addressof(info)):
            text = re.sub(r"<[^<>]*>", "", re.sub(r"<[^<>]*>", "", info.Name))
    print(f"#{n:<2} {text[:160]}")
