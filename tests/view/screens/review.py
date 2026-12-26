"""汇总多分辨率原始截图。检查分辨率、主操作橙版的连通域，不写回截图。"""
from pathlib import Path
import json
import sys
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parent / ".visual-check"
DEFAULT = ("1280x720-release", "1920x1080-release", "3840x2160-release", "3440x1440-release",
           "2560x1440-release", "2560x1080-release", "3840x1080-release")


def orange_regions(im):
    rgb = im.resize((320, 180), Image.Resampling.NEAREST).convert("RGB")
    marks = {(i % 320, i // 320) for i, (r, g, b) in enumerate(rgb.get_flattened_data())
             if r >= 245 and 99 <= g <= 126 and 32 <= b <= 56}
    areas = []
    while marks:
        queue = [marks.pop()]
        count = 0
        left = top = 999
        right = bottom = -1
        while queue:
            x, y = queue.pop()
            count += 1
            left, top = min(x, left), min(y, top)
            right, bottom = max(x, right), max(y, bottom)
            for near in [(x+1, y), (x-1, y), (x, y-1), (x, y+1)]:
                if near in marks:
                    marks.remove(near)
                    queue.append(near)
        if count >= 24:
            areas.append((count, left, top, right, bottom))
    # 「拆口」的口字中间也是橙色。只合并完全被同一块橙版包围的字腔。
    return [n for n, x, y, w, h in areas
            if not any(m > n and a < x and b < y and c > w and d > h
                       for m, a, b, c, d in areas)]


def review(modes):
    paths = [OUT / mode for mode in modes]
    dest = OUT / ("proof-" + modes[0].split("-", 1)[1])
    dest.mkdir(exist_ok=True, parents=True)
    for folder in paths:
        audit = json.loads((folder / "run.json").read_text(encoding="utf8"))
        assert audit["exit"] == 0 and not audit["focus"]["stolen"], folder
        trace = (folder / "proof.log").read_text(encoding="utf8")
        assert trace.count("PASS") >= len(audit.get("batches", [audit])) and "ERROR" not in trace, folder
        if "pages" in audit:
            expected = sorted(x for x in audit["pages"] if not x.startswith("--"))
            if expected:
                assert sorted(p.stem for p in folder.glob("*.png")) == expected, folder
    names = sorted(p.stem for p in paths[0].glob("*.png"))
    assert names and all(sorted(p.stem for p in d.glob("*.png")) == names for d in paths)
    problems = []
    for start in range(0, len(names), 6):
        group = names[start:start+6]
        sheet = Image.new("RGB", (384*len(paths), 240*len(group)), "#181926")
        draw = ImageDraw.Draw(sheet)
        for j, folder in enumerate(paths):
            target = tuple(map(int, folder.name.split("-")[0].split("x")))
            for i, name in enumerate(group):
                with Image.open(folder / (name + ".png")) as im:
                    assert im.size == target, (folder, name, im.size)
                    sizes = orange_regions(im)
                    if len(sizes) != 1:
                        problems.append((folder.name, name, sizes))
                    im.thumbnail((382, 215), Image.Resampling.LANCZOS)
                    x, y = j*384, i*240
                    sheet.paste(im, (x, y+(216-im.height)//2))
                    draw.text((x+6, y+217), f"{name}   {folder.name}", fill="#fffcf3")
        sheet.save(dest / f"review-{start//6:02d}.jpg", quality=94)
        sheet.thumbnail((1800, 1250), Image.Resampling.LANCZOS)
        sheet.save(dest / f"index-{start//6:02d}.jpg", quality=92)
    print(f"{len(names)} 场景 × {len(paths)} 组。橙版异常 {len(problems)}")
    for problem in problems:
        print(problem)
    if problems:
        raise SystemExit(1)


if __name__ == "__main__":
    if "--large" in sys.argv:
        review([mode+"-large" for mode in DEFAULT])
    else:
        review(sys.argv[1:] or DEFAULT)
