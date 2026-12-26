"""Windows only. Requires pywin32. Never switch to the capture desktop."""
import ctypes, os, shutil, tempfile, sys, time, uuid, subprocess
from pathlib import Path
import win32gui, win32process, win32service, win32event

root = Path(__file__).resolve().parents[3]
engine = Path(os.getenv("CROUGE_GODOT") or shutil.which("godot") or
              Path(root.anchor)/"Tools/Godot/Godot_v4.8-stable_win64/Godot_v4.8-stable_win64.exe")
out = Path(__file__).resolve().parent / '.visual-check'

def isolated(cwd, args):
    env = dict(os.environ, NoDefaultCurrentDirectoryInExePath="1")
    with tempfile.TemporaryDirectory(dir=out) as sandbox:
        env["APPDATA"] = sandbox
        run_desktop(cwd, args, env)

def run_desktop(cwd, args, env):
    before = win32gui.GetForegroundWindow()
    name = 'CR' + uuid.uuid4().hex
    desktop = win32service.CreateDesktop(name, 0, 0x1ff, None)
    startup = win32process.STARTUPINFO()
    startup.lpDesktop = name
    try:
        proc, thread, pid, _ = win32process.CreateProcess(None, subprocess.list2cmdline(args), None, None,
            False, 0x08000000, env, str(cwd), startup)
        thread.Close()
        try:
            monitor(desktop, name, proc, pid, before)
        finally:
            if win32event.WaitForSingleObject(proc, 0) != 0:
                win32process.TerminateProcess(proc, 1)
                win32event.WaitForSingleObject(proc, 2000)
            proc.Close()
    finally:
        desktop.CloseDesktop()

def monitor(desktop, name, proc, pid, before):
    # 只检查本次 Godot 及其独立桌面上的窗口，不要求用户保持焦点不变。
    observed = {before}
    stolen = set()
    user = ctypes.WinDLL("user32", use_last_error=True)
    user.GetThreadDesktop.restype = ctypes.c_void_p
    verified = False
    def desktop_name(tid):
        desk = ctypes.c_void_p(user.GetThreadDesktop(tid))
        label = ctypes.create_unicode_buffer(256)
        needed = ctypes.c_uint()
        if desk:
            user.GetUserObjectInformationW(desk, 2, label, ctypes.sizeof(label), ctypes.byref(needed))
        return label.value
    def observe():
        hwnd = win32gui.GetForegroundWindow()
        if hwnd and hwnd not in observed:
            tid, owner = win32process.GetWindowThreadProcessId(hwnd)
            if owner == pid or desktop_name(tid) == name:
                stolen.add(hwnd)
        observed.add(hwnd)
        return hwnd
    deadline = time.monotonic() + 60
    count = peak = 0
    while True:
        observe()
        if not verified:
            try:
                verified = any(win32process.GetWindowThreadProcessId(h)[1] == pid
                               for h in desktop.EnumDesktopWindows())
            except win32gui.error as exc:
                if exc.winerror:
                    raise
        count += 1
        if count % 8 == 0:
            peak = max(peak,win32process.GetProcessMemoryInfo(proc)['PeakWorkingSetSize'])
        if win32event.WaitForSingleObject(proc, 2) == 0:
            break
        if time.monotonic() > deadline:
            raise TimeoutError()
    time.sleep(.15)
    observe()
    print('peak working set MiB', round(peak/1048576,1))
    print('test_foreground', bool(stolen), 'samples', count, 'exit', win32process.GetExitCodeProcess(proc))
    print("private desktop", verified)
    if not verified or stolen or win32process.GetExitCodeProcess(proc):
        raise RuntimeError('foreground changed or process failed')


def main():
    from PIL import Image
    cwd = root
    if "--bundle" in sys.argv:
        cwd = out / (out / "preview.txt").read_text(encoding="utf8")
        sys.argv.remove("--bundle")
    mode = sys.argv[1]
    size = mode.split("-")[0]
    folder = out/mode
    folder.mkdir(exist_ok=True, parents=True)
    log = folder/"proof.log"
    isolated(cwd,[engine,"--disable-vsync","--fixed-fps","60","--audio-driver","Dummy","--borderless","--resolution","480x270",
                   "--log-file",log,"--quit-after","500","-s","res://tests/view/screens/smoke.gd",
                   "--","@"+str(folder),*sys.argv[2:]])
    trace = log.read_text(encoding="utf8")
    print(trace)
    if "ERROR" in trace or "PASS" not in trace:
        raise RuntimeError("检查未完成")
    for f in folder.glob("*.png"):
        with Image.open(f) as im:
            assert im.size == tuple(map(int,size.split("x"))), im.size


if __name__ == "__main__":
    main()
