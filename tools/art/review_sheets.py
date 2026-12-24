"""给逐张验收拼对照图（只读图片，不改任何图）。

用法：py -3 tools/art/review_sheets.py <新图目录> <输出目录> [--ref <标准图目录>...]
  <新图目录> 里按清单文件名放图（portrait_vani_normal.png、scene_ferry.png、icon_coin.png ……）。
输出：
  people_<谁>.jpg     该人全部状态：上排 384×480，下排 108×135（缩小可辨）和 44×54（顶栏）
  normals.jpg         九个人的平常图并排（查朝向雷同）
  scenes.jpg          场景：每张 960×540，右 42% 压暗示意对白长条；旁边 480×270 缩小图
  icons.jpg           图标：128、64、32 三种大小，放在对白栏底色上
  with_refs.jpg       标准图和新图各取几张并排（查是否同一画家），需给 --ref
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageEnhance

BG = (20, 19, 22)
PEOPLE = {
    'you': ['normal', 'wary', 'guilty', 'hard', 'hurt', 'down'],
    'vani': ['normal', 'wary', 'shaken', 'hard', 'hurt', 'down'],
    'monk': ['normal', 'wary', 'shaken', 'hard', 'hurt', 'down'],
    'kid': ['normal', 'wary', 'shaken', 'hard', 'hurt', 'down'],
    'scar': ['press', 'struck', 'stopped', 'held'],
    'innkeeper': ['normal', 'rueful'],
    'laocheng': ['dying', 'teaching'],
    'aman': ['normal', 'sorrow'],
    'maqi': ['normal', 'caught'],
}


def load(path, size):
    if not path.exists():
        im = Image.new('RGB', size, (60, 20, 20))
        ImageDraw.Draw(im).text((6, 6), 'missing', fill=(230, 200, 200))
        return im
    return Image.open(path).convert('RGB').resize(size, Image.LANCZOS)


def label(im, text):
    ImageDraw.Draw(im).text((6, 4), text, fill=(240, 230, 200))
    return im


def people(src, out):
    for who, states in PEOPLE.items():
        n = len(states)
        sheet = Image.new('RGB', (n * 400 + 16, 480 + 180), BG)
        for i, st in enumerate(states):
            p = src / f'portrait_{who}_{st}.png'
            sheet.paste(label(load(p, (384, 480)), st), (16 + i * 400, 8))
            sheet.paste(load(p, (108, 135)), (16 + i * 400, 500))
            sheet.paste(load(p, (44, 54)), (16 + i * 400 + 130, 500))
        sheet.save(out / f'people_{who}.jpg', quality=88)
    base = {'scar': 'press', 'laocheng': 'dying'}
    sheet = Image.new('RGB', (9 * 260 + 10, 330), BG)
    for i, who in enumerate(PEOPLE):
        p = src / f'portrait_{who}_{base.get(who, "normal")}.png'
        sheet.paste(label(load(p, (250, 312)), who), (10 + i * 260, 8))
    sheet.save(out / 'normals.jpg', quality=88)


def scenes(src, out):
    files = sorted(list(src.glob('scene_*.png')) + list(src.glob('title_*.png')))
    if not files:
        return
    sheet = Image.new('RGB', (960 + 500 + 30, len(files) * 560 + 10), BG)
    for i, f in enumerate(files):
        im = load(f, (960, 540))
        cover = im.crop((557, 0, 960, 540))
        im.paste(ImageEnhance.Brightness(cover).enhance(0.35), (557, 0))
        ImageDraw.Draw(im).line([(557, 0), (557, 540)], fill=(132, 103, 66), width=2)
        sheet.paste(label(im, f.stem), (10, 10 + i * 560))
        sheet.paste(load(f, (480, 270)), (990, 10 + i * 560))
    sheet.save(out / 'scenes.jpg', quality=85)


def icons(src, out):
    files = sorted(src.glob('icon_*.png'))
    if not files:
        return
    sheet = Image.new('RGB', (len(files) * 260 + 10, 160), BG)
    for i, f in enumerate(files):
        im = Image.open(f).convert('RGBA')
        for j, s in enumerate([128, 64, 32]):
            sheet.paste(im.resize((s, s), Image.LANCZOS), (10 + i * 260 + [0, 136, 206][j], 10), im.resize((s, s), Image.LANCZOS))
        label(sheet, '')
    sheet.save(out / 'icons.jpg', quality=90)


def with_refs(src, refs, out):
    items = []
    for r in refs:
        items += sorted(r.glob('*.png'))[:6]
    items += sorted(src.glob('portrait_*_normal.png'))[:4] + sorted(src.glob('scene_*.png'))[:4]
    if not items:
        return
    sheet = Image.new('RGB', (len(items) * 330 + 10, 430), BG)
    for i, f in enumerate(items):
        size = (320, 400) if f.name.startswith('portrait') else (320, 180)
        sheet.paste(label(load(f, size), f.stem[:28]), (10 + i * 330, 10))
    sheet.save(out / 'with_refs.jpg', quality=85)


def main():
    args = sys.argv[1:]
    refs = []
    if '--ref' in args:
        k = args.index('--ref')
        refs = [Path(a) for a in args[k + 1:]]
        args = args[:k]
    src, out = Path(args[0]), Path(args[1])
    out.mkdir(parents=True, exist_ok=True)
    people(src, out)
    scenes(src, out)
    icons(src, out)
    if refs:
        with_refs(src, refs, out)
    print(f'对照图已写到 {out}')


if __name__ == '__main__':
    main()
