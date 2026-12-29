extends RefCounted
## 第一场真的战斗里停一下说的几句（23-tutorial 第二节）：头一次出现时停，各说一句，点一下继续。
## 只读这一场的日志排出哪一秒停、指哪儿；不改日志、不改胜负。牌子不盖它指的东西。

const Cut := preload("res://src/view/common/cut_theme.gd")
const Frame := preload("res://src/view/battle/battle_frame.gd")
const Replay := preload("res://src/view/battle/battle_replay.gd")
const SIZE := Vector2(760,124)
const SKIP := Vector2(150,58)
const AFTER := 0.55   # 那件事落定以后再过这么久才停，先让人看见它发生


## spec：{"coach": ["trigger","fill","slow","nails"], "texts": {...}}。回按时间排好的几拍：
## {"key", "t"（演出秒）, "text", "ref"（指哪件物品，没有是空串）, "side"（指哪边的桶，-1 不指）}。
static func plan(replay: Replay, spec: Dictionary) -> Array:
	var out: Array = []
	var want: Array = spec.get("coach", []) if spec.get("coach") is Array else []
	var texts: Dictionary = spec.get("texts", {}) if spec.get("texts") is Dictionary else {}
	var events: Array = replay.score.events
	var found := {}
	if want.has("nails") and int(replay.options.get("nails", 0)) > 0:
		out.append({"key": "nails", "t": 0.6, "text": str(texts.get("nails", "")), "ref": "", "side": -1, "board": true})
	for i: int in events.size():
		var e: Dictionary = events[i]
		var k := str(e.get("k", ""))
		var src := str(e.get("s", ""))
		if k == "响" and src.begins_with("0:") and want.has("trigger") and not found.has("trigger") and replay.cards.has(src):
			found["trigger"] = true
			out.append({"key": "trigger", "t": _settled(replay, i), "ref": src, "side": -1,
				"text": str(texts.get("trigger", "")).replace("{item}", _name(replay, src))})
		elif k == "沾" and want.has("fill") and not found.has("fill"):
			found["fill"] = true
			var side := clampi(int(str(e.get("o", "0"))), 0, 1)
			out.append({"key": "fill", "t": float(replay.score.hits[i]) + AFTER, "ref": "", "side": side,
				"text": str(texts.get("fill_me" if side == 0 else "fill_foe", ""))})
		elif k == "口" and want.has("slow") and not found.has("slow"):
			var how := str(e.get("x", {}).get("how", ""))
			var obj := str(e.get("o", ""))
			if how in ["糊", "盖"] and obj.begins_with("0:") and src.begins_with("1:") and replay.cards.has(obj):
				found["slow"] = true
				out.append({"key": "slow", "t": float(replay.score.hits[i]) + AFTER, "ref": obj, "side": -1,
					"text": str(texts.get("slow" if how == "糊" else "freeze", "")).replace("{item}", _name(replay, obj)).replace("{foe}", _name(replay, src))})
	out = out.filter(func(b: Dictionary) -> bool: return str(b.text) != "" and float(b.t) < replay.score.duration - 0.2)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.t) < float(b.t))
	return out


## 物品响了以后它带出来的那一下（落块之类）落定的时刻；没带出什么就用它自己的。
static func _settled(replay: Replay, i: int) -> float:
	var events: Array = replay.score.events
	var t := float(replay.score.hits[i])
	for j: int in range(i + 1, mini(i + 8, events.size())):
		if int(events[j].get("c", -1)) == int(events[i].get("i", -2)) and str(events[j].get("k", "")) == "落":
			t = float(replay.score.hits[j])
			break
	return t + AFTER


static func _name(replay: Replay, ref: String) -> String:
	return str(replay.cards.get(ref, {}).get("name", "It"))


## 牌子放哪儿：指物品的放在它下面，指桶的放在桶往里的一侧，指板子的放在板子上方。回 {box, tip}。
static func place(f: Frame, items: Dictionary, beat: Dictionary) -> Dictionary:
	var ref := str(beat.get("ref", ""))
	if ref != "" and items.has(ref):
		var r: Rect2 = (items[ref] as Control).get_rect()
		var x := clampf(r.get_center().x - SIZE.x * 0.5, 24, 1920 - 24 - SIZE.x)
		return {"box": Rect2(Vector2(x, r.end.y + 22), SIZE), "tip": Vector2(r.get_center().x, r.end.y + 6)}
	var side := int(beat.get("side", -1))
	if side >= 0:
		var hang := f.bucket(side)
		var dir := Frame.sign_side(side)
		var x := hang.x - dir * 150 - (SIZE.x if dir > 0 else 0.0)
		var y := clampf(hang.y + 150, 760, 836)
		return {"box": Rect2(Vector2(x, y), SIZE), "tip": Vector2(hang.x - dir * 118, y + SIZE.y * 0.5)}
	return {"box": Rect2(Vector2(960 - SIZE.x * 0.5, 430), SIZE), "tip": Vector2(960, 590)}


static func skip_rect(box: Rect2) -> Rect2:
	return Rect2(box.end.x - SKIP.x - 12, box.position.y + (box.size.y - SKIP.y) * 0.5, SKIP.x, SKIP.y)


static func draw(c: Control, f: Frame, items: Dictionary, beat: Dictionary, go: String) -> void:
	if beat.is_empty():
		return
	var p := place(f, items, beat)
	var box: Rect2 = p.box
	var tip: Vector2 = p.tip
	# 指的那件描一圈橙
	var ref := str(beat.get("ref", ""))
	if ref != "" and items.has(ref):
		Cut.outline(c, (items[ref] as Control).get_rect().grow(6), Cut.ORANGE, 6)
	# 箭头：从牌子边上伸到要指的地方
	var from := Vector2(clampf(tip.x, box.position.x + 30, box.end.x - 30), clampf(tip.y, box.position.y, box.end.y))
	var dir := (tip - from).normalized() if tip.distance_to(from) > 1.0 else Vector2.UP
	var wide := dir.orthogonal() * 20.0
	c.draw_colored_polygon(PackedVector2Array([from + wide, from - wide, tip]), Cut.INK)
	Cut.slab(c, box.grow(5), Cut.INK)
	Cut.slab(c, box, Cut.ORANGE)
	var skip := skip_rect(box)
	var words := Rect2(box.position.x + 20, box.position.y + 8, skip.position.x - box.position.x - 34, box.size.y - 46)
	var point := Cut.px(30)
	var rows := Cut.wrap(Cut.body(), str(beat.get("text", "")), point, words.size.x)
	var step := minf(point * 1.2, words.size.y / maxf(1.0, rows.size()))
	var top := words.position.y + (words.size.y - step * rows.size()) * 0.5
	for i: int in rows.size():
		Cut.text(c, rows[i], Rect2(words.position.x, top + step * i, words.size.x, step), point, Cut.INK, false, HORIZONTAL_ALIGNMENT_LEFT)
	Cut.text(c, go, Rect2(words.position.x, box.end.y - 38, words.size.x, 30), Cut.px(22), Cut.INK, true, HORIZONTAL_ALIGNMENT_LEFT)
	Cut.slab(c, skip, Cut.INK)
	Cut.text(c, "Skip", skip, Cut.px(26), Cut.PAPER, true)
