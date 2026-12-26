"""自动加载各线试做的新零件：tools/proto/ext/<线名>.py。

一个 ext 文件可以直接往 ACTIONS、TRIGGERS、CONDITIONS 里塞，也可以在模块里定义同名字典，
这里统一并进去。认得的名字：
  ACTIONS      动作名 → fn(b, u, act, ev, pct)                    （heavy/actions.py）
  TRIGGERS     触发名 → (事件种类, fn(u, ev))                       （heavy/triggers.py）
  CONDITIONS   条件名 → fn(b, u, ev)                                （heavy/triggers.py）
  ITEM_TARGETS 物品目标名 → fn(b, u) 返回列表                       （heavy/targets.py）
  WEIGHT_KEYS  动作名 → 单价键；PRICE_WEIGHT 单价键 → 单价×100       （heavy/formula.py、prices）
  NEUTRAL      动作名 → (单价×100, 计价单位)，跟档次涨的那一类        （heavy/formula.py）
名字和现有的重了直接报错，不许悄悄盖掉。规则引擎线收进 heavy/ 和 GDScript 以后，从 ext/ 里删掉。
"""
import importlib.util
from pathlib import Path

EXT_DIR = Path(__file__).resolve().parent.parent / "ext"
LOADED = []


def _merge(target, extra, what, src):
    for key, value in extra.items():
        if key in target and target[key] is not value:
            raise SystemExit(f"{src}：{what} {key} 和已有的重名")
        target[key] = value


def load_all():
    from . import actions, formula, targets, triggers
    from .rules import PRICES
    if LOADED or not EXT_DIR.is_dir():
        return LOADED
    for path in sorted(EXT_DIR.glob("*.py")):
        if path.name.startswith("_"):
            continue
        spec = importlib.util.spec_from_file_location(f"heavy_ext_{path.stem}", path)
        mod = importlib.util.module_from_spec(spec)
        try:
            spec.loader.exec_module(mod)
        except Exception as err:          # 报清楚是哪个文件，不吞
            raise SystemExit(f"加载 {path} 出错：{err!r}") from err
        src = path.name
        _merge(actions.ACTIONS, getattr(mod, "ACTIONS", {}), "动作", src)
        _merge(triggers.TRIGGERS, getattr(mod, "TRIGGERS", {}), "触发", src)
        _merge(triggers.CONDITIONS, getattr(mod, "CONDITIONS", {}), "条件", src)
        _merge(targets.ITEM_EXT, getattr(mod, "ITEM_TARGETS", {}), "物品目标", src)
        _merge(formula.WEIGHT_KEYS, getattr(mod, "WEIGHT_KEYS", {}), "单价键", src)
        _merge(PRICES["weight"], getattr(mod, "PRICE_WEIGHT", {}), "单价", src)
        for name, (price, unit) in getattr(mod, "NEUTRAL", {}).items():
            _merge(PRICES["neutral"], {name: price}, "单价", src)
            _merge(formula.NEUTRAL_UNITS, {name: unit}, "计价单位", src)
        LOADED.append(src)
    return LOADED
