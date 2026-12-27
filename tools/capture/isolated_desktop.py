"""在独立 Windows 桌面里跑一个进程：不弹到用户桌面、不抢焦点、不模拟鼠标键盘。

只给 Windows，需要 pywin32。别的脚本这样用：

    from isolated_desktop import run_isolated
    info = run_isolated(cwd, [exe, ...], timeout=180)   # 出错抛 RuntimeError

返回 {"exit", "peak_mib", "samples", "focus": {...}, "seconds"}。
焦点审计：运行期间前台窗口每变一次都查是谁的；只要变成本进程或这张私有桌面上的窗口，就算抢焦点，报错。
用户自己切别的程序不算。
"""
from __future__ import annotations

import ctypes
import os
import subprocess
import tempfile
import time
import uuid
from pathlib import Path

import win32event
import win32gui
import win32process
import win32service

CREATE_NO_WINDOW = 0x08000000
BELOW_NORMAL = 0x00004000  # 主人在用这台电脑：批量进程一律低优先级
DESKTOP_ALL = 0x1FF


def sandbox_env(base: Path | None, real_data: bool = False) -> tuple[dict, tempfile.TemporaryDirectory | None]:
    """换掉用户目录（APPDATA、LOCALAPPDATA、USERPROFILE），存档写进临时目录，用完即删。"""
    env = dict(os.environ, NoDefaultCurrentDirectoryInExePath="1")
    if real_data:
        return env, None
    holder = tempfile.TemporaryDirectory(dir=base, prefix="sandbox-")
    home = Path(holder.name)
    for key, sub in (("APPDATA", "Roaming"), ("LOCALAPPDATA", "Local"), ("USERPROFILE", "")):
        path = home / sub if sub else home
        path.mkdir(parents=True, exist_ok=True)
        env[key] = str(path)
    return env, holder


class FocusAudit:
    def __init__(self, desktop_name: str, pid: int):
        self.name = desktop_name
        self.pid = pid
        self.before = win32gui.GetForegroundWindow()
        self.observed = {self.before}
        self.stolen: set[int] = set()
        self.started = time.monotonic()
        self.changes: list[dict] = []  # 前台每换一次记一条：第几秒、窗口句柄、属于哪个进程、是不是我们抢的
        self._last = self.before
        self.user = ctypes.WinDLL("user32", use_last_error=True)
        self.user.GetThreadDesktop.restype = ctypes.c_void_p

    def _desktop_of(self, tid: int) -> str:
        desk = ctypes.c_void_p(self.user.GetThreadDesktop(tid))
        label = ctypes.create_unicode_buffer(256)
        needed = ctypes.c_uint()
        if desk:
            self.user.GetUserObjectInformationW(desk, 2, label, ctypes.sizeof(label), ctypes.byref(needed))
        return label.value

    def observe(self) -> int:
        hwnd = win32gui.GetForegroundWindow()
        if hwnd != self._last:
            ours = False
            owner = 0
            if hwnd:
                tid, owner = win32process.GetWindowThreadProcessId(hwnd)
                ours = owner == self.pid or self._desktop_of(tid) == self.name
                if ours:
                    self.stolen.add(hwnd)
            if len(self.changes) < 200:
                self.changes.append({"t": round(time.monotonic() - self.started, 2), "hwnd": hwnd,
                                     "pid": owner, "ours": ours})
            self._last = hwnd
        self.observed.add(hwnd)
        return hwnd

    def report(self, after: int) -> dict:
        return {"before": self.before, "after": after, "changes": len(self.changes),
                "replaced": bool(self.before) and after != self.before,
                "log": self.changes, "stolen": sorted(self.stolen)}


WS_LOG: list = []  # 每半秒一条（第几秒, 工作集 MiB, 提交 MiB），run_isolated 结束时放进返回值


