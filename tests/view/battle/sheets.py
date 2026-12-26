"""把独立桌面的原始截图等比排成审阅页，原图保留。"""
import argparse
import math
from pathlib import Path
from PIL import Image

OUT = Path(__file__).resolve().parent / ".visual-check"


def sheet(files, width, columns, target):
    with Image.open(files[0]) as first:
        height = round(width * first.height / first.width)
    rows = math.ceil(len(files) / columns)
    page = Image.new("RGB", ((width+6)*columns-6, (height+6)*rows-6), "#181926")
    for n, file in enumerate(files):
        with Image.open(file) as img:
            if abs(img.width / img.height - width / height) > 0.01:
                raise ValueError(file)
            shot = img.convert("RGB").resize((width, height), Image.Resampling.LANCZOS)
            page.paste(shot, (n % columns * (width+6), n // columns * (height+6)))
    page.save(target)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("label")
    parser.add_argument("size")
    parser.add_argument("suite")
    parser.add_argument("--width", type=int, default=840)
    parser.add_argument("--per", type=int, default=4)
    parser.add_argument("--columns", type=int, default=2)
    options = parser.parse_args()
    folder = OUT / options.label / options.size / options.suite
    trace = (folder / "godot.log").read_text(encoding="utf8")
    proofs = sorted(p for p in folder.glob("*.png") if f"{p.stem} (" in trace)
    if not proofs:
        raise FileNotFoundError(folder)
    dest = folder / "sheets"
    dest.mkdir(exist_ok=True)
    for k in range(0, len(proofs), options.per):
        target = dest / f"{k//options.per:02}.png"
        batch = proofs[k:k+options.per]
        sheet(batch, options.width, min(options.columns, len(batch)), target)
        print(target.name, " ".join(f.stem for f in batch))


if __name__ == "__main__":
    main()
