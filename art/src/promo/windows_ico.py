"""ICO 内直接装入各号 PNG。沿用原工程导出所需的七个目录项，24 仅在 ICO 中出现。"""

from io import BytesIO
from struct import pack, unpack_from

from PIL import Image

from plates import OUT, press
from audit import SRC, expect

ICON = OUT / "handle.ico"
WINDOWS = (16, 24, 32, 48, 64, 128, 256)


def payload(n):
    if n != 24:
        return (OUT / f"handle-{n}.png").read_bytes()
    buffer = BytesIO()
    press.raster((SRC / "handle-32.svg").read_text("utf8"), 24).save(buffer, "PNG")
    return buffer.getvalue()


def assemble():
    # 目录项 16 字节，尺寸字节的 0 代表 256。所有档位都使用 32 位 RGBA。
    entries = [pack("<HHH", 0, 1, len(WINDOWS))]
    offset = 6 + len(WINDOWS) * 16
    blobs = []
    for size in WINDOWS:
        blob = payload(size)
        flag = size % 256
        entries.append(pack("<BBBBHHII", flag, flag, 0, 0, 1, 32, len(blob), offset))
        blobs.append(blob)
        offset += len(blob)
    ICON.write_bytes(b"".join(entries + blobs))


def frames():
    raw = ICON.read_bytes()
    expect(unpack_from("<HHH", raw) == (0, 1, len(WINDOWS)), "ICO 目录不完整")
    with Image.open(ICON) as entry:
        expect(entry.format == "ICO" and entry.size == (256, 256), "ICO 解码失败")
    result = {}
    for i, n in enumerate(WINDOWS):
        w, h, colors, reserved, planes, bits, length, pos = unpack_from("<BBBBHHII", raw, 6 + 16 * i)
        expect((w or 256, h or 256, colors, reserved, planes, bits) == (n, n, 0, 0, 1, 32),
               f"ICO 第 {i + 1} 档目录不符")
        blob = raw[pos:pos + length]
        with Image.open(BytesIO(blob)) as im:
            expect(im.format == "PNG" and im.size == (n, n) and im.mode == "RGBA", "ICO 档位损坏")
            im.load()
        expect(blob == payload(n), f"ICO {n} 没有使用对应档的成图")
        result[n] = blob
    return result
