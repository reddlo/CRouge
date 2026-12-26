## 代码审查第二轮（docs/reports/2026-12-26-code-review-2.json）归功能系统线的几条。
extends RefCounted

const H := preload("res://tests/systems/h.gd")
const S := preload("res://src/systems/ops.gd")


# ---------- 一局骨架与经济 11：原装两件合不成 ----------

func test_e11_every_original_pair_merges(t) -> void:
	var bad: Array = []
	var ids: Array = H.db()["items"].keys()
	ids.sort()
	for id in ids:
		for tier in range(3):
			var r := S.merge(H.hand(1, str(id), tier, 1), H.hand(2, str(id), tier, 0))
			if not r["ok"]:
				bad.append("%s %d 档：%s" % [id, tier, r["error"]])
	t.eq(bad.size(), 0, "原装同名同档两件每一档都合得成 %s" % str(bad.slice(0, 5)))


func test_e11_smart_bot_skips_failed_merge(t) -> void:
	# 两件同名同档，合了以后会撞（a 装了赶早，b 带闷痕）：会摆的自动玩家不能一直试这一对
	var big := H.host3()
	var s := RunFlow.new_run(3, "plain", 0, {"runs": 5})
	s["day"] = 5
	s["shelf"] = []
	s["bag"] = []
	var a := RunShelf.new_item(s, big, 1)
	a["cell"] = 1
	a["mouth"] = {"part": "k05"}
	var b := RunShelf.new_item(s, big, 1)
	b["cell"] = 4
	b["dents"] = [{"id": "men"}]
	s["shelf"] = [a, b]
	var v := RunFlow.view(s)
	var tried := BotSmart.safe_merge(v, s)
	t.eq(tried, {}, "合不成的那一对跳过，接着买和摆")
