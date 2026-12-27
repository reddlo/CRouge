"""预算公式：把物品数据里的「预算怎么分」换算成四档的整数（§4 与总纲第 8 节）。

全程整数。预算以「百分之一分量」为单位：
  预算 = 4 × 格系数 × 秒 × 档次 × 慢件补偿 × 条件系数 − 触发税
"""
import json
from dataclasses import dataclass, field
from functools import lru_cache

from .rules import DATA, PRICES, RULES, load_json, shape_id

# 动作默认按哪一项单价算。落块看形状，推看方向，在 price_key 里单独判断。
WEIGHT_KEYS = {
    "gas": "gas", "grow": "grow", "knock": "knock", "turn": "turn", "nail": "nail",
    "crack": "crack", "gather": "gather", "swap": "swap", "swallow": "swallow",
    "stash": "stash", "again": "again", "boost_next": "boost_next",
    "boost_all": "boost_all", "arm_up": "arm_up", "arm_down": "arm_down",
}
POUR_MAX_PCT = 90
NEUTRAL_UNITS = {"pour": 1000, "drain": 1000, "goo": 10, "lid": 10, "open": 10}
GROW_V = ("pour", "drain", "goo", "lid", "open", "speed", "copy")    # 写死 v 的这几样也跟等级涨
FALL_KEYS = {0: "fall_sq", 1: "fall_rd", 2: "fall_sf"}


@dataclass(frozen=True)
class Ability:
    on: str            # 什么时候
    nth: int           # 数到第几声才算；0 表示不限
    cond: tuple        # 条件（可以有多条，全满足才做）
    acts: tuple        # 动作，每个是一个字典
    max_uses: int      # 每场最多几次；0 表示不限
    mod: tuple         # (每几次, 第几次) 才做；() 表示每次


@dataclass(frozen=True)
class Compiled:
    id: str
    name: str
    tier: int
    cells: int
    base_ticks: int    # 正常速度下多少拍接满；不接雨的为 0
    cap: int           # 肚量，单位滴；不接雨的为 0
    mode: str          # ring 接满就响 / hold 接满攒着 / none 不接雨
    tags: frozenset
    fam: str
    main: str
    abils: tuple
    secs: int
    dry: int = 0                                           # 物品自己带的毛病开关，阵容里写了就盖过
    fade: int = 0
    key: str = ""                                          # 重编用：物品表编号，或 "def:" + 定义内容
    src: dict = field(default=None, compare=False, hash=False)


def budget100(item, tier, prices=PRICES):
    """一次响的预算，单位百分之一分量。"""
    secs = item["secs"]
    slow = 100 if item.get("rain") == "none" else 100 * prices["battle_secs"] // (prices["battle_secs"] - secs)
    size = prices["size"][item["cells"] - 1]
    raw = 4 * size * secs * prices["tier"][tier] * slow * item.get("cond", 100) * flaw_factor(item) // 100
    return raw // 1_000_000 - prices["tax"]


def _flaw_k():
    """物品身上直接写的毛病开关（dry、fade）按 data/systems/flaws.json 的 k 给回预算。"""
    path = DATA / "systems" / "flaws.json"
    rows = load_json("systems/flaws.json") if path.exists() else []
    return {r["strip"]["key"]: r["k"] for r in rows if r.get("strip", {}).get("op") == "eng_off"}


FLAW_K = _flaw_k()


def flaw_factor(item):
    f = 100
    for key in sorted(FLAW_K):
        if item.get(key):
            f = f * FLAW_K[key] // 100
    return f


PARTS = load_json("parts/actions.json")      # 新零件的单价写在零件表的 weight / weight_key


def price_key(act):
    kind = act["a"]
    if "price" in act:
        return act["price"]
    part = PARTS.get(kind, {})
    if "weight_key" in part:
        return part["weight_key"]
    if "weight" in part:
        return kind
    if kind in ("fall", "dump", "glue_fall"):
        return FALL_KEYS[shape_id(act.get("shape", "方"))]
    if kind == "push":
        return "push" if act.get("dir", "in") == "in" else "push_out"
    return WEIGHT_KEYS.get(kind)


