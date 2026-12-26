"""核对图标三处：exe 文件自带的图标、窗口左上角（小图标）、任务栏（大图标）。
从一个干净目录、换掉用户目录、在独立桌面里启动导出的 exe，向它的窗口要图标画成 PNG，和 exe 的图标一起放进输出目录。

    py -3 tools/export/icon_check.py <HeavyEnd.exe 或它所在的目录> [输出目录]
"""
from __future__ import annotations

import shutil
import subprocess
import sys
import tempfile
import time
import uuid
from pathlib import Path

import win32event
import win32con
import win32gui
import win32process
import win32service
import win32ui
from PIL import Image

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1] / "tools/capture"))
from isolated_desktop import sandbox_env  # noqa: E402

WM_GETICON = 0x007F


def icon_png(hicon: int, size: int, path: Path) -> bool:
    if not hicon:
        return False
    hdc = win32ui.CreateDCFromHandle(win32gui.GetDC(0))
    mem = hdc.CreateCompatibleDC()
    bmp = win32ui.CreateBitmap()
    bmp.CreateCompatibleBitmap(hdc, size, size)
    mem.SelectObject(bmp)
    mem.FillSolidRect((0, 0, size, size), 0x00FF00FF)  # 品红垫底，看得出透明边
    win32gui.DrawIconEx(mem.GetSafeHdc(), 0, 0, hicon, size, size, 0, None, win32con.DI_NORMAL)
    info = bmp.GetInfo()
    img = Image.frombuffer("RGB", (info["bmWidth"], info["bmHeight"]), bmp.GetBitmapBits(True), "raw", "BGRX", 0, 1)
    img.save(path)
    mem.DeleteDC()
    return True


def window_icons(exe: Path, out: Path) -> dict:
    room = Path(tempfile.mkdtemp(prefix="icon-"))
    game = room / "game"
    shutil.copytree(exe.parent, game)
    env, holder = sandbox_env(room)
    name = "IC" + uuid.uuid4().hex
    desk = win32service.CreateDesktop(name, 0, 0x1FF, None)
    found = {}
    try:
        si = win32process.STARTUPINFO()
        si.lpDesktop = name
        args = [str(game / exe.name), "--resolution", "1280x720", "--audio-driver", "Dummy", "--", "--windowed", "--no-first"]
        proc, thread, pid, _ = win32process.CreateProcess(None, subprocess.list2cmdline(args), None, None, False,
                                                         0x08000000 | 0x00004000, env, str(game), si)
        thread.Close()
        time.sleep(8)
        try:
            _icons_of(_desktop_windows(name), pid, out, found)
        finally:
            win32process.TerminateProcess(proc, 0)
            win32event.WaitForSingleObject(proc, 5000)
            proc.Close()
    finally:
        desk.CloseDesktop()
        time.sleep(1)
        shutil.rmtree(room, ignore_errors=True)  # 显卡驱动的缓存文件可能还占着一会儿，删不掉的留在临时目录
    return found


def _desktop_windows(name: str) -> list:
    """列出一张私有桌面上的顶层窗口（直接调 user32，pywin32 的封装在没窗口时会报错）。"""
    import ctypes
    from ctypes import wintypes
    user = ctypes.WinDLL("user32", use_last_error=True)
    user.OpenDesktopW.restype = ctypes.c_void_p
    hdesk = user.OpenDesktopW(name, 0, False, 0x0040 | 0x0001)  # DESKTOP_ENUMERATE | READOBJECTS
    hwnds: list = []
    proc = ctypes.WINFUNCTYPE(wintypes.BOOL, wintypes.HWND, wintypes.LPARAM)(lambda h, _l: hwnds.append(h) or True)
    user.EnumDesktopWindows(ctypes.c_void_p(hdesk), proc, 0)
    user.CloseDesktop(ctypes.c_void_p(hdesk))
    return hwnds


def _icons_of(hwnds: list, pid: int, out: Path, found: dict) -> None:
        for h in hwnds:
            if win32process.GetWindowThreadProcessId(h)[1] != pid or not win32gui.IsWindowVisible(h):
                continue
            small = win32gui.SendMessage(h, WM_GETICON, 0, 0) or win32gui.SendMessage(h, WM_GETICON, 2, 0) \
                or win32gui.GetClassLong(h, win32con.GCL_HICONSM)
            big = win32gui.SendMessage(h, WM_GETICON, 1, 0) or win32gui.GetClassLong(h, win32con.GCL_HICON)
            found["title"] = win32gui.GetWindowText(h)
            found["small"] = icon_png(small, 16, out / "window-small-16.png")
            found["big"] = icon_png(big, 32, out / "taskbar-big-32.png")
            break


def main() -> int:
    target = Path(sys.argv[1])
    exe = target / "HeavyEnd.exe" if target.is_dir() else target
    out = Path(sys.argv[2]) if len(sys.argv) > 2 else HERE.parents[1] / ".visual-check/icon"
    out.mkdir(parents=True, exist_ok=True)
    large, small = win32gui.ExtractIconEx(str(exe), 0)
    icon_png(large[0] if large else 0, 48, out / "exe-48.png")
    icon_png(small[0] if small else 0, 16, out / "exe-16.png")
    found = window_icons(exe, out)
    print("exe 图标：", out / "exe-48.png")
    print("窗口：", found)
    sheet = Image.new("RGB", (330, 110), "#191717")
    for i, n in enumerate(["exe-48.png", "exe-16.png", "window-small-16.png", "taskbar-big-32.png"]):
        p = out / n
        if p.exists():
            with Image.open(p) as im:
                sheet.paste(im.resize((64, 64), Image.NEAREST), (10 + i * 80, 20))
    sheet.save(out / "icons.png")
    print("拼图：", out / "icons.png")
    return 0 if found.get("small") and found.get("big") else 1


if __name__ == "__main__":
    sys.exit(main())
