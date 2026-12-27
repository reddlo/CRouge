"""操作页的纸缝应当是原纸色。坐标是美术基准 1920×1080，换算时留出抗锯齿边缘。"""
import json
from pathlib import Path
import sys
from PIL import Image

ROOT = Path(__file__).resolve().parent / ".visual-check"
PAPER = (242, 239, 231)
SAMPLES = {
    "rack rack-full rack-past trick arms": [(1238, 114, 1256, 731), (35, 739, 1880, 745),
                                             (6, 120, 28, 731), (1881, 120, 1916, 731)],
    "rack-eight": [(699, 118, 705, 540), (685, 553, 695, 739), (1898, 117, 1915, 738)],
    "shop shop-long shop-first shop-dao leverage": [(1443, 320, 1468, 671), (1881, 315, 1915, 681)],
    "held neighbor event-shelf": [(1443, 322, 1476, 676), (5, 310, 35, 674)],
    "pick pick-later dent-pick": [(8, 736, 1914, 744)],
    "plank lay": [(10, 447, 1910, 478), (15, 230, 57, 409)],
    "wild": [(1101, 236, 1127, 705), (34, 736, 1883, 745)],
    "merge nest swap scrap unflaw dents service": [(6, 61, 42, 1026), (1870, 54, 1910, 1035)]
}


def inspect(folder):
    audit = json.loads((folder / "run.json").read_text(encoding="utf8"))
    assert not audit["focus"]["stolen"] and audit["exit"] == 0, folder.name
    count = total = 0
    for pages, boxes in SAMPLES.items():
        for page in pages.split():
            with Image.open(folder / (page + ".png")) as image:
                ratio = image.height / 1080
                offset = (image.width - ratio * 1920) / 2
                strips = boxes.copy()
                if offset >= 8:
                    strips += [(-offset / ratio + 3, 320, -3, 684), (1923, 320, 1917 + offset / ratio, 684)]
                for x, y, right, bottom in strips:
                    region = image.crop((round(x * ratio + offset), round(y * ratio),
                                         round(right * ratio + offset), round(bottom * ratio)))
                    for band, expected in zip(region.getextrema(), PAPER):
                        if band != (expected, expected):
                            raise AssertionError((folder.name, page, x, y, right, bottom, band, expected))
                    count += 1
                    total += region.width * region.height
    print(folder.name, count, "处纸缝与侧边", total, "像素无杂色")
    return total


if __name__ == "__main__":
    groups = sys.argv[1:] or ["1280x720-seams", "1920x1080-seams", "2560x1080-seams", "3440x1440-seams"]
    print("合计", sum(inspect(ROOT / name) for name in groups), "像素")
