"""读战斗常数和价目表。战斗里用到的数全部来自这里，别的文件不写死数字。"""
import json
from dataclasses import dataclass, fields, replace
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
DATA = ROOT / "data"                   # 和 GDScript 引擎读同一份
FIXTURES = ROOT / "tests" / "fixtures"
PROTO = Path(__file__).resolve().parent.parent

SQ, RD, SF, GS = 0, 1, 2, 3            # 方 圆 软 气
SHAPE_NAMES = ("方", "圆", "软", "气")
SEG_NAMES = ("近段", "中段", "梢段")
TIER_NAMES = ("薄", "厚", "实", "沉")
POSTURE_NAMES = {1: "低", 0: "平", -1: "高"}


def shape_id(name):
    return SHAPE_NAMES.index(name)


@dataclass(frozen=True)
class Rules:
    ticks_per_sec: int
    drops_per_cup: int
    arms: tuple
    cells_per_seg: int
    rain_stagger: int
    rate_cap: int
    react_cd: int
    chain_max: int
    leak_pct: int
    gas_leak_pct: int
    tilt_div: int
    roll_ticks: int
    count_from: int
    call_ticks: int
    calls_need: int
    rise_start: int
    rise_step: int
    rise_n: int
    ebb_max: int
    flow_max: int
    end_tick: int
    goo_w_per_sec: int
    goo_cap: int
    goo_rest: int
    goo_spill: int
    money_w: int
    money_max: int
    belly_cap: int
    plank_cap: int
    nested_pct: int
    nested_max: int
    nested_room_pct: int
    relid_ticks: int
    nail_div: int
    nail_deadline: int
    water_line: tuple
    cells_by_day: tuple
    tier_avg_by_day: tuple
    call_ramp: tuple = ()          # 每桶最短时间：第 1、2、3… 桶至少几拍（最后一个数管以后各桶）；空 = 照 call_ticks
    call_ramp_late: tuple = ()     # (从第几拍起, 每桶至少几拍)：后半场每桶最短时间缩短；空 = 不换

    def but(self, **changes):
        """返回改了几个常数的新副本，做实验用。"""
        return replace(self, **changes)


def load_json(name, base=DATA):
    path = base / name
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as err:
        raise SystemExit(f"读不了数据文件 {path}：{err}") from err


def load_rules():
    raw = load_json("rules.json")
    known = {f.name for f in fields(Rules)}
    unknown = {k for k in raw if not k.startswith("_")} - known
    if unknown:
        raise SystemExit(f"rules.json 里有不认识的常数：{sorted(unknown)}")
    return Rules(**{k: tuple(v) if isinstance(v, list) else v
                    for k, v in raw.items() if k in known})


RULES = load_rules()
PRICES = load_json("prices.json")
