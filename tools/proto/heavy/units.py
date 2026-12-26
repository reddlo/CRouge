"""上了架子的物品，以及一边阵容怎么读进来。"""
from .rules import RULES

NEVER = -1_000_000          # 「很久以前」，用来表示不受间隔限制


class Unit:
    """一件挂在架上的物品。编号用最里一格，整场不变。"""
    __slots__ = (
        "side", "c", "cell", "last_cell", "segs", "ref", "tags",
        "water", "speed", "goo_until", "lid_until", "open_until", "goo_w", "goo_src",
        "flat_next", "flat_all", "pct", "scale_w", "stash", "last_fall", "last_ring",
        "last_react", "rings", "used", "counts", "done", "nailed", "split", "inner", "ctx",
        "fresh", "nb_in", "nb_out", "front", "out_empty", "warned", "starts", "plank_seg", "pidx", "dumped", "tower", "goo_keeper", "goo_by", "ungoo_at", "goo_from",
        "no_leak", "backflow", "sieve", "pass_water", "lid_rain", "seat",
        "dry", "owe", "owe_out", "owed", "owe_shape", "leak_in", "quiet", "mute", "aloof", "bridge",
        "free_call", "guard_seg", "guard", "fixed", "fixed_w", "shape_heavy", "fade", "falls", "nb_in_x", "nb_out_x", "unlid_at",
        "split_out", "owe_bonus", "inner_pct", "empty_belly_pct", "quest")

    def __init__(self, side, compiled, placed, side_ctx, rules):
        self.side, self.c = side, compiled
        self.cell = placed["cell"]
        self.last_cell = self.cell + compiled.cells - 1
        self.segs = opening_segs(self.cell, compiled.cells, rules.cells_per_seg)
        self.ref = f"{side}:{self.cell}"
        self.plank_seg = 0                 # 板材铺在第几段（1–3）；物品是 0
        self.pidx = 0                      # 第几块板材
        self.dumped = 0                    # 这一场倒过几次
        self.tower = False                 # 被「往高处摞」记过：没写落点的落块都摞到己方最重那堆
        self.goo_by = None
        self.goo_from = 0                              # 这一团糊从第几拍糊上的
        self.ungoo_at = NEVER                          # 上一次糊掉下来在第几拍
        self.goo_keeper = None             # 带 keep 的糊是谁糊的：到点那团软块落回它那儿
        # 水的性子（物品二的 trait，或功能系统的开关）：
        self.no_leak = bool(placed.get("no_leak"))        # 水从它这儿接着走的那一步不漏
        self.backflow = bool(placed.get("backflow"))      # 它装不下的水往里走
        self.sieve = False                                # 流到它这儿的水全白流
        self.pass_water = bool(placed.get("pass_water"))  # 一滴不装，原样往外走，这一步不漏
        self.lid_rain = False              # 盖着照样接雨（只是不响）
        self.seat = None                   # 借座：下一块从这几段落，用一次就没
        # 功能系统的开关（凹痕、托付、毛病由 Assemble 写进阵容）
        self.dry = placed.get("dry", compiled.dry)     # 头 n 次响是空响（物品自己带的，阵容里写了就盖过）
        self.owe = placed.get("owe", 0)                # 头 n 次响的落块赊着
        self.owe_out = placed.get("owe_until") == "out"   # 赊到外侧邻居下一次落块
        self.owed, self.owe_shape = 0, 0
        self.leak_in = placed.get("leak_in", 0)        # 每次落块其中百分之几挪到往里一段
        self.quiet = bool(placed.get("quiet"))         # 对面挑最快、最满、最靠外的时跳过它
        self.mute = bool(placed.get("mute"))           # 它的落块不惊动邻居和正对面
        self.aloof = placed.get("aloof", "")           # out 和外侧那件不算挨着；both 谁都不挨
        self.bridge = bool(placed.get("bridge"))       # 它两边那两件互相算挨着
        self.free_call = placed.get("free_call", 0)    # 这边头一回计数从这么多拍起
        self.guard_seg = bool(placed.get("guard_seg")) # 占座：对面送过来的块进不了它这段
        g = placed.get("guard", 0)
        self.guard = 10 ** 6 if g == "always" else g   # 它落下的块这么多拍内对面碰不到
        self.fixed = bool(placed.get("fixed_weight"))  # 头一块多重，以后每块都这么重
        self.fixed_w = 0
        self.shape_heavy = bool(placed.get("shape_heavy"))  # 落块形状跟落点那段最重的一堆
        self.fade = placed.get("fade", compiled.fade)  # 第 k 次落块百分比再减 fade × k，至多减到 −60
        self.falls = 0
        self.nb_in_x, self.nb_out_x = [], []           # 「两边算挨着」多出来的邻居
        self.unlid_at = NEVER                          # 上一次揭盖在第几拍
        self.split_out = bool(placed.get("split_out"))  # 每块分两半，一半往外一段
        self.owe_bonus = placed.get("owe_bonus", 0)    # 赊着的落下时多给几成
        self.inner_pct = placed.get("inner_pct", 0)    # 套的力道直接给定
        self.empty_belly_pct = placed.get("empty_belly_pct", 0)   # 板材：那段肚子空着的落块多几成
        self.quest = bool(placed.get("quest"))         # 肚里装着托付
        self.starts = (self.cell - 1) * rules.rain_stagger    # 到这一拍为止还没淋到雨
        self.tags = set(compiled.tags) | set(placed.get("tags", ""))
        start = placed.get("start_water", 0)
        self.water = compiled.cap if start == "full" else min(compiled.cap, start)
        self.speed = placed.get("speed", 0)
        self.goo_until = self.lid_until = self.open_until = 0
        self.goo_w, self.goo_src = 0, ""
        self.flat_next = 0
        self.fresh = True                  # 这一下还没吃过加值
        self.flat_all = placed.get("flat", 0)
        self.pct = placed.get("pct", 0)
        # 肚子和板材两层倍率各自封顶，开场就算好（§4）
        belly = min(placed.get("belly", 100), rules.belly_cap)
        plank = min(placed.get("plank", 100), rules.plank_cap)
        self.scale_w = (belly, plank)
        self.stash = 0
        self.last_fall = None              # (形状, 分量)，给「再落一遍」用
        self.last_ring = NEVER if start == "full" else 0
        self.last_react = NEVER
        self.rings = 0
        self.used, self.counts = {}, {}
        self.done = False
        self.nailed = bool(placed.get("nailed"))
        self.split = bool(placed.get("split"))
        self.inner = None                  # 套在肚里的那件（Compiled）
        self.ctx = {**side_ctx, **placed.get("ctx", {})}
        self.nb_in = self.nb_out = self.front = None
        self.out_empty = False
        self.warned = False

    def rate(self, cap):
        """现在每格每拍接几滴。糊住减半、敞开加倍可以同时算，盖住是零（§9）。"""
        if self.lid_until and not self.lid_rain:
            return 0
        r = 100 + self.speed
        if self.open_until:
            r *= 2
        if self.goo_until:
            r //= 2
        return r if r < cap else cap


