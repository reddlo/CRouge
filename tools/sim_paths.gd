extends SceneTree
## 开发辅助：不开画面，直接用规则层打一遍三场战斗，打印各条路的结果。调数值时用。
## 用法：godot --headless --path . -s res://tools/sim_paths.gd
## 这里只模拟战斗本身（约定、伤、债、自发约定按流程的规则手动带下去），完整流程的遍历见 tools/explore_all.gd。

const GameData := preload("res://scripts/pact/game_data.gd")
const GameFlow := preload("res://scripts/pact/game_flow.gd")
const Report := preload("res://scripts/pact/battle_report.gd")

const DEBT := [{"debtor": "xiaoke", "creditor": "monk"}]

var data


func _initialize() -> void:
	data = GameData.load_default()
	var ditch = data.build_battle("ditch", [], DEBT, {})
	ditch.run_to_end()
	_print("泥沟", ditch)
	var w0: Dictionary = GameFlow.next_wounds(ditch, DEBT)
	print("泥沟后带伤：", w0.keys())
	# 第一夜各条路：[约定, 欠账, 是否买药]
	var paths := {
		"不立约·买药": [[], DEBT, true],
		"不立约·不买药": [[], DEBT, false],
		"还钱": [["monk_bandage_kid"], [], false],
		"瓦妮护·买药": [["vani_guard_kid"], DEBT, true],
		"瓦妮护·不买药": [["vani_guard_kid"], DEBT, false],
		"记恨·买药": [["kid_stab"], DEBT, true],
		"记恨·不买药": [["kid_stab"], DEBT, false],
		"修士包瓦妮·买药": [["monk_bandage_vani"], DEBT, true],
		"瓦妮护修士·买药": [["vani_guard_monk"], DEBT, true],
	}
	var night2 := {
		"还钱": [[], ["vani_draw_kid"], ["kid_stab_vani"], ["monk_bandage_vani"]],
		"瓦妮护·买药": [["kid_shield_vani"], [], ["kid_shield_vani", "kid_stab_vani"], ["kid_shield_vani", "monk_bandage_vani"]],
		"记恨·买药": [["monk_ignore_kid"], ["monk_ignore_kid", "kid_stab_vani"], ["monk_ignore_kid", "vani_draw_kid"], ["monk_ignore_kid", "vani_guard_monk"]],
		"不立约·买药": [[], ["vani_guard_kid"], ["vani_draw_kid"], ["kid_stab_vani"], ["monk_bandage_vani"]],
		"修士包瓦妮·买药": [[], ["vani_draw_kid"], ["kid_stab_vani"]],
		"瓦妮护修士·买药": [["monk_pay_vani"], ["monk_pay_vani", "vani_draw_kid"]],
	}
	for k in paths:
		var w := w0.duplicate()
		if paths[k][2]:
			w.erase("xiaoke")
		var b = data.build_battle("slope", paths[k][0], paths[k][1], w)
		b.run_to_end()
		_print("石坡 · " + k, b)
		if not night2.has(k):
			continue
		var w2: Dictionary = GameFlow.next_wounds(b, paths[k][1])
		for extra in night2[k]:
			var held: Array = paths[k][0].duplicate()
			for e in extra:
				if not held.has(e):
					held.append(e)
			if k == "瓦妮护·买药" and extra.is_empty():
				held = []  # 撤回讨债，瓦妮那句也一起撤
			var absent := []
			var b3 = data.build_battle("ferry", held, paths[k][1], w2, absent)
			b3.run_to_end()
			_print("  渡口 · %s + %s（带伤：%s）" % [k, str(extra), str(w2.keys())], b3)
	quit(0)


func _print(title: String, b) -> void:
	var f := Report.facts(b)
	var who := []
	for u in b.allies():
		var tag := "倒" if u.down else ("濒" if u.near_death_seen else ("彩" if u.hurt_seen else "好"))
		who.append("%s%s挨%d" % [u.name, tag, f["hits_" + u.id]])
	var pacts := []
	for p in b.pacts:
		pacts.append("%s×%d" % [p.id, p.fired])
	print("%s：%s %.1f秒 | %s | %s" % [title, f["outcome"], f["duration"], " ".join(who), " ".join(pacts)])
