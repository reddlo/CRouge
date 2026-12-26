"""立绘的刻版纸。支点和图一起转，给运行时的坐标用成品像素。"""

from dataclasses import dataclass
import json
from itertools import combinations
import re
from PIL import ImageChops
from math import cos, radians, sin

from portraits import OUT, SIZE
from press import g, make, put, raster
import check


@dataclass(frozen=True)
class Pose:
    facing: str
    pivot: tuple
    body: str

    def turn(self, angle, x=512, y=512, scale=1, center=(512, 512)):
        # 由老支点算新支点，不拿图像包围盒猜挂点。
        ax, ay = center
        dx, dy = self.pivot[0] - ax, self.pivot[1] - ay
        c, s = cos(radians(angle)) * scale, sin(radians(angle)) * scale
        pos = (x + dx * c - dy * s, y + dx * s + dy * c)
        ink = put(g(self.body, f"translate({-ax} {-ay})"), x, y, scale, angle)
        return Pose(self.facing, pos, ink)

    def svg(self, key, state):
        attrs = f'data-kind="state" data-object="{key}" data-state="{state}"'
        return make(self.body, attrs=attrs)

    def data(self, image, debug):
        anchor = [round(k * SIZE / 1024) for k in self.pivot]
        x, y = anchor
        check.expect(0 <= x < SIZE and 0 <= y < SIZE and image.getpixel((x, y))[3] >= 128,
                     f"{debug} 支点悬空 {self.pivot}")
        return dict(facing=self.facing, anchor=anchor, bounds=list(image.getbbox()))


def entry(info, update):
    # 五位主角、十五位街坊、提手分批出图。任一批单独重出都不清掉其他批的登记。
    path = OUT / "meta.json"
    db = json.loads(path.read_text("utf8")) if path.exists() else {}
    if update:
        db["size"] = info["size"]
        for field in ("names", "states"):
            db.setdefault(field, {}).update(info[field])
        for key, poses in info["poses"].items():
            db.setdefault("poses", {}).setdefault(key, {}).update(poses)
        path.write_text(as_table(db), encoding="utf8", newline="\n")
    check.expect(db["size"] == info["size"], f"{path} 画布错误")
    for field in ("names", "states"):
        check.expect(info[field].items() <= db[field].items(), f"{path} {field} 错误")
    for key, poses in info["poses"].items():
        for mood, value in poses.items():
            check.expect(db["poses"][key][mood] == value, f"{path} {key}/{mood} 错位")


def as_table(info):
    fmt = lambda x: json.dumps(x, ensure_ascii=False)
    rows = ["{"]
    for key in ("size", "names", "states"):
        rows.append(f'  "{key}": {fmt(info[key])},')
    rows.append('  "poses": {')
    people = []
    for key, moods in info["poses"].items():
        poses = ",\n".join(f'      "{k}": {fmt(v)}' for k, v in moods.items())
        people.append(f'    "{key}": {{\n{poses}\n    }}')
    return "\n".join(rows + [",\n".join(people), "  }", "}", ""])


def compare(label, masks):
    for scale in (0, 1):
        value, first, second = max((check.iou(a[scale], b[scale]), i, j)
                                     for (i, a), (j, b) in combinations(masks.items(), 2))
        print(f"{label} {('原画布', '64px')[scale]} 最高 {value:.2%}  {first} / {second}")
        check.expect(value <= 0.8, f"{label} 黑影重合超过八成")


def check_knives(doc, source):
    marks = [n.get("data-knife") for n in doc.iter() if n.get("data-knife")]
    check.expect(len(marks) <= 3 and set(marks) <= {"8", "16", "32"}, f"{source} 刀痕错误")
    if not marks:
        return
    svg = source.read_text("utf8")
    cuts = re.sub("<path (?![^>]*data-knife)[^>]*>", "", svg)
    ink = re.sub("<path [^>]*data-knife[^>]*>", "", svg)
    over = ImageChops.subtract(check.mask(raster(cuts)), check.mask(raster(ink)))
    check.expect(not over.getbbox(), f"{source} 刀口越出轮廓")
