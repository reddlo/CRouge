extends "res://src/view/screens/screen.gd"
## 开场小课（23-tutorial 第一节）：真的跷跷板，玩家动手挂一件、挪一次，每次都按当下的摆法用规则引擎现算一场，
## 用战斗画面播。Mat 垫在板底下说话。右上一直有 Skip。
##
## 拍子（beat）：
##   hang   等玩家把那件东西从 Mat 的话框里拖到自己的架子上
##   first  播：它自己走完计时、掉下一块，板子往我方歪 → first_done 等点 Next
##   both   对面挂上同样一件，播到两边各掉一块 → 一样重就 move（等玩家把自己那件往外拖），已经更重就 heavy_done
##   moved  挪完再播 → 更重 heavy_done；还是一样重回 move
##   fill   接着同一场往下播：沾水、装满第一桶放慢，后两桶原速 → won 等点「Start day 1」
signal battle_shown(view_node: Control, opts: Dictionary, log: Array, day: int, kind: String)

const Fight := preload("res://src/shell/lesson_fight.gd")
const Battle := preload("res://src/view/battle/battle_view.gd")
const Text := preload("res://src/shell/guide_text.gd")
const BUBBLE := Rect2(300,872,1110,188)   # 右头让开我方的桶和桶旁边蹦出来的数字
const SKIP := Rect2(1392,14,190,66)
const LOOSE := Rect2(1200,884,170,164)   # 还没挂上去的那件，躺在话框右头
const NEXT := Rect2(1080,912,310,104)
const AFTER_DROP := 1.5   # 落块以后再看这么久（演出秒）才停

var battle: Control
var beat: String = ""
var my_cell: int = 0
var foe_cell: int = 0
var fight: Dictionary = {}
var said: String = ""
var said_text: String = ""
var stop_at: float = -1.0
var dip_at: float = -1.0
var one_at: float = -1.0
var flash: float = 0.0
var bob: float = 0.0
var _nonce: int = -1
var bye_in: float = -1.0
var idle: float = 0.0          # 第一拍里玩家多久没动手了
var pops: Array = []           # 第三拍：每装满一桶的演出秒 [第几桶, 秒]
var pop_n: int = 0             # 刚落定的是第几桶
var pop_t: float = 0.0         # 落定以后过了多久
const GHOST_AFTER := 3.0       # 三秒没动，那件东西自己演一遍怎么拖
const GHOST_LOOP := 2.4
var _loose: Dictionary = {}   # 还没挂上去时那件东西的卡（只算一次，见 my_card）


func _ready() -> void:
	super._ready()
	battle = Battle.new()
	battle.show_behind_parent = true
	battle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	battle.set("locked", true)
	add_child(battle)
	battle.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	battle.connect("finished", _finished)


func transparent_page() -> bool:
	return true


func reset_page() -> void:
	var n: int = int(body.get("n", 0))
	if n == _nonce and beat != "" and beat != "leaving":
		return   # 同一堂课里的重画（改了设置回来）：不从头来
	_nonce = n
	if _loose.is_empty():
		_loose = RunCards.card({"uid": 0, "id": Fight.ITEM, "tier": 0, "cell": 0})
	my_cell = 0
	foe_cell = 0
	_set_beat("hang", "hang")
	_run(false)
	set_process(true)


func _process(delta: float) -> void:
	super._process(delta)
	set_process(is_visible_in_tree())
	flash = maxf(0.0, flash - delta)
	bob += delta
	idle = idle + delta if beat == "hang" and held.is_empty() else 0.0
	if bye_in >= 0.0 and beat == "won":
		bye_in -= delta
		if bye_in < 0.0:
			_say("bye")
	pop_t += delta
	if battle != null and bool(battle.get("playing")):
		_watch()
	queue_redraw()


## 按当下的摆法真算一场，装进战斗画面。
func _run(autoplay: bool) -> void:
	fight = Fight.fight(my_cell, foe_cell)
	var o: Dictionary = (fight.opts as Dictionary).duplicate(true)
	o.merge(view.get("settings", {}), true)
	o["me_cards"] = fight.me_cards
	o["foe_cards"] = fight.foe_cards
	o["shelf_cards"] = fight.me_cards
	o["calls_need"] = fight.run.get("calls_need", [])
	o["source"] = "lesson"
	o["even_rack"] = true
	o["bare"] = true
	o["auto_fast"] = false
	o["speed"] = 1.0
	o["autoplay"] = autoplay
	stop_at = -1.0
	dip_at = -1.0
	one_at = -1.0
	var log: Array = fight.run.get("log", [])
	if not battle.call("setup", fight.me, fight.foe, log, RunData.items(), o):
		push_error("开场小课：这一场放不了（%s）" % fight.run.get("error", "日志不全"))
		send({"do": "lesson_skip"})   # 绝不把人卡在这里
		return
	_goal_line()
	battle_shown.emit(battle, fight.opts, log, 1, "lesson")


