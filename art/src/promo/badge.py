"""提手的小号光学校样和大号套色版，共用原握片与一开一闭的扣耳。"""

from xml.etree import ElementTree as ET

from plates import K, P, U, V, arch, box, label, p, press, residents, scaled, sea, xml

# 平常态拱带的外沿和内沿分别收刀。按成品像素排回折，不能直接缩放大号。
# 每档依次为拱带、顶上握片、左扣、右扣。后三项为中心、倍率、朝向。
CARVING = {
    16: (
        "M1.91 11.94L2.52 8.38L3.36 5.86L5.66 2.54L10.23 2.05L12.12 2.21"
        "L13.53 3.22L14.1 10.92L11.61 10.91L11.16 5.55L10.32 4.8L6.47 5.36L5.57 7.28L4.45 12.05Z",
        (8.91, 3.26, 0.023, -9), (3.36, 13.41, 0.024, 1), (12.65, 12.38, 0.0249, 17),
    ),
    32: (
        "M3.88 24.01L5.09 16.67L6.82 11.91L11.42 5.17L20.35 4.16L24.44 4.37L26.88 6.52"
        "L28.25 21.82L23.31 21.61L22.45 11.06L20.81 9.73L13.31 10.93L11.32 14.72L8.69 23.92Z",
        (17.83, 6.27, 0.0465, -9), (6.65, 26.77, 0.044, 0), (26.37, 25.8, 0.042, 11),
    ),
    48: (
        "M5.82 36.17L7.83 24.63L10.47 17.68L16.99 7.84L30.16 6.12L36.28 6.45L40.13 9.73"
        "L42.67 32.09L35.16 32.02L33.85 16.39L31.09 14.15L20.05 16.38L17.09 22.32L13.16 35.93Z",
        (26.65, 9.62, 0.0694, -10), (9.89, 40.41, 0.0654, 1), (39.42, 38.37, 0.0634, 12),
    ),
}


def mount(raw, pose, ink_only):
    x, y, scale, angle = pose
    obj = ET.fromstring(raw)
    obj[0].attrib.pop("transform")  # 统一在目标像素坐标定位，去掉原件的旋转。
    for group in obj.iter():
        for child in list(group):
            if child.find("./*[@data-knife]") is not None:
                group.remove(child)
        if ink_only and group.get("fill") in (U, V):
            group.set("fill", K)
    return scaled(xml(obj), x, y, scale, tilt=angle)


def fittings(grip, left, right, mono):
    top = mount(residents.grip(0, 0, -14), grip, mono)
    ring = mount(residents.lug(0, 0, 0), left, mono)
    hook = mount(residents.lug(0, 0, 0, True), right, mono)
    return top + ring + hook


def large(n):
    # 两圈缠布来自原握片，放大后仍与本体同斜。海水只淹住两只扣耳最底下。
    ribbon = ET.fromstring("<g>" + arch() + "</g>")[0]
    body = xml(ribbon) + fittings((560, 212, 1.14, -14), (164, 744, 1.06, 2), (823, 715, 1.065, 20), False)
    under = sea(n, n, n * 0.8125)
    return under + scaled(body, n * 0.5, n * 0.45, n * 0.899 / 882, ax=484, ay=458)


def mark(n):
    paper = box(-1, -1, n + 2, n + 2, P)
    if n in CARVING:
        contour, grip, left, right = CARVING[n]
        body = p(contour) + fittings(grip, left, right, True)
    else:
        body = large(n)
    return press.make(paper + label(body, "mark"), n, n, 'data-kind="promo-icon"')