def amount(act, share, budget, tune, tier, prices=PRICES):
    """share 是这个动作分到预算的百分之几。"""
    kind = act["a"]
    pool = budget * share * tune * act.get("odds", 100)      # 比真值大 10^8 倍
    if kind in NEUTRAL_UNITS:
        price = prices["neutral"][kind]
        grow = prices.get("grow_tier", [100, 100, 100, 100])[tier]      # 秒数跟等级涨（第四轮试玩；1 格小件见 grow_table）
        return max(1, pool * NEUTRAL_UNITS[kind] * grow // (price * prices["tier"][tier] * 1_000_000))
    key = price_key(act)
    price = prices["weight"][key] if key in prices["weight"] else PARTS[key]["weight"]
    return max(1, pool // (price * 1_000_000))


def _pick(value, tier):
    return value[tier] if isinstance(value, list) else value


def _compile_act(act, budget, tune, tier, prices, cap):
    out = {k: v for k, v in act.items() if k not in ("share", "v", "k_share", "top_share", "odds", "split")}
    if "share" in act:
        out["n"] = amount(act, act["share"], budget, tune, tier, prices)
        if act["a"] == "pour" and cap:                 # 灌出去的总量不许超过自己肚量的九成
            out["n"] = min(out["n"], cap * POUR_MAX_PCT // 100)
        out["n"] = max(1, out["n"] // act.get("split", 1))
    elif "v" in act:
        out["n"] = _pick(act["v"], tier)
        if act["a"] in GROW_V and not isinstance(act["v"], list):       # 写死的秒数、百分比也跟等级涨
            out["n"] = out["n"] * prices.get("grow_tier", [100, 100, 100, 100])[tier] // 100
            if act["a"] == "pour" and cap:
                out["n"] = min(out["n"], cap * POUR_MAX_PCT // 100)
    else:
        out["n"] = 0
    if "k_share" in act:
        out["k10"] = amount(act, act["k_share"] * 10, budget, tune, tier, prices)   # 十倍存，免得小数目被抹平
    if "top_share" in act:
        out["top"] = amount(act, act["top_share"], budget, tune, tier, prices)
    if "take_pct" in out:
        out["take_pct"] = _pick(out["take_pct"], tier)
    for key in ("shape", "to"):
        if key in out and out[key] != "any":
            out[key] = shape_id(out[key])
    return out


def grow_table(item, prices):
    """写死秒数的等级系数：1 格的物品用 grow_tier_small（第五轮试玩），木板没有类型照旧。同 catalog.gd 的 grow_table。"""
    if item.get("cells", 0) == 1 and item.get("fam", "") != "" and "grow_tier_small" in prices:
        return prices["grow_tier_small"]
    return prices.get("grow_tier", [100, 100, 100, 100])


def compile_item(item, tier, prices=PRICES, rules=RULES, key=None):
    """按档次把一件物品的数据算成战斗里直接能用的整数。"""
    prices = dict(prices, grow_tier=grow_table(item, prices))
    star = item.get("star")
    on_star = bool(star) and tier >= star["tier"]
    abil_src = star["abil"] if on_star and "abil" in star else item["abil"]
    tune = item.get("tune", 100)
    if on_star:
        tune = tune * star.get("tune", 100) // 100
    tags = set(item.get("tags", "")) | (set(star.get("tags", "")) if on_star else set())
    budget = budget100(item, tier, prices)
    mode = item.get("rain", "ring")
    ticks = 0 if mode == "none" else item["secs"] * rules.ticks_per_sec
    cap = 0 if mode == "none" else item["cells"] * item["secs"] * rules.drops_per_cup
    abils = tuple(
        Ability(
            on=ab["on"], nth=ab.get("nth", 0),
            cond=tuple(ab["if"]) if isinstance(ab.get("if"), list) else ((ab["if"],) if "if" in ab else ()),
            acts=tuple(_compile_act(a, budget, tune, tier, prices, cap) for a in ab["do"]),
            max_uses=ab.get("max", 0), mod=tuple(ab.get("mod", ())))
        for ab in abil_src)
    return Compiled(
        id=item["id"], name=item["name"], tier=tier, cells=item["cells"], base_ticks=ticks,
        cap=cap,
        mode=mode, tags=frozenset(tags), fam=item.get("fam", ""), main=item.get("main", ""),
        abils=abils, secs=item["secs"], dry=item.get("dry", 0), fade=item.get("fade", 0), key=key if key is not None else item["id"], src=item)


class Catalog:
    """物品表。compile 有缓存，跑大量对局时不会反复算公式。"""

    def __init__(self, items, prices=PRICES, rules=RULES):
        from .schema import check_item
        self.errors = [b for b in (check_item(it) for it in items) if b]      # 写法不认得的，入库检查报出来
        self.items = {it["id"]: it for it in items}
        self.prices, self.rules = prices, rules
        self.get = lru_cache(maxsize=None)(self._get)

    def _get(self, item_id, tier):
        if item_id not in self.items:
            raise KeyError(f"物品表里没有 {item_id}")
        return compile_item(self.items[item_id], tier, self.prices, self.rules)

    def get_def(self, defn, tier):
        """阵容里现拼的定义（第 19 节 def）：按内容缓存，内容一样就是同一件。"""
        body = json.dumps(defn, ensure_ascii=False, sort_keys=True)
        return self._get_def(body, tier)

    @lru_cache(maxsize=None)
    def _get_def(self, body, tier):
        return compile_item(json.loads(body), tier, self.prices, self.rules, key="def:" + body)

    def of(self, placed):
        """一件上架的物品：有 def 用 def，没有查表。"""
        if isinstance(placed.get("def"), dict):
            from .schema import check_item
            bad = check_item(placed["def"])
            if bad:
                raise ValueError(f"现拼的 def 写法不认得：{bad}")
            return self.get_def(placed["def"], placed.get("tier", 0))
        return self.get(placed["id"], placed.get("tier", 0))

    def recompile(self, comp, tier):
        """同一件换个档次重编（照做用）。"""
        if comp.key.startswith("def:"):
            return self._get_def(comp.key[4:], tier)
        return self.get(comp.id, tier)


def load_items(*names):
    """读 data/ 下的物品文件，默认是样品加白板件。"""
    items = []
    names = names or (*sorted(f"items/{p.name}" for p in (DATA / "items").glob("*.json")), "blanks.json",
                      *sorted(f"planks/{p.name}" for p in (DATA / "planks").glob("*.json")))
    for name in names:
        items += load_json(name)
    return apply_tune(items)


def apply_tune(items):
    """校准系数单独放在 data/tune.json，盖过物品文件里的 tune；物品文件只归写物品的人改。"""
    path = DATA / "tune.json"
    over = load_json("tune.json") if path.exists() else {}
    return [{**it, "tune": over[it["id"]]} if it["id"] in over else it for it in items]


def load_catalog(prices=PRICES, rules=RULES, items=None):
    return Catalog(items or load_items(), prices, rules)
