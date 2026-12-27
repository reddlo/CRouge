"""新图进游戏后截图：先重新导入，核对游戏里加载的贴图就是 assets 里的新图，再截商店、架子、图鉴、物品说明、战斗。

    py -3 -B art/src/items/v3/shots.py 批名 编号 [编号 ...] [--all-tiers=编号] [--skip-import]
    --all-tiers=编号  这件在架子上一到四级各放一个（换级看得见）
    --skip-import     同一轮里已经导入过就跳过（贴图校验照跑）

步骤：
1. godot --headless --import 整个工程（不导入的话，画面拿的是 .godot/imported 里的旧缓存）；
2. tex_check.gd 逐张比游戏 load() 到的贴图和 png 文件本身，有一张不一样就失败，不截图；
3. 临时把界面假数据和战斗录像 day3-1 里同格数的物品换成这几件（四个等级轮着用），截 1280×720 和 3840×2160；
4. 不管成败都把假数据还原；截完再核对一次贴图；
5. 截图转成 jpg 放到 art/src/items/v3/shots/<批名>/，另写 swaps.json 记哪张图里哪件是几级。
截完要自己逐张打开看过，再写 README。
"""

import json
import os
import shutil
import subprocess
import sys
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
GODOT = os.environ.get("GODOT", "F:/Tools/Godot/Godot_v4.8-stable_win64/Godot_v4.8-stable_win64_console.exe")
VIEWS = ROOT / "tests/fixtures/views"
BATTLE = ROOT / "tests/fixtures/battles/day3-1.json"
FIXTURES = [VIEWS / "shop.json", VIEWS / "rack.json", VIEWS / "rack-past.json", BATTLE]
PAGES = ["shop", "rack", "rack-past", "seen", "examine"]
RES = ["1280x720", "3840x2160"]
LOW = 0x00004000 if os.name == "nt" else 0


def run(args, **kw):
    env = dict(os.environ, PYTHONIOENCODING="utf-8")
    return subprocess.run(args, cwd=ROOT, env=env, text=True, encoding="utf8", errors="replace",
                          capture_output=True, creationflags=LOW, **kw)


def cells_table():
    out = {}
    for path in (ROOT / "data/items").glob("*.json"):
        for it in json.loads(path.read_text("utf8")):
            out[it["id"]] = (it["name"], int(it["cells"]))
    return out


def tex_check(keys):
    r = run([GODOT, "--headless", "--path", str(ROOT), "-s", "res://art/src/items/v3/tex_check.gd", "--", *keys], timeout=1200)
    lines = [l for l in r.stdout.splitlines() if l.startswith("TEX_")]
    print("\n".join(lines))
    if r.returncode or not any(l.startswith("TEX_OK") for l in lines):
        raise SystemExit("游戏里加载的贴图和 assets 里的 png 对不上，不截图")


