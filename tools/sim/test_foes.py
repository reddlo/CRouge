"""模拟台交出去的住户和野物数据，守几条线（14-playtest3 第二节第 10 条、统筹 12-26 定的尺子）。

  py -3 -X utf8 tools/sim/test_foes.py
"""
import json
import unittest
from pathlib import Path

FOES = Path(__file__).resolve().parents[2] / "data" / "foes"
HEFTS = {"轻", "差不多", "沉"}
OLD_KEYS = {"win", "win_habit", "gain", "gain_twin"}


def day_rows(day):
    return json.loads((FOES / f"d{day}.json").read_text(encoding="utf-8"))


def wilds():
    return json.loads((FOES / "wild.json").read_text(encoding="utf-8"))


class WildTest(unittest.TestCase):
    def test_every_wild_day_has_heft(self):
        for w in wilds():
            for day in w["by_day"]:
                self.assertIn(w.get("heft", {}).get(day), HEFTS, f"{w['name']} 第{day}天没标轻重")

    def test_wild_not_harder_than_night(self):
        """野物对会摆的玩家的胜率不高过当晚住户的平均（多一场的误差算没超）。"""
        for w in wilds():
            for day, got in w.get("smart", {}).items():
                self.assertLessEqual(got["win"], got["foe_avg"] + 2, f"{w['name']} 第{day}天比当晚住户狠")

    def test_heavy_wild_keeps_key_item(self):
        for w in wilds():
            for day, items in w["by_day"].items():
                self.assertIn(w["key"], [u["id"] for u in items], f"{w['name']} 第{day}天花招件被拿掉了")


class FoeTest(unittest.TestCase):
    def test_new_ruler_only(self):
        """定稿只留新尺子量的 smart、casual。"""
        for day in range(1, 9):
            for r in day_rows(day):
                self.assertFalse(OLD_KEYS & set(r), f"{r['id']} 还有旧字段 {sorted(OLD_KEYS & set(r))}")

    def test_key_items_on_shelf(self):
        """战前那句说的花招件得真在架上。"""
        for day in range(1, 9):
            for r in day_rows(day):
                ids = [u["id"] for u in r["items"]]
                self.assertIn(r["key"][0], ids, f"{r['id']} 架上没有 {r['key'][0]}")


if __name__ == "__main__":
    unittest.main()
