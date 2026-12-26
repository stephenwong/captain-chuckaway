"""Runs one art script on Windows, and stops it before it can use up the computer's memory. tools/blender.sh uses it.

Windows cannot limit a program's memory from the command line, so this does it from the inside, in three ways:
    LIMIT is the most that the script may ask for. Windows refuses anything above it.
    MOST is the most that it may really use, which is less than it asks for.
    LOWEST is how much has to stay free for everything else.
It also stops the script when tools/blender.sh is cancelled, because Windows would let it run on.
"""
import ctypes
import os
import runpy
import sys
import threading
import time
from ctypes import wintypes

GB = 1 << 30
LIMIT = 9 * GB          # a character asks for about 7 GB, but only uses a little over 4
MOST = 5.5 * GB
LOWEST = 1.2 * GB
START = 5.5 * GB        # what has to be free before it starts


class Memory(ctypes.Structure):
    _fields_ = [('size', wintypes.DWORD), ('load', wintypes.DWORD)] + [
        (n, ctypes.c_uint64) for n in ('total', 'free', 'all_pages', 'free_pages', 'all_virtual', 'free_virtual', 'extended')]


class Limits(ctypes.Structure):
    """JOBOBJECT_EXTENDED_LIMIT_INFORMATION"""
    _fields_ = [('process_time', ctypes.c_int64), ('job_time', ctypes.c_int64), ('flags', wintypes.DWORD),
                ('least_used', ctypes.c_size_t), ('most_used', ctypes.c_size_t), ('processes', wintypes.DWORD),
                ('affinity', ctypes.c_size_t), ('priority', wintypes.DWORD), ('scheduling', wintypes.DWORD),
                ('io', ctypes.c_uint64 * 6), ('process_memory', ctypes.c_size_t), ('job_memory', ctypes.c_size_t),
                ('peak_process', ctypes.c_size_t), ('peak_job', ctypes.c_size_t)]


class Used(ctypes.Structure):
    """PROCESS_MEMORY_COUNTERS"""
    _fields_ = [('size', wintypes.DWORD), ('faults', wintypes.DWORD)] + [
        (n, ctypes.c_size_t) for n in ('peak', 'now', 'a', 'b', 'c', 'd', 'pages', 'peak_pages')]


KERNEL = ctypes.WinDLL('kernel32', use_last_error=True)
KERNEL.CreateJobObjectW.restype = KERNEL.GetCurrentProcess.restype = KERNEL.GetStdHandle.restype = wintypes.HANDLE
KERNEL.K32GetProcessMemoryInfo.argtypes = [wintypes.HANDLE, ctypes.c_void_p, wintypes.DWORD]
KERNEL.PeekNamedPipe.argtypes = [wintypes.HANDLE] + [ctypes.c_void_p, wintypes.DWORD] + [ctypes.c_void_p] * 3
KERNEL.SetInformationJobObject.argtypes = [wintypes.HANDLE, ctypes.c_int, ctypes.c_void_p, wintypes.DWORD]
KERNEL.QueryInformationJobObject.argtypes = [wintypes.HANDLE, ctypes.c_int, ctypes.c_void_p, wintypes.DWORD, ctypes.c_void_p]
KERNEL.AssignProcessToJobObject.argtypes = [wintypes.HANDLE, wintypes.HANDLE]


def free():
    m = Memory(size=ctypes.sizeof(Memory)); KERNEL.GlobalMemoryStatusEx(ctypes.byref(m)); return m.free


def used():
    u = Used(size=ctypes.sizeof(Used)); KERNEL.K32GetProcessMemoryInfo(KERNEL.GetCurrentProcess(), ctypes.byref(u), u.size); return u


def cancelled():
    """tools/blender.sh holds the other end of the input open for as long as it runs"""
    return not KERNEL.PeekNamedPipe(KERNEL.GetStdHandle(-10), None, 0, None, None, None) and ctypes.get_last_error() == 109


def limit():
    """puts this program in a box that Windows will not let grow past LIMIT"""
    box = KERNEL.CreateJobObjectW(None, None); rules = Limits(flags=0x200, job_memory=LIMIT)     # 0x200: limit the job's memory
    if not (KERNEL.SetInformationJobObject(box, 9, ctypes.byref(rules), ctypes.sizeof(rules))
            and KERNEL.AssignProcessToJobObject(box, KERNEL.GetCurrentProcess())):
        sys.exit(f'Windows would not set a memory limit: {ctypes.WinError(ctypes.get_last_error())}')
    return box


def watch():
    while True:         # often, because a script can take a gigabyte in a third of a second
        left, mine = free(), used().now
        if left < LOWEST or mine > MOST:
            print(f'Stopped, because it used {mine / GB:.1f} GB of memory and Windows had {left / GB:.1f} GB left.', file=sys.stderr, flush=True)
            os._exit(1)
        if cancelled():
            os._exit(1)
        time.sleep(.05)


def main():
    if free() < START:
        sys.exit(f'Only {free() / GB:.1f} GB of memory is free in Windows, and this needs {START / GB:.1f} GB. Close something first.')
    box = limit(); threading.Thread(target=watch, daemon=True).start(); began = time.monotonic()
    sys.argv = sys.argv[1:]; sys.path[0] = os.path.dirname(sys.argv[0]); runpy.run_path(sys.argv[0], run_name='__main__')
    asked = Limits(); KERNEL.QueryInformationJobObject(box, 9, ctypes.byref(asked), ctypes.sizeof(asked), None)
    print(f'Done in {time.monotonic() - began:.0f} seconds. It used up to {used().peak / GB:.1f} GB of memory, and asked for {asked.peak_job / GB:.1f} GB.')


if __name__ == '__main__':
    main()
