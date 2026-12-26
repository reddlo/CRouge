"""规则改了以后重写 tests/rules/frozen/ 的日志（物品定义照旧内嵌，不动）。py -3 -m heavy.refreeze"""
import json

from .engine import run_battle
from .lab import ctx
from .rules import FIXTURES


def main():
    rules, catalog = ctx()
    for path in sorted((FIXTURES.parent / "rules" / "frozen").glob("*.json")):
        fx = json.loads(path.read_text(encoding="utf-8"))
        r = run_battle(fx["me"], fx["foe"], fx["line"], catalog, rules, nails=fx.get("nails", 0), log=True)
        fx["result"] = {"winner": r.winner, "reason": r.reason, "ticks": r.ticks, "pressure": list(r.pressure)}
        fx["log"] = r.events
        path.write_text(json.dumps(fx, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
        print(path.name, len(r.events))


if __name__ == "__main__":
    main()