def _monitor(proc, audit: FocusAudit, timeout: float) -> tuple[float, int]:
    deadline = time.monotonic() + timeout
    start = time.monotonic()
    count = 0
    peak = 0
    WS_LOG.clear()
    while True:
        audit.observe()
        count += 1
        if count % 8 == 0:
            try:
                info = win32process.GetProcessMemoryInfo(proc)
                peak = max(peak, info["PeakWorkingSetSize"])
                if count % 64 == 0:
                    WS_LOG.append((round(time.monotonic() - start, 1), round(info["WorkingSetSize"] / 1048576, 1),
                                   round(info["PagefileUsage"] / 1048576, 1)))
            except Exception:  # 进程刚退出时拿不到，下面再取一次
                pass
        if win32event.WaitForSingleObject(proc, 2) == 0:
            break
        if time.monotonic() > deadline:
            win32process.TerminateProcess(proc, 1)
            raise TimeoutError(f"超过 {timeout} 秒没结束，已强制关掉")
    try:
        peak = max(peak, win32process.GetProcessMemoryInfo(proc)["PeakWorkingSetSize"])
    except Exception:
        pass
    return peak / 1048576, count


def wait_for_foreground(limit: float = 120) -> int:
    """在独立桌面之外等到有一个前台窗口（不去动任何窗口），回它的句柄；等不到回 0。"""
    end = time.monotonic() + limit
    while True:
        hwnd = win32gui.GetForegroundWindow()
        if hwnd or time.monotonic() >= end:
            return hwnd
        time.sleep(1)


def run_isolated(cwd: Path, args: list, env: dict | None = None, timeout: float = 180) -> dict:
    """在一张新建的私有桌面上跑 args，等它结束。抢了焦点或退出码非零都抛 RuntimeError。"""
    env = env or dict(os.environ, NoDefaultCurrentDirectoryInExePath="1")
    name = "CR" + uuid.uuid4().hex
    desktop = win32service.CreateDesktop(name, 0, DESKTOP_ALL, None)
    started = time.monotonic()
    try:
        startup = win32process.STARTUPINFO()
        startup.lpDesktop = name
        proc, thread, pid, _ = win32process.CreateProcess(
            None, subprocess.list2cmdline([str(a) for a in args]), None, None,
            False, CREATE_NO_WINDOW | BELOW_NORMAL, env, str(cwd), startup)
        thread.Close()
        audit = FocusAudit(name, pid)
        try:
            peak, samples = _monitor(proc, audit, timeout)
            time.sleep(0.15)
            after = audit.observe()
            code = win32process.GetExitCodeProcess(proc)
        finally:
            if win32event.WaitForSingleObject(proc, 0) != 0:
                win32process.TerminateProcess(proc, 1)
                win32event.WaitForSingleObject(proc, 2000)
            proc.Close()
    finally:
        desktop.CloseDesktop()
    info = {"exit": code, "peak_mib": round(peak, 1), "samples": samples, "ws_log": list(WS_LOG),
            "focus": audit.report(after), "seconds": round(time.monotonic() - started, 2)}
    if not audit.before:
        # 没有前台窗口（锁屏、远程会话断开、服务里跑）：没法比「前后是否一样」，
        # 但「前台是否落到本进程或私有桌面的窗口上」照查不误。
        info["focus"]["note"] = "开始时没有前台窗口，只查了有没有落到本进程上"
    if audit.stolen:
        raise RuntimeError(f"抢了焦点：{info}")
    if code:
        raise RuntimeError(f"进程退出码 {code}：{info}")
    return info


def overview(folder: Path, pattern: str = "*.png", per_sheet: int = 12) -> list[Path]:
    """把一个文件夹的截图拼成总览图，每张 12 格，文件名写在格子下面。"""
    from PIL import Image, ImageDraw
    files = sorted(p for p in folder.glob(pattern) if not p.name.startswith("overview_"))
    sheets = []
    for start in range(0, len(files), per_sheet):
        sheet = Image.new("RGB", (1440, 1200), "#191717")
        draw = ImageDraw.Draw(sheet)
        for i, path in enumerate(files[start:start + per_sheet]):
            x, y = i % 3 * 480, i // 3 * 300
            with Image.open(path) as im:
                im.thumbnail((480, 270), Image.Resampling.LANCZOS)
                sheet.paste(im, (x, y))
            draw.text((x + 8, y + 276), path.stem, fill="#f1d59a")
        target = folder / f"overview_{start // per_sheet + 1:02}.jpg"
        sheet.save(target, quality=92)
        sheets.append(target)
    return sheets