## 桶上方那句「Fill 3 buckets first to win.」：装桶那一拍才挂出来，前面不抢 Mat 的话。
func _goal_line() -> void:
	var replay: Object = battle.get("replay")
	if replay != null and replay.get("options") is Dictionary:
		(replay.get("options") as Dictionary)["hide_goal"] = not beat in ["fill", "won"]
		(replay.get("options") as Dictionary)["hide_count"] = true


## 日志第 tick 拍在演出里是第几秒。
func _sec(tick: int) -> float:
	return float(battle.get("replay").get("score").call("time_for_tick", float(tick)))


func _play_to_drop() -> void:
	var log: Array = fight.run.get("log", [])
	var last: int = maxi(Fight.first_drop(log, 0), Fight.first_drop(log, 1))
	stop_at = _sec(last) + AFTER_DROP if last >= 0 else 3.0


func _watch() -> void:
	var clock: float = float(battle.get("clock"))
	if stop_at >= 0.0 and clock >= stop_at:
		stop_at = -1.0
		battle.call("pause")
		_arrived()
	elif beat == "fill":
		if dip_at >= 0.0 and clock >= dip_at:
			dip_at = -1.0
			battle.call("set_speed", 0.5)
			_say("heavier")
		elif one_at >= 0.0 and clock >= one_at:
			one_at = -1.0
			battle.call("set_speed", 1.0)
			_say("one")
		while not pops.is_empty() and clock >= float(pops[0][1]):
			pop_n = int(pops.pop_front()[0])
			pop_t = 0.0
			if pop_n >= 2:
				_say("two" if pop_n == 2 else "three")   # 话跟着桶数走，第三桶满了直接说赢了


## 播到该停的地方了：看两边现在各压了多少，决定 Mat 说哪句、下一拍是什么。
func _arrived() -> void:
	var log: Array = fight.run.get("log", [])
	var w: Array = Fight.weights_at(log, int(float(battle.get("frame").get("tick"))))
	match beat:
		"first":
			_set_beat("first_done", "works")
		"both", "moved":
			if int(w[0]) > int(w[1]):
				flash = 2.4
				_set_beat("heavy_done", "counts" if beat == "moved" else "far_already")
			elif int(w[0]) < int(w[1]):
				_set_beat("move", "lighter")
			else:
				_set_beat("move", "even" if beat == "both" else "still_even")


func _finished() -> void:
	if beat == "fill":
		pop_n = 3
		_set_beat("won", "three")
		bye_in = 2.4   # 先让「三桶，赢了」停一会儿，再说告别那句


func _set_beat(name: String, line: String) -> void:
	beat = name
	_say(line)
	idle = 0.0
	if battle != null and bool(battle.get("ready_to_play")):
		_goal_line()
	held = {}
	pressed = {}
	dragged = false
	queue_redraw()


func _say(key: String) -> void:
	said = key
	said_text = Text.lesson_line(key).replace("{n}", str(Fight.factor_of(my_cell)))


## 我方第 cell 格在画面上的位置（战斗画面的横杆，小课里每格一样宽）。
func slot_rect(cell: int) -> Rect2:
	var r: Rect2 = battle.get("frame").call("item_rect", {"side": 0, "cell": cell, "cells": 1})
	return Rect2(r.position.x, 132, r.size.x, 240)


func my_card() -> Dictionary:
	var cards: Array = fight.get("me_cards", [])
	# 卡片在这里只取现成的，不当场算：点了 Skip 以后外壳在后台线程开局，主线程再碰规则的缓存会两头撞上
	return cards[0] if not cards.is_empty() else _loose


