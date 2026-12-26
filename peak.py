"""Run a program and append its peak memory (peak working set, KiB) to a file.

Usage: peak.py OUT_FILE PROGRAM [ARGS...]. Windows only.
"""
import ctypes
import subprocess
import sys
from ctypes import wintypes


class Counters(ctypes.Structure):
    """PROCESS_MEMORY_COUNTERS"""
    _fields_ = [("cb", wintypes.DWORD), ("PageFaultCount", wintypes.DWORD)] + [
        (name, ctypes.c_size_t) for name in (
            "PeakWorkingSetSize", "WorkingSetSize",
            "QuotaPeakPagedPoolUsage", "QuotaPagedPoolUsage",
            "QuotaPeakNonPagedPoolUsage", "QuotaNonPagedPoolUsage",
            "PagefileUsage", "PeakPagefileUsage")]


process = subprocess.Popen(sys.argv[2:])
code = process.wait()
counters = Counters(cb=ctypes.sizeof(Counters))
# Popen keeps the handle open, so the counters outlive the process
ok = ctypes.windll.psapi.GetProcessMemoryInfo(
    wintypes.HANDLE(int(process._handle)), ctypes.byref(counters), counters.cb)
assert ok, "GetProcessMemoryInfo failed"
with open(sys.argv[1], "a") as out:
    print(counters.PeakWorkingSetSize // 1024, file=out)
sys.exit(code)
