"""只在私有 Windows 桌面启动 Godot；图、日志、用户数据都留在测试目录。

py -3 -B tests/view/battle/isolated_desktop.py 1280x720 key
py -3 -B tests/view/battle/isolated_desktop.py 1920x1080 profile
"""
import argparse
import ctypes
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import time
import uuid

import win32event
import win32gui
import win32process
import win32service
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
OUT = HERE / ".visual-check"
EXE = Path(os.getenv("CROUGE_GODOT") or shutil.which("godot") or
           Path(ROOT.anchor) / "Tools/Godot/Godot_v4.8-stable_win64/Godot_v4.8-stable_win64.exe")


def watch(handle, pid, name):
    user = ctypes.WinDLL("user32", use_last_error=True)
    user.GetThreadDesktop.restype = ctypes.c_void_p
    seen, stolen = set(), set()
    deadline = time.monotonic() + float(os.environ.get("CAPTURE_DEADLINE", "55"))   # 分段量（parts）一次放几整场，要长一点
    checks = 0
    peak = 0
    while True:
        hwnd = win32gui.GetForegroundWindow()
        if hwnd and hwnd not in seen:
            tid, owner = win32process.GetWindowThreadProcessId(hwnd)
            desk = ctypes.c_void_p(user.GetThreadDesktop(tid))
            label = ctypes.create_unicode_buffer(256)
            needed = ctypes.c_uint()
            user.GetUserObjectInformationW(desk, 2, label, ctypes.sizeof(label), ctypes.byref(needed))
            if owner == pid or label.value == name:
                stolen.add(hwnd)
            seen.add(hwnd)
        checks += 1
        if checks % 20 == 0:
            peak = max(peak, win32process.GetProcessMemoryInfo(handle)["PeakWorkingSetSize"])
        if win32event.WaitForSingleObject(handle, 2) == 0:
            break
        if time.monotonic() > deadline:
            win32process.TerminateProcess(handle, 1)
            raise TimeoutError("截图超时")
    code = win32process.GetExitCodeProcess(handle)
    print(f"私有桌面 {checks} 次检查，前台命中 {len(stolen)}，峰值 {peak/1048576:.1f} MiB，退出 {code}")
    if stolen or code:
        raise RuntimeError("前台审计失败或 Godot 非正常退出")


def isolated(args):
    name = "HeavyBattle" + uuid.uuid4().hex
    desktop = win32service.CreateDesktop(name, 0, 0x1ff, None)
    try:
        with tempfile.TemporaryDirectory(dir=OUT) as sandbox:
            env = dict(os.environ, APPDATA=sandbox, NoDefaultCurrentDirectoryInExePath="1")
            startup = win32process.STARTUPINFO()
            startup.lpDesktop = name
            flags = subprocess.CREATE_NO_WINDOW | subprocess.BELOW_NORMAL_PRIORITY_CLASS
            proc, thread, pid, _ = win32process.CreateProcess(
                None, subprocess.list2cmdline(args), None, None, False, flags, env, str(ROOT), startup)
            try:
                watch(proc, pid, name)
            finally:
                thread.Close()
                proc.Close()
    finally:
        desktop.CloseDesktop()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("resolution")
    parser.add_argument("suite", nargs="?", default="key")
    parser.add_argument("--label", default="screen")
    parser.add_argument("--large", action="store_true")
    parser.add_argument("--still", action="store_true")
    args = parser.parse_args()
    w, h = map(int, args.resolution.split("x"))
    folder = OUT / args.label / args.resolution / args.suite
    folder.mkdir(parents=True, exist_ok=True)
    log = folder / "godot.log"
    window = "480x270" if w > 1920 or h > 1080 or args.suite == "profile" else args.resolution
    isolated([EXE, "--audio-driver", "Dummy", "--disable-vsync", "--borderless", "--resolution",
              window, "--log-file", log, "-s", "tests/view/battle/capture.gd",
              "--", folder, args.suite, "large" if args.large else "normal",
              "still" if args.still else "full", args.resolution, "--data", folder / "saves"])
    trace = log.read_text(encoding="utf8")
    print(trace[:2200])
    if "CAPTURE_PASS" not in trace or "ERROR" in trace or "WARNING" in trace:
        raise RuntimeError(f"请检查 {log}")
    files = sorted(path for path in folder.glob("*.png") if f"{path.stem} (" in trace)
    if args.suite in ("sweep", "sweep-a", "sweep-b"):
        if "SWEEP_PASS" not in trace:
            raise RuntimeError("未完成动作绘制")
    elif not files and args.suite != "profile":
        raise RuntimeError("没有截图")
    for path in files:
        with Image.open(path) as picture:
            if picture.size != (w, h):
                raise RuntimeError(f"{path} 分辨率错误 {picture.size}")
    print(f"{len(files)} 张，{folder}")


if __name__ == "__main__":
    main()