func paint() -> void:
	if beat == "leaving":
		_bubble()
		return
	button("skip", SKIP, "Skip", {"do": "lesson_skip"}, false, "", 30)
	var dragging: bool = not held.is_empty()
	if beat in ["hang", "move"]:
		_slots(dragging)
	if beat in ["move", "heavy_done"]:   # 两边正往下掉的那一拍不画：对面的播报条就在这一行，会压上去（试玩 r47）
		_factors()
	_bubble()
	if beat == "hang" and not dragging:
		target("item", LOOSE, {}, "", my_card(), true)
		item(my_card(), LOOSE.grow(-8))
		if idle < GHOST_AFTER:
			_nudge(Vector2(LOOSE.get_center().x, LOOSE.position.y - 6), -PI * 0.5)
		else:
			_ghost()
	elif beat == "move" and not dragging and my_cell > 0:
		var r := slot_rect(my_cell)
		target("item", r, {}, "", my_card(), true)
		Cut.outline(self, r.grow(4), LIVE, 5)
		if my_cell < Fight.cells():
			_nudge(Vector2(r.end.x + 30, r.get_center().y), 0.0)
	if beat in ["first_done", "heavy_done"]:
		button("next", NEXT, "Next", {}, true, "", 40)
	elif beat == "won":
		button("next", NEXT, "Start day 1", {"do": "lesson_done"}, true, "", 34)
	if beat in ["fill", "won"] and pop_n > 0:
		_pop()
	if dragging:
		var size := Vector2(150, 150)
		item(my_card(), Rect2(pointer - size * 0.5, size))


## 三秒没动手：那件东西的虚影自己从话框往上走到第一个钩子，一遍一遍演到玩家动手。关了动效就画一条虚线。
func _ghost() -> void:
	var from: Vector2 = LOOSE.get_center()
	var to: Vector2 = slot_rect(1).get_center()
	var tex: Texture2D = Art.get_art(my_card()).get("base")
	if motion == 0:
		draw_dashed_line(from + Vector2(0, -70), to + Vector2(0, 90), LIVE, 6.0, 18.0)
		_nudge(to + Vector2(0, 96), -PI * 0.5)
		return
	var u: float = fmod(idle - GHOST_AFTER, GHOST_LOOP) / GHOST_LOOP
	var k: float = smoothstep(0.08, 0.68, u)
	var fade: float = 1.0 - smoothstep(0.82, 1.0, u)
	var at: Vector2 = from.lerp(to, k)
	draw_dashed_line(from + Vector2(0, -70), at, Color(LIVE, 0.8 * fade), 5.0, 18.0)
	if tex != null:
		stamp(tex, Rect2(at - Vector2(70, 70), Vector2(140, 140)), Color(1, 1, 1, 0.85 * fade))
	if k >= 1.0:
		_dashed(slot_rect(1).grow(-5), Color(LIVE, fade), 6.0)


## 装满一桶：我方桶旁边蹦出一个大数字，落定一下。
func _pop() -> void:
	if pop_t > 1.6 and beat != "won":
		return
	var hang: Vector2 = battle.get("frame").call("bucket", 0)
	var grow: float = 1.0 + 0.5 * (1.0 - smoothstep(0.0, 0.22, pop_t)) if motion > 0 else 1.0
	var at := Vector2(hang.x - 176, hang.y + 104)
	var r: float = 62.0 * grow
	draw_circle(at, r + 7, INK)
	draw_circle(at, r, LIVE)
	words(Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), str(pop_n), roundi(84 * grow), INK, true, 1)


## 能挂的格子：虚线框；拖着的时候指针底下那格亮橙色。
func _slots(dragging: bool) -> void:
	for cell: int in range(1, Fight.cells() + 1):
		if beat == "move" and cell == my_cell:
			continue
		var r := slot_rect(cell)
		target("slot%d" % cell, r, {"cell": cell})
		var hot: bool = dragging and focus_id == "slot%d" % cell
		var color: Color = LIVE if hot else Color(INK, 0.55 if dragging else 0.3)
		_dashed(r.grow(-5), color, 6.0 if hot else 4.0)


