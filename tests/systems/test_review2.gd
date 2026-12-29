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


# ---------- 物品线转来：靠抖动肚里那件的宿主要放行 ----------

const L := preload("res://tests/systems/effect_lab.gd")
const LAB := preload("res://tests/systems/plank_lab.gd")


func test_shake_hosts_take_inner(t) -> void:
	for id in ["xuanhu", "jiacenghu", "kaqiao"]:
		var r := S.nest(H.hand(1, id, 0, 1), H.hand(2, "gundan", 0, 4))
		t.ok(r["ok"], "%s 不接雨，但抖得动肚里那件，套得进去 %s" % [id, str(r.get("error", ""))])
	# 不接雨又没有 shake 的照旧拒
	var c := L.cat()
	var plain_none := ""
	for id in c.items:
		var d: Dictionary = H.db()["items"].get(id, {})
		if str(d.get("rain", "ring")) != "ring" and not preload("res://src/systems/ops_belly.gd").shakes_self(d) and int(d.get("cells", 1)) >= 2:
			plain_none = str(id)
			break
	if plain_none != "":
		t.refused(S.nest(H.hand(1, plain_none, 0, 1), H.hand(2, "gundan", 0, 4)), "never trigger", "%s 不接雨也不抖，照旧不让套" % plain_none)


func test_shake_host_inner_moves_in_battle(t) -> void:
	var c := L.cat()
	var ids := LAB.pool(c)
	for id in ["xuanhu", "jiacenghu", "kaqiao"]:
		var moved := false
		for n in 12:
			var st := L.setup("nest_shake_" + id, n, id, 0, ids, c)
			var with: Array = st["shelf"].duplicate(true)
			var inner := L.hand(99, "gundan", 0, 0)
			var r := S.nest(with[st["host"]], inner)
			if not r["ok"]:
				break
			with[st["host"]] = r["item"]
			if L.differs(L.fight(with, st["foe"], {}, c), L.fight(st["shelf"], st["foe"], {}, c)):
				moved = true
				break
		t.ok(moved, "%s 肚里套一件滚蛋，真打一场确实动过" % id)
