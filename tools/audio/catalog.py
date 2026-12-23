"""从美术清单读取声音，统一路径和响度口径。"""
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[2]
RATE = 44100
FADE = round(.005 * RATE)
FOLDERS = {"sfx": "sfx", "amb": "ambience", "mus": "music"}


def items():
    doc = (ROOT / "docs/art/asset-list.md").read_text(encoding="utf-8")
    section = doc.split("## 2. 声音", 1)[1].split("## 3.", 1)[0]
    rows = re.findall(r"^\| `(\w+)` \| ([\d.]+) s \| ([是非否])[^|]*\|.*?\| (P[01])", section, re.M)
    if len(set(row[0] for row in rows)) != len(rows) or len(rows) != 21:
        raise ValueError("清单应有 21 个不同的声音，请检查清单及解析格式")
    for name, seconds, loop, priority in sorted(rows, key=lambda row: row[3]):
        folder = FOLDERS[name.split("_")[0]]
        path = ROOT / "visual/assets/audio" / folder / (name + ".wav")
        yield path, float(seconds), loop == "是", priority


def target(name):
    if name.startswith("amb_"):
        return "rms", -30
    if name.startswith("mus_"):
        return "rms", -26
    if name.startswith("sfx_option_") or name == "sfx_line":
        return "peak", -24
    return "peak", -3 if name in ("sfx_strike", "sfx_fall") else -6