def opening_segs(cell, cells, per_seg):
    """开口落在哪一段。一格、三格看正中那一格；二格的口在两格之间，跨段就两段都算（§3）。"""
    if cells == 2:
        a, b = (cell - 1) // per_seg, cell // per_seg
        return (a,) if a == b else (a, b)
    return ((cell - 1 + cells // 2) // per_seg,)


def check_side(name, data, catalog):
    """上架前的检查：越界、重叠、不认识的物品，当场报错。"""
    cells, seen = data["cells"], {}
    if not 1 <= cells <= 9:
        raise ValueError(f"{name}：格数必须在 1 到 9 之间，现在是 {cells}")
    for placed in data["items"]:
        comp = catalog.of(placed)
        first, last = placed["cell"], placed["cell"] + comp.cells - 1
        if first < 1 or last > cells:
            raise ValueError(f"{name}：{comp.name} 占 {first}–{last} 格，超出了 {cells} 格的架子")
        for cell in range(first, last + 1):
            if cell in seen:
                raise ValueError(f"{name}：第 {cell} 格同时放了 {seen[cell]} 和 {comp.name}")
            seen[cell] = comp.name


def build_side(side, data, catalog, rules=RULES):
    """读一边的阵容，按从里到外排好，并认好邻居。"""
    check_side("我" if side == 0 else "对面", data, catalog)
    ctx = {"money": data.get("money", 0), **data.get("ctx", {})}
    units = []
    for placed in sorted(data["items"], key=lambda p: p["cell"]):
        unit = Unit(side, catalog.of(placed), placed, ctx, rules)
        if placed.get("inner"):
            inner = catalog.of({**placed["inner"], "tier": min(placed["inner"].get("tier", 0), placed.get("tier", 0))})
            if inner.cells >= unit.c.cells and not placed.get("inner_any"):   # 弯里弯放行，力道另折
                raise ValueError(f"{inner.name} 不比 {unit.c.name} 小，套不进去")
            unit.inner = inner
        units.append(unit)
    for a, b in zip(units, units[1:]):
        if a.last_cell + 1 == b.cell:
            a.nb_out, b.nb_in = b, a
    taken = {c for u in units for c in range(u.cell, u.last_cell + 1)}
    for u in units:
        u.out_empty = u.last_cell + 1 not in taken      # 外侧没人：外侧那格空着，或它就在架子最外一格
    for u in units:                            # 不算挨着
        if u.aloof in ("out", "both") and u.nb_out:
            u.nb_out.nb_in, u.nb_out = None, None
        if u.aloof == "both" and u.nb_in:
            u.nb_in.nb_out, u.nb_in = None, None
    for u in units:                            # 两边算挨着
        if u.bridge and u.nb_in and u.nb_out:
            u.nb_in.nb_out_x.append(u.nb_out)
            u.nb_out.nb_in_x.append(u.nb_in)
    return units


def build_planks(side, data, catalog, rules=RULES):
    """板材（第 19 节末段）：不占格、不接雨的物品。格号算它那段最里一格；不当邻居、不当正对面、挑物品挑不到它。
    日志里写「边:板k」，k 是它在阵容 planks 里排第几（从 1 起）。"""
    ctx = {"money": data.get("money", 0), **data.get("ctx", {})}
    out = []
    for k, pl in enumerate(data.get("planks", ())):
        seg = pl.get("seg", 0)
        if not 1 <= seg <= 3:
            raise ValueError(f"板材 {pl.get('id')} 的 seg 必须是 1 到 3")
        comp = catalog.of(pl)
        if comp.cap:
            raise ValueError(f"板材 {comp.name} 必须是不接雨的（rain 写 none）")
        u = Unit(side, comp, {"cell": (seg - 1) * rules.cells_per_seg + 1, "tier": pl.get("tier", 0),
                              "empty_belly_pct": pl.get("empty_belly_pct", 0)}, ctx, rules)
        u.segs, u.last_cell, u.plank_seg, u.pidx = (seg - 1,), u.cell, seg, k
        u.ref = f"{side}:板{k + 1}"         # 第几块板材（按阵容里的次序），段在「开场」的 seg 里
        out.append(u)
    return out


def order_key(u, first):
    """排队次序：最里一格小的先；同格物品先于板材；再同格先手方先（§2.2、§19）。"""
    return (u.cell, u.plank_seg > 0, u.side != first, u.pidx)


def link_fronts(mine, theirs):
    """正对面：先看开口（二格取靠里那一格）正对的那格，空着再看二格的另一格（§3）。"""
    def at(units, cell):
        return next((u for u in units if u.cell <= cell <= u.last_cell), None)
    for units, others in ((mine, theirs), (theirs, mine)):
        for u in units:
            if u.c.cells == 2:
                u.front = at(others, u.cell) or at(others, u.cell + 1)
            else:
                u.front = at(others, u.cell + u.c.cells // 2)
