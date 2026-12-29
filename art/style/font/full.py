"""全字库：GB2312 全部汉字加项目里实际用到的字符，写到 art/style/font/CRougeCut-full.ttf。

用法：python full.py    （需要 fontTools、shapely；约一分钟，8 个进程）
"""
import importlib.util
import multiprocessing as mp
import re
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
# 上一层也有个 build.py，按路径装，免得子进程装错。
_spec = importlib.util.spec_from_file_location("font_build", HERE / "build.py")
build = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(build)


def charset():
    chars = set(build.CHARS)
    for hi in range(0xA1, 0xF8):
        for lo in range(0xA1, 0xFF):
            try:
                chars.add(bytes([hi, lo]).decode("gb2312"))
            except UnicodeDecodeError:
                pass
    chars.update(chr(c) for c in range(0x20, 0x7F))
    for folder, exts in (("data", {".json"}), ("src", {".gd", ".tscn"})):
        for path in (ROOT / folder).rglob("*"):
            if path.suffix in exts:
                chars.update(path.read_text(encoding="utf-8", errors="ignore"))
    return "".join(sorted(c for c in chars if not re.match(r"[\s]", c) or c in " \u3000"))


def one(cp):
    font, gs, cm = one.ctx
    glyph = build.carve(gs[cm[cp] if cp else ".notdef"], gs, cp)
    return cp, glyph


def init():
    font = build.TTFont(build.os.environ.get("NOTO_SC", "C:/Windows/Fonts/NotoSansSC-VF.ttf"))
    one.ctx = (font, font.getGlyphSet(location={"wght": 900}), font.getBestCmap())


def main():
    font = build.TTFont(build.os.environ.get("NOTO_SC", "C:/Windows/Fonts/NotoSansSC-VF.ttf"))
    known = font.getBestCmap()
    chars = [c for c in charset() if ord(c) in known]
    build.CHARS = "".join(chars)
    with mp.Pool(8, init) as pool:
        ready = dict(pool.map(one, [0, *map(ord, chars)], 64))
    build.carve = lambda _glyph, _gs, cp: ready[cp]
    build.HERE = ROOT / "assets" / "font"
    build.generate()
    print(f"{len(chars)} 字，{(build.HERE / 'CRougeCut.ttf').stat().st_size // 1024} KB")


if __name__ == "__main__":
    main()
