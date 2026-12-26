"""居民登记表。母版坐标 1024 方，成品坐标 1440 方。"""

from dataclasses import dataclass
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
STYLE = ROOT / "art/style"
OUT = ROOT / "assets/art/characters"
POSES = HERE / "poses"
SHEET = HERE / "sheets/leads"
SIZE = 1440
sys.path.insert(0, str(STYLE))

from PIL import Image
from press import P, K, box, localize, make, put, raster, shade, silhouette
from residents import NAMES
from burden import low, heave, omit, leaving, taller, close_ranks, send_off
from suspended import hang, reach, shrink, swing_away, pour, plug, parting
from sealed import lean_in, cinch, turn_back

MOODS = {"平常": "idle", "起劲": "eager", "受挫": "upset", "说谎": "lie", "告别": "farewell"}


@dataclass(frozen=True)
class Resident:
    name: str
    key: str
    master: str
    new: dict
    facing: tuple
    anchors: tuple


CAST = (
    Resident("垫子", "dianzi", "wedge", dict(eager=heave, lie=omit, farewell=leaving),
             ("left", "up", "down", "right", "left"),
             ((500, 679), (502, 690), (418, 679), (644, 710), (164, 685))),
    Resident("一堆", "yidui", "heap", dict(eager=taller, lie=close_ranks, farewell=send_off),
             ("right", "up", "left", "inward", "right"),
             ((441, 890), (466, 955), (473, 874), (360, 894), (412, 901))),
    Resident("倒倒", "daodao", "dangling", dict(eager=reach, lie=shrink, farewell=swing_away),
             ("down", "left", "right", "inward", "left"),
             ((497, 0), (797, 0), (202, 0), (457, 0), (781, 0))),
    Resident("浅浅", "qianqian", "shallow", dict(eager=pour, lie=plug, farewell=parting),
             ("left", "right", "down", "front", "left"),
             ((171, 769), (660, 824), (95, 768), (843, 755), (471, 853))),
    Resident("封口", "fengkou", "sealed", dict(eager=lean_in, lie=cinch, farewell=turn_back),
             ("right", "left", "right", "right", "back"),
             ((699, 960), (484, 969), (233, 915), (573, 959), (627, 954))),
)
ORIGINAL = {name: (fn, alt) for name, fn, alt in NAMES}
REVISED = {"wedge": low, "dangling": hang}


def path_for(role, mood):
    if mood in role.new or role.master in REVISED:
        return POSES / f"{role.key}-{mood}.svg"
    alt = ORIGINAL[role.master][1]
    state = "idle" if mood == "idle" else alt
    return STYLE / f"characters/{role.master}-{state}.svg"


def design(role, mood):
    if mood in role.new:
        body = role.new[mood]()
        kind, tag = "state", mood
    else:
        fn, alt = ORIGINAL[role.master]
        body = REVISED.get(role.master, fn)(mood == "upset")
        kind, tag = "character", "idle" if mood == "idle" else alt
    attrs = f'data-kind="{kind}" data-object="{role.master}" data-state="{tag}"'
    return make(body, attrs=attrs)


def save_pair(path, svg):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.with_suffix(".svg").write_text(svg, encoding="utf8", newline="\n")
    raster(svg).save(path.with_suffix(".png"))


def entries():
    for role in CAST:
        for i, mood in enumerate(MOODS.values()):
            yield role, mood, i, path_for(role, mood), OUT / role.key / f"{mood}.png"


def overview():
    # 同一行、同一世界尺度，保留角色周围的空白，无提示地看绳子的收放和支点。
    side = 384
    width, height = side * len(MOODS), side * len(CAST)
    paper = box(0, 0, width, height, P) + shade(box(0, 0, width, height, K), 0.058)
    plates = [paper]
    for row, role in enumerate(CAST):
        for col, mood in enumerate(MOODS.values()):
            svg = path_for(role, mood).read_text("utf8")
            body = svg.split(">", 1)[1].rsplit("</svg>", 1)[0]
            pos = localize(body, f"p{row}_{col}").replace("\n", "")
            pos = pos.replace("<g data-grain=", "\n<g data-grain=")
            plates.append(put(pos, col * side + 16, row * side + 16, 0.34375))
    return make("".join(plates), width, height)


def proofs():
    # 每格左边为等比缩到 96 的灰度原图，右边为去掉透明边的 64 像素黑影。
    sheet = Image.new("RGB", (200 * len(MOODS), 116 * len(CAST)), P)
    for row, role in enumerate(CAST):
        for col, mood in enumerate(MOODS.values()):
            src = path_for(role, mood)
            with Image.open(src.with_suffix(".png")) as pic:
                thumb = pic.resize((96, 96), Image.Resampling.LANCZOS)
                x, y = col * 200, row * 116
                sheet.paste(thumb.convert("L"), (x + 8, y + 10), thumb.getchannel("A"))
                sheet.paste("#000000", (x + 119, y + 26, x + 183, y + 90), silhouette(pic))
    return sheet


def placement(role, i, pic):
    anchor = [round(c * SIZE / 1024) for c in role.anchors[i]]
    if pic.getpixel(tuple(anchor))[3] < 128:
        raise ValueError(f"{role.key} 第 {i + 1} 态的支点 {anchor} 悬空")
    return dict(facing=role.facing[i], anchor=anchor, bounds=list(pic.getbbox()))


def manifest():
    return dict(size=[SIZE, SIZE], names={r.name: r.key for r in CAST}, states=MOODS,
                poses={r.key: {} for r in CAST})
