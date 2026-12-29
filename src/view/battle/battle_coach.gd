extends RefCounted
## 第一场真的战斗里停一下说的几句（23-tutorial 第二节）：头一次出现时停，各说一句，点一下继续。
## 只读这一场的日志排出哪一秒停、指哪儿；不改日志、不改胜负。牌子不盖它指的东西。

const Cut := preload("res://src/view/common/cut_theme.gd")
const Frame := preload("res://src/view/battle/battle_frame.gd")
const Replay := preload("res://src/view/battle/battle_replay.gd")
const Plate := preload("res://src/view/screens/guide_plate.gd")
const SIZE := Vector2(720,124)
const SKIP := Vector2(170,58)
const AFTER := 0.55   # 那件事落定以后再过这么久才停，先让人看见它发生


## spec：{"coach": ["roll","slow","nails"], "texts": {...}}。回按时间排好的几拍：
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
		var how := str(e.get("x", {}).get("how", "")) if e.get("x") is Dictionary else ""
		if k in ["移", "减"] and how == "滚" and str(e.get("o", "")).begins_with("0/") and want.has("roll") and not found.has("roll"):
			# 我方的球第一次滚走（滚到别的段、滚到对面、滚下板都算）
			found["roll"] = true
			out.append({"key": "roll", "t": float(replay.score.hits[i]) + AFTER, "ref": "", "side": -1, "text": str(texts.get("roll", ""))})
		elif k == "口" and want.has("slow") and not found.has("slow"):
			var obj := str(e.get("o", ""))
			if how in ["糊", "盖"] and obj.begins_with("0:") and src.begins_with("1:") and replay.cards.has(obj):
				found["slow"] = true
				out.append({"key": "slow", "t": float(replay.score.hits[i]) + AFTER, "ref": obj, "side": -1,
					"text": str(texts.get("slow" if how == "糊" else "freeze", "")).replace("{item}", _name(replay, obj)).replace("{foe}", _name(replay, src))})
	out = out.filter(func(b: Dictionary) -> bool: return str(b.text) != "" and float(b.t) < replay.score.duration - 0.2)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.t) < float(b.t))
	return out


static func _name(replay: Replay, ref: String) -> String:
	return str(replay.cards.get(ref, {}).get("name", "It"))


## 牌子放哪儿：固定在板子正下方、支架那一块（那里只有支架的画，没有播报、分量签、物品和按钮）。
## 指的那件物品另描一圈橙框，牌子不贴着它。回 {box}。
## 第 8 晚说钉子那句：支架上挂着「还差多少」的牌子，改放到两排架子底下正中。
static func place(_f: Frame, _items: Dictionary, beat: Dictionary) -> Dictionary:
	return {"box": Rect2(Vector2(960 - SIZE.x * 0.5, 404 if bool(beat.get("board", false)) else 812), SIZE)}


static func skip_rect(box: Rect2) -> Rect2:
	return Rect2(box.end.x - SKIP.x - 12, box.position.y + (box.size.y - SKIP.y) * 0.5, SKIP.x, SKIP.y)


static func draw(c: Control, f: Frame, items: Dictionary, beat: Dictionary, go: String, hide: String = "Hide tips") -> void:
	if beat.is_empty():
		return
	var p := place(f, items, beat)
	var box: Rect2 = p.box
	# 指的那件描一圈橙
	var ref := str(beat.get("ref", ""))
	if ref != "" and items.has(ref):
		Cut.outline(c, (items[ref] as Control).get_rect().grow(6), Cut.ORANGE, 6)
	Cut.slab(c, box.grow(5), Cut.INK)
	Cut.slab(c, box, Cut.ORANGE)
	var skip := skip_rect(box)
	var words := Rect2(box.position.x + 20, box.position.y + 8, skip.position.x - box.position.x - 34, box.size.y - 46)
	var point := Cut.px(30)
	var rows := Plate.rows_of(Cut.body(), str(beat.get("text", "")), point, words.size.x)   # 最后一行不留孤零零一个词
	var step := minf(point * 1.2, words.size.y / maxf(1.0, rows.size()))
	var top := words.position.y + (words.size.y - step * rows.size()) * 0.5
	for i: int in rows.size():
		Cut.text(c, rows[i], Rect2(words.position.x, top + step * i, words.size.x, step), point, Cut.INK, false, HORIZONTAL_ALIGNMENT_LEFT)
	Cut.text(c, go, Rect2(words.position.x, box.end.y - 38, words.size.x, 30), Cut.px(22), Cut.INK, true, HORIZONTAL_ALIGNMENT_LEFT)
	Cut.slab(c, skip, Cut.INK)
	Cut.text(c, hide, skip, Cut.px(24), Cut.PAPER, true)