func _dashed(r: Rect2, color: Color, thick: float) -> void:
	var corners: Array[Vector2] = [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for i: int in 4:
		draw_dashed_line(corners[i], corners[(i + 1) % 4], color, thick, 16.0)


## 三段的倍数牌，画在我方架子底下；刚看出「更重」的那两秒，物品所在那段亮橙色。
func _factors() -> void:
	var per: int = int(RunData.rules()["cells_per_seg"])
	for z: int in 3:
		var a := slot_rect(z * per + 1)
		var b := slot_rect(mini((z + 1) * per, Fight.cells()))
		var box := Rect2(a.position.x + 4, 378, b.end.x - a.position.x - 8, 44)
		var mine: bool = my_cell > 0 and Fight.zone_of(my_cell) == z
		var lit: bool = mine and flash > 0.0 and (motion == 0 or fmod(flash, 0.5) > 0.2)
		slab(box, LIVE if lit else (INK if mine else PLUM))
		words(box, "%s x%d" % [["Inner", "Middle", "Outer"][z], int(RunData.rules()["arms"][z])], 28, INK if lit else PAPER, true, 1)


## Mat 的话框：板子正下方冒出来的一条纸，左头是 Mat 自己。
func _bubble() -> void:
	shape([940, -26, 980, -26, 960, -58], INK, Vector2(0, BUBBLE.position.y + 28))
	slab(BUBBLE.grow(5), INK)
	slab(BUBBLE, PAPER)
	standing("垫子", BUBBLE.position.x + 110, BUBBLE.position.y + 124, 196)
	slab(Rect2(BUBBLE.position.x + 46, BUBBLE.end.y - 54, 130, 44), PLUM)
	words(Rect2(BUBBLE.position.x + 46, BUBBLE.end.y - 54, 130, 44), show_of("垫子"), 28, PAPER, true, 1)
	var right: float = NEXT.position.x - 24 if beat in ["first_done", "heavy_done", "won", "hang"] else BUBBLE.end.x - 30
	var x: float = BUBBLE.position.x + 222
	var box := Rect2(x, BUBBLE.position.y + 14, right - x, BUBBLE.size.y - 28)
	# 最后一行不留孤零零一个词：有的话把行收窄一点
	var px: int = roundi(40 * (1.25 if large else 1.0))
	var rows: PackedStringArray = plate.rows_of(_body, said_text, px, box.size.x)
	var widest: float = 0.0
	for row: String in rows:
		widest = maxf(widest, width(_body, row, px))
	if rows.size() <= 3 and widest > 0.0 and widest < box.size.x:
		box.size.x = widest + 6
	words(box, said_text, 40, INK, false, 0, 3)


## 一个会动一动的小箭头，告诉人「拖它」。angle 0 朝右。
func _nudge(at: Vector2, angle: float) -> void:
	var push: float = 8.0 * absf(sin(bob * 3.2)) if motion > 0 else 0.0
	var dir := Vector2.RIGHT.rotated(angle)
	var side := dir.orthogonal()
	var tip: Vector2 = at + dir * (26 + push)
	var base: Vector2 = at + dir * push
	draw_colored_polygon(PackedVector2Array([tip, base + side * 20, base - side * 20]), LIVE)
	draw_polyline(PackedVector2Array([tip, base + side * 20, base - side * 20, tip]), INK, 4.0, true)


## 发出「上完了」「跳过」以后这一页就不再动：外壳接着在后台线程开局，这里不许再算战斗、再接拖放。
func send(action: Dictionary) -> void:
	if str(action.get("do", "")) in ["lesson_done", "lesson_skip"]:
		if beat == "leaving":
			return
		beat = "leaving"
		stop_at = -1.0
		battle.call("pause")
	super.send(action)


func activate(z: Dictionary) -> void:
	if beat == "leaving":
		return
	if z.id == "next" and beat == "first_done":
		foe_cell = 1
		_set_beat("both", "same")
		_run(true)
		_play_to_drop()
	elif z.id == "next" and beat == "heavy_done":
		_set_beat("fill", "watch_bucket")   # 换一句，不然看着像没点上
		var log: Array = fight.run.get("log", [])
		var dip: int = Fight.tick_of(log, "沾")
		var one: int = Fight.tick_of(log, "声", 1)
		dip_at = _sec(dip) if dip >= 0 else -1.0
		one_at = _sec(one) + 0.4 if one >= 0 else -1.0
		pops.clear()
		pop_n = 0
		for n: int in [1, 2, 3]:
			var full: int = Fight.tick_of(log, "声", n)
			if full >= 0:
				pops.append([n, _sec(full) + 0.25])
		battle.call("play")
	else:
		super.activate(z)


func drop(z: Dictionary) -> void:
	held = {}
	if beat == "leaving":
		return
	var cell: int = int(z.get("action", {}).get("cell", 0)) if str(z.get("id", "")).begins_with("slot") else 0
	if cell <= 0:
		if beat in ["hang", "move"]:
			_say("miss")   # 没放到钩子上：东西回原处，Mat 说一句，哪一拍都不变
		return
	my_cell = cell
	_set_beat("first" if beat == "hang" else "moved", "wait" if beat == "hang" else "watch")
	_run(true)
	_play_to_drop()


func back() -> void:
	held = {}
	queue_redraw()


## 走查和测试读：这一刻是哪一拍、Mat 说的是哪句、东西挂在哪儿。
func guide_report() -> Dictionary:
	var log: Array = fight.get("run", {}).get("log", [])
	return {"beat": beat, "say": said, "text": said_text, "my_cell": my_cell, "foe_cell": foe_cell,
		"playing": bool(battle.get("playing")), "clock": snappedf(float(battle.get("clock")), 0.01),
		"weights": Fight.weights_at(log, int(float(battle.get("frame").get("tick")))) if bool(battle.get("ready_to_play")) else [0, 0],
		"winner": int(fight.get("run", {}).get("winner", -9))}
