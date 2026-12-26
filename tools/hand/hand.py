"""远程的手：bash play.sh <名字> start [种子] | look | hover x y | click x y | right x y | drag x1 y1 x2 y2 | key 键名 | wait 秒 | note '……' | stop

每条命令只打印截图路径和这一步游戏里过了几秒。游戏在独立桌面里常驻，一个名字一个进程、一份存档。
"""
from __future__ import annotations

import ctypes
import json
import os
import socket
import subprocess
import sys
import time
import traceback
import uuid
from pathlib import Path

HERE = Path(__file__).resolve().parent
EXE = HERE / "HeavyEnd.exe"
PRIVATE = HERE.parent / (HERE.name + "-private")   # 存档、日志、报错：只给统筹看，不在玩家的目录里
IDLE_MIN = 20
ASK_AFTER = (1, 3)   # 第一场、第三场战斗一结束，先写感想才能接着玩
ASK = "请先写下：这场怎么分胜负、你做了什么、什么没看懂。用 bash play.sh {name} note '……' 交上来（不少于 60 字），交了才能接着玩。"
MIN_NOTE = 60


def home(name: str) -> Path:
    return PRIVATE / name


def shots(name: str) -> Path:
    return HERE / "players" / name


def log_error(name: str, text: str) -> None:
    home(name).mkdir(parents=True, exist_ok=True)
    with open(home(name) / "errors.log", "a", encoding="utf-8") as f:
        f.write(time.strftime("%Y-%m-%d %H:%M:%S ") + text.rstrip() + "\n")


def state(name: str) -> dict:
    p = home(name) / "state.json"
    return json.loads(p.read_text(encoding="utf-8")) if p.exists() else {}


def free_port() -> int:
    s = socket.socket()
    s.bind(("127.0.0.1", 0))
    port = s.getsockname()[1]
    s.close()
    return port


def ask(port: int, cmd: dict, timeout: float = 200) -> dict:
    with socket.create_connection(("127.0.0.1", port), timeout=timeout) as s:
        s.sendall((json.dumps(cmd, ensure_ascii=False) + "\n").encode("utf-8"))
        data = b""
        while not data.endswith(b"\n"):
            chunk = s.recv(65536)
            if not chunk:
                break
            data += chunk
    return json.loads(data.decode("utf-8"))


def alive(name: str) -> int:
    st = state(name)
    if not st:
        return 0
    try:
        with socket.create_connection(("127.0.0.1", st["port"]), timeout=1):
            return st["port"]
    except OSError:
        return 0


# ---------- 常驻：在独立桌面里开游戏，守着它，直到它自己退出 ----------

def serve(name: str, seed: str) -> None:
    import win32event
    import win32process
    import win32service
    import win32gui
    h = home(name)
    sandbox = h / "home"
    for sub in ("Roaming", "Local"):
        (sandbox / sub).mkdir(parents=True, exist_ok=True)
    out = shots(name)
    out.mkdir(parents=True, exist_ok=True)
    port = free_port()
    env = dict(os.environ, APPDATA=str(sandbox / "Roaming"), LOCALAPPDATA=str(sandbox / "Local"),
               USERPROFILE=str(sandbox), NoDefaultCurrentDirectoryInExePath="1")
    args = [EXE, "--resolution", "1280x720", "--disable-vsync", "--fixed-fps", "60", "--audio-driver", "Dummy",
            "--log-file", h / "game.log", "--", "--windowed", "--hand-port", str(port), "--hand-out", out]
    if seed:
        args += ["--seed", seed]
    desk_name = "HE" + uuid.uuid4().hex
    desktop = win32service.CreateDesktop(desk_name, 0, 0x1FF, None)
    try:
        si = win32process.STARTUPINFO()
        si.lpDesktop = desk_name
        proc, thread, pid, _ = win32process.CreateProcess(
            None, subprocess.list2cmdline([str(a) for a in args]), None, None, False, 0x08000000 | 0x00004000, env, str(HERE), si)
        thread.Close()
        (h / "state.json").write_text(json.dumps({"port": port, "pid": pid, "daemon": os.getpid()}), encoding="utf-8")
        user = ctypes.WinDLL("user32")
        user.GetThreadDesktop.restype = ctypes.c_void_p
        stolen, changes, last, peak = [], 0, win32gui.GetForegroundWindow(), 0
        while win32event.WaitForSingleObject(proc, 500) != 0:
            fg = win32gui.GetForegroundWindow()
            if fg != last:
                changes += 1
                last = fg
                if fg:
                    tid, owner = win32process.GetWindowThreadProcessId(fg)
                    if owner == pid:
                        stolen.append(fg)
            try:
                peak = max(peak, win32process.GetProcessMemoryInfo(proc)["PeakWorkingSetSize"])
            except Exception:
                pass
        code = win32process.GetExitCodeProcess(proc)
        (h / "run.json").write_text(json.dumps({"exit": code, "peak_mib": round(peak / 1048576, 1),
            "focus_changes": changes, "stolen": stolen, "ended": time.strftime("%Y-%m-%d %H:%M:%S")}), encoding="utf-8")
        if code or stolen:
            log_error(name, f"游戏退出码 {code}，抢焦点 {stolen}")
        proc.Close()
    finally:
        desktop.CloseDesktop()
        (h / "state.json").unlink(missing_ok=True)


