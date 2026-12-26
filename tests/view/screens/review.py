"""汇总多分辨率原始截图。检查分辨率、主操作橙版的连通域，不写回截图。"""
from pathlib import Path
import sys
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parent / ".visual-check"
DEFAULT = ("1280x720-final", "1920x1080-final", "3840x2160-final", "3440x1440-final",
           "1280x720-final-large", "2560x1440-final", "2560x1080-final", "3840x1080-final")


def orange_regions(im):
    rgb = im.convert("RGB").resize((320, 180), Image.Resampling.NEAREST)
    marks = {(i % 320, i // 320) for i, (r, g, b) in enumerate(rgb.get_flattened_data())
             if r >= 245 and 99 <= g <= 126 and 32 <= b <= 56}
    sizes = []
    while marks:
        queue = [marks.pop()]
        count = 0
        while queue:
            x, y = queue.pop()
            count += 1
            for near in [(x+1, y), (x-1, y), (x, y-1), (x, y+1)]:
                if near in marks:
                    marks.remove(near)
                    queue.append(near)
        if count >= 24:
            sizes.append(count)
    return sizes


def review(modes):
    paths = [OUT / mode for mode in modes]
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
        sheet.save(OUT / f"review-{start//6:02d}.jpg", quality=94)
        sheet.thumbnail((1800, 1250), Image.Resampling.LANCZOS)
        sheet.save(OUT / f"index-{start//6:02d}.jpg", quality=92)
    print(f"{len(names)} 场景 × {len(paths)} 组。橙版异常 {len(problems)}")
    for problem in problems:
        print(problem)
    if problems:
        raise SystemExit(1)


if __name__ == "__main__":
    review(sys.argv[1:] or DEFAULT)