def swap(keys, table, all_tiers=()):
    """把假数据里同格数的物品换成新图，返回记录。all_tiers 里的物品在 rack.json 架子上连放四个，一到四级各一。"""
    log = []
    tiers = iter(range(10 ** 6))

    def pick(cells, used):
        for k in keys:
            if table[k][1] == cells and k not in used:
                return k
        return None

    def card(c, where):
        k = keys[len(log) % len(keys)]
        t = next(tiers) % 4
        c.update(id=k, name=table[k][0], tier=t, cells=table[k][1])
        log.append({"where": where, "id": k, "tier": t + 1})

    shop = json.loads((VIEWS / "shop.json").read_text("utf8"))
    for i, g in enumerate(shop["body"]["goods"][: len(keys)]):
        card(g["card"], f"商店货卡 {i + 1}")
    (VIEWS / "shop.json").write_text(json.dumps(shop, ensure_ascii=False), "utf8")
    for name in ("rack.json", "rack-past.json"):
        view = json.loads((VIEWS / name).read_text("utf8"))
        used = set()
        if name == "rack.json":
            for k in all_tiers:
                slots = [c for c in view["shelf"]["items"] + view["bag"]["items"]
                         if int(c["cells"]) == table[k][1] and c["id"] not in keys][:4]
                for t, c in enumerate(slots):
                    c.update(id=k, name=table[k][0], tier=t)
                    log.append({"where": f"rack.json 第 {c.get('cell', '背包')} 格（四级排开）", "id": k, "tier": t + 1})
                used.add(k)
        for part in (view["shelf"]["items"], view["bag"]["items"]):
            for c in part:
                if c["id"] in keys:
                    continue
                k = pick(int(c["cells"]), used)
                if k:
                    used.add(k)
                    t = next(tiers) % 4
                    c.update(id=k, name=table[k][0], tier=t)
                    log.append({"where": f"{name} 架子或背包 第 {c.get('cell', '?')} 格", "id": k, "tier": t + 1})
        (VIEWS / name).write_text(json.dumps(view, ensure_ascii=False), "utf8")
    battle = json.loads(BATTLE.read_text("utf8"))
    cells = {r["o"]: r["x"].get("cells") for r in battle["log"] if r["k"] == "开场"}
    used, plan = set(), {}
    for old, c in cells.items():
        k = pick(c, used)
        if k:
            used.add(k)
            plan[old] = (k, next(tiers) % 4)
    for side in ("me", "foe"):
        for it in battle[side]["items"]:
            if it["id"] in plan:
                k, t = plan[it["id"]]
                it.update(id=k, tier=t)
                log.append({"where": f"战斗 {'我方' if side == 'me' else '对方'} 第 {it.get('cell')} 格", "id": k, "tier": t + 1})
    for r in battle["log"]:
        if r["k"] == "开场" and r["o"] in plan:
            r["o"], r["lv"] = plan[r["o"]]
    BATTLE.write_text(json.dumps(battle, ensure_ascii=False), "utf8")
    return log


def capture(out):
    for res in RES:
        r = run([sys.executable, "tests/view/screens/capture.py", res, *PAGES], timeout=600)
        if "通过" not in r.stdout:
            raise SystemExit(r.stdout[-2000:] + r.stderr[-2000:])
        r = run([sys.executable, "tests/view/battle/isolated_desktop.py", res, "blind3", "--label", "shots"], timeout=600)
        if r.returncode:
            raise SystemExit(r.stdout[-2000:] + r.stderr[-2000:])
        for page in PAGES:
            Image.open(ROOT / f"tests/view/screens/.visual-check/{res}/{page}.png").convert("RGB").save(
                out / f"{res}-{page}.jpg", quality=90)
        for n in ("1-1", "3-1", "4-1", "6-3"):
            src = ROOT / f"tests/view/battle/.visual-check/shots/{res}/blind3/{n}.png"
            if src.exists():
                Image.open(src).convert("RGB").save(out / f"{res}-battle-{n}.jpg", quality=90)


def main():
    if len(sys.argv) < 3:
        raise SystemExit(__doc__)
    args = sys.argv[1:]
    skip = "--skip-import" in args
    tiers = [a.split("=", 1)[1] for a in args if a.startswith("--all-tiers=")]
    args = [a for a in args if not a.startswith("--")]
    name, keys = args[0], args[1:]
    table = cells_table()
    out = HERE / "shots" / name
    out.mkdir(parents=True, exist_ok=True)
    if not skip:
        print("重新导入工程")
        run([GODOT, "--headless", "--path", str(ROOT), "--import"], timeout=1800)
    tex_check(keys)
    backup = {p: p.read_bytes() for p in FIXTURES}
    try:
        log = swap(keys, table, tiers)
        capture(out)
    finally:
        for p, data in backup.items():
            p.write_bytes(data)
    tex_check(keys)
    (out / "swaps.json").write_text(json.dumps(log, ensure_ascii=False, indent=1), "utf8")
    print("截图在", out, "，换了", len(log), "处；逐张打开看过再写 README")


if __name__ == "__main__":
    main()
