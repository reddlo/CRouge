"""原大排版，翻三次顺序，让三张 32 像素草图各站一次左、中、右。"""

from PIL import Image
from plates import HERE, K, P, press
from shelf import PROOF
from tilt import DRAFTS, picture

ORDERS = ((0, 1, 2), (1, 2, 0), (2, 0, 1))


def sample(pics, gap=24):
    band = max(im.width for im in pics) + gap
    sheet = Image.new("RGBA", (sum(im.width + gap for im in pics) + gap, band * 2), K)
    sheet.paste(P, (0, band, sheet.width, band * 2))
    for row in range(2):
        x = gap
        for pic in pics:
            sheet.alpha_composite(pic, (x, row * band + (band - pic.height) // 2))
            x += pic.width + gap
    return sheet.convert("RGB")


def ballots():
    anon = HERE / ".scratch"
    anon.mkdir(exist_ok=True)
    PROOF.mkdir(exist_ok=True)
    docs = [picture(plan, 32) for plan in DRAFTS]
    pics = [press.raster(doc) for doc in docs]
    for i, icon in enumerate(pics):
        icon.save(PROOF / f"draft-{i+1}.png")
    for i, order in enumerate(ORDERS):
        sample([pics[j] for j in order]).save(anon / f"paper-{i+1}.png")
    sample(pics).save(PROOF / "ballot.png")


if __name__ == "__main__":
    ballots()
