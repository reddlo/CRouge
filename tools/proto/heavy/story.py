"""把日志念成人话。只读日志，不碰引擎。调试和看阵容时用。"""

SIDE = ("我", "对面")


def _name(ref, cast):
    if ref in cast:
        side, name = cast[ref]
        return f"{SIDE[side]}的{name}"
    return ref


def _pile(ref):
    side, seg, shape = ref.split("/")
    return f"{SIDE[int(side)]}{('近', '中', '梢')[int(seg) - 1]}段的{shape}"


def _line(ev, cast):
    k, n, x = ev["k"], ev["n"], ev.get("x", {})
    who, to = _name(ev["s"], cast), ev["o"]
    if k == "落":
        return f"{who} 落 {n} → {_pile(to)}" + ("（糊掉下来）" if x.get("how") else "")
    if k == "移":
        return f"{who} {x['how']}：{_pile(to)} {n} → {_pile(x['to'])}"
    if k == "减":
        return None if x["how"] == "漏" else f"{who} {x['how']}掉 {_pile(to)} {n}"
    if k == "变":
        return f"{who} 把 {_pile(to)} {n} 变成{x['to']}"
    if k in ("钉", "挡", "粘"):
        return f"{who} {k}住 {_pile(to)} {n}"
    if k in ("灌", "溢"):
        return f"{who} {k}进 {_name(to, cast)} {n / 1000:.1f} 杯"
    if k == "白流":
        return f"白流 {n / 1000:.1f} 杯"
    if k == "抽":
        return f"{who} 从 {_name(to, cast)} 抽走 {n / 1000:.1f} 杯"
    if k == "口":
        return f"{who} {'敞开' if x['how'] == '敞' else x['how'] + '住'} {_name(to, cast)} {n / 10:.1f} 秒"
    if k == "应":
        return f"{who} 跟着动（{x['on']}）"
    if k in ("攒", "吞", "倒"):
        return f"{who} {k} {n}"
    if k == "加":
        return f"{who} 给 {_name(to, cast)} {x['how']} {n or x.get('tag', '')}"
    if k == "姿态":
        return f"—— 板子：我{x['me']}（差 {x['diff']}）"
    if k == "沾":
        return f"—— {SIDE[int(to)]}沾水（差 {x['diff']}，离水线 {x['line']}）"
    if k == "离":
        return f"—— 离水" + (f"，数到第 {n} 声断了" if n else "")
    if k == "声":
        return f"—— 垫子：「{'一二三四'[n - 1]}」 数{SIDE[int(to)]}"
    if k in ("断", "抢"):
        return f"{who} {k}声 {n} 拍"
    if k == "崩":
        return f"—— 崩一根钉，还剩 {n}"
    if k in ("没成", "到头"):
        return f"{who} {k}：{x['why']}"
    if k == "完":
        return "—— " + ("平" if n < 0 else f"{SIDE[n]}赢") + f"（{x['why']}）"
    return None


def tell(events, catalog, brief=False):
    cast = {ev["s"]: (int(ev["s"][0]), catalog.items.get(ev["o"], {"name": ev["o"]})["name"]) for ev in events if ev["k"] == "开场"}
    out, last = [], None
    for ev in events:
        if brief and ev["k"] in ("没成", "到头", "应"):
            continue
        text = _line(ev, cast)
        if not text:
            continue
        stamp = f"{ev['t'] / 10:5.1f}" if ev["t"] != last else "     "
        last = ev["t"]
        diff = f"   差 {ev['d']:+d}" if "d" in ev else ""
        out.append(f"{stamp}  {text}{diff}")
    return "\n".join(out)