def start(name: str, seed: str) -> int:
    if not alive(name):
        flags = 0x00000008 | 0x00000200 | 0x08000000 | 0x00004000  # 脱离、单独进程组、不开窗口、低优先级
        subprocess.Popen([sys.executable, str(Path(__file__)), "_serve", name, seed], cwd=HERE,
                         creationflags=flags, close_fds=True)
        end = time.monotonic() + 90
        while not alive(name):
            if time.monotonic() > end:
                pid = state(name).get("pid")
                if pid:
                    subprocess.run(["taskkill", "/F", "/PID", str(pid)], capture_output=True)
                log_error(name, "九十秒没开起来，见 game.log；已关掉进程")
                print("游戏没开起来，请告诉主持人。")
                return 1
            time.sleep(0.5)
    return command(name, {"cmd": "look"})


def strip_image(name: str, frames: list) -> str:
    from PIL import Image, ImageDraw, ImageFont
    w, h = 640, 360
    sheet = Image.new("RGB", (w, (h + 28) * len(frames)), "#191717")
    draw = ImageDraw.Draw(sheet)
    font_path = Path(os.environ.get("WINDIR", "C:/Windows")) / "Fonts/msyh.ttc"
    font = ImageFont.truetype(str(font_path), 18) if font_path.exists() else None
    for i, f in enumerate(frames):
        with Image.open(f["shot"]) as im:
            sheet.paste(im.resize((w, h)), (0, i * (h + 28) + 28))
        draw.text((8, i * (h + 28) + 4), f"第 {f['t']} 秒", fill="#f1d59a", font=font)
    path = shots(name) / f"wait-{int(time.time())}.png"
    sheet.save(path)
    return str(path)


def notes(name: str) -> dict:
    p = home(name) / "notes.json"
    return json.loads(p.read_text(encoding="utf-8")) if p.exists() else {"battles": 0, "noted": [], "last_shot": ""}


def save_notes(name: str, n: dict) -> None:
    home(name).mkdir(parents=True, exist_ok=True)
    (home(name) / "notes.json").write_text(json.dumps(n, ensure_ascii=False), encoding="utf-8")


def pending(n: dict) -> int:
    """该写感想却还没写的是第几场（0 表示没有）。"""
    for k in ASK_AFTER:
        if n["battles"] >= k and k not in n["noted"]:
            return k
    return 0


def note(name: str, text: str) -> int:
    n = notes(name)
    k = pending(n)
    if not k:
        print("现在不用写，接着玩就行。")
        return 0
    if len(text.strip()) < MIN_NOTE:
        print(f"还不够，写了 {len(text.strip())} 字，要不少于 {MIN_NOTE} 字。")
        return 1
    d = home(name) / "notes"
    d.mkdir(parents=True, exist_ok=True)
    (d / f"battle-{k}.txt").write_text(time.strftime("%Y-%m-%d %H:%M:%S\n") + text.strip() + "\n", encoding="utf-8")
    n["noted"].append(k)
    save_notes(name, n)
    print("收到，接着玩。")
    if n.get("last_shot"):
        print("截图：" + n["last_shot"])
    return 0


def command(name: str, cmd: dict) -> int:
    port = alive(name)
    if not port:
        print("游戏没开着，先 start。")
        return 1
    n = notes(name)
    if pending(n):
        print(ASK.format(name=name))
        return 1
    try:
        r = ask(port, cmd)
    except Exception:
        log_error(name, f"{cmd} 没回：\n{traceback.format_exc()}")
        print("这一步没做成。")
        return 1
    if "error" in r:
        log_error(name, f"{cmd}：{r['error']}")
        print("这一步没做成：" + r["error"])
        return 1
    if r.get("battle_over"):
        n["battles"] += 1
    n["last_shot"] = str(Path(r["shot"]))
    save_notes(name, n)
    if r.get("strip"):
        print("每秒一帧：" + strip_image(name, r["strip"]))
    print("截图：" + str(Path(r["shot"])))
    print(f"过了 {r['seconds']} 秒")
    if pending(n):
        print(ASK.format(name=name))
    return 0


def main(argv: list) -> int:
    if len(argv) >= 2 and argv[0] == "_serve":
        serve(argv[1], argv[2] if len(argv) > 2 else "")
        return 0
    if len(argv) < 2:
        print(__doc__)
        return 2
    name, verb, rest = argv[0], argv[1], argv[2:]
    if not name.replace("-", "").replace("_", "").isalnum():
        print("名字只能用字母、数字、横线。")
        return 2
    try:
        nums = [float(x) for x in rest] if verb in ("hover", "click", "right", "drag", "wait") else []
    except ValueError:
        print("坐标和秒数要写数字。")
        return 2
    if verb == "start":
        return start(name, rest[0] if rest else "")
    if verb == "note":
        return note(name, " ".join(rest))
    table = {"look": {}, "stop": {},
             "hover": {"x": nums[0], "y": nums[1]} if len(nums) == 2 else None,
             "click": {"x": nums[0], "y": nums[1]} if len(nums) == 2 else None,
             "right": {"x": nums[0], "y": nums[1]} if len(nums) == 2 else None,
             "drag": dict(zip(("x1", "y1", "x2", "y2"), nums)) if len(nums) == 4 else None,
             "key": {"key": rest[0]} if rest else None,
             "wait": {"sec": nums[0]} if len(nums) == 1 else None}
    if verb not in table or table[verb] is None:
        print(__doc__)
        return 2
    return command(name, {"cmd": verb, **table[verb]})


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
