class_name ItemCard
extends Control
## 第一层为物品剖面及效果，第二层只解释当前带点的词。

const Cut := preload("res://src/view/common/cut_theme.gd")
const Item := preload("res://src/view/common/item_view.gd")
const WORDS := {
	"糊":"接雨减半。糊到时候掉下来，变成软块。",
	"盖":"停接雨，也不响。盖着的时候糊不上。",
	"敞":"接雨加倍，盖住后仍然停接。",
	"溢":"装不下的水往外流，每走一步漏两成。",
	"灌":"把水倒给另一件，路上每走一步漏两成。",
	"裂":"一半往里，一半往外。单出的那份往里。",
	"沿":"这一段的圆块滚不出去。",
	"臂":"同样一块，越靠外压得越重。",
	"断声":"斗里舀到的水洒掉一些，退回去的声要再数。",
	"抢声":"额外舀一瓢，下一拍再数。",
	"粘":"软块粘住同段等量的圆块，让它滚不走。",
	"钉":"钉住的块滚不走、推不动，能被敲掉。",
	"顶气":"气在板底顶住同段的块，每秒漏一点。",
	"沾水":"斗底浸到水里。离水就全洒了。",
	"套":"里面那件不接雨，外面接满时跟着做一次。"
}

var card: Dictionary = {}
var figure := Item.new()
var live: String = ""
var _terms: Array[Dictionary] = []
var _explain: String = ""
var _side_width: float = 0.0

func _init() -> void:
	mouse_filter = MOUSE_FILTER_PASS
	figure.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(figure)
	resized.connect(_layout)
	mouse_exited.connect(_term.bind(""))
	size = Vector2(1080, 406)

func setup(data: Dictionary, status: String = "") -> void:
	card = data
	live = status
	figure.setup(data, "card")
	_term("")
	_layout()

func _layout() -> void:
	_side_width = minf(size.x * 0.29, 330.0)
	figure.position = Vector2(25, 30)
	figure.size = Vector2(maxf(1, _side_width - 50), maxf(1, size.y - 60))
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		for region: Dictionary in _terms:
			if region.box.has_point(event.position):
				_term(region.word)
				return
		_term("")

func _term(word: String) -> void:
	if word != _explain:
		_explain = word
		queue_redraw()

static func effect(line: Dictionary) -> String:
	var trigger := str(line.get("on", ""))
	var what := str(line.get("do", ""))
	var dest := str(line.get("to", ""))
	var limit := str(line.get("limit", ""))
	var original: Variant = line.get("original", line.get("old", line.get("base")))
	if original != null and str(original) != "":
		what += "（原 %s）" % original
	return (trigger + "：" if trigger else "") + what + (" → " + dest if dest else "") + (
		"（" + limit + "）" if limit else "")

func _rows() -> Array[String]:
	var rows: Array[String] = []
	for line: Variant in card.get("lines", []):
		if rows.size() == 3:
			break
		rows.append(effect(line) if line is Dictionary else str(line))
	if rows.is_empty() and card.get("text"):
		var raw := str(card.text)
		var split := raw.split("。",false)
		if split.size() <= 3:
			for sentence: String in split:
				rows.append(sentence)
		else:
			rows.append(raw)
	var star: Variant = card.get("star")
	if star is Dictionary and star.get("text"):
		var tier := clampi(int(star.get("tier", 3)), 0, 3)
		var active := bool(star.get("on", int(card.get("tier", 0)) >= tier))
		rows.append(("★ " if active else "☆ %s档才有  " % Cut.TIERS[tier]) + str(star.text))
	var belly: Variant = card.get("belly")
	var content := "空着"
	if belly is Dictionary and belly.get("name"):
		content = str(belly.get("kind", "")) + " " + str(belly.name)
	if figure.stored > 0:
		content = (content + "，" if content != "空着" else "") + "攒了 %d" % figure.stored
	var dents := PackedStringArray()
	for d: Variant in card.get("dents", []):
		dents.append(str(d.get("name", "")) if d is Dictionary else str(d))
	rows.append("肚里  " + content + "    凹痕  " + ("、".join(dents) if dents else "无"))
	if live:
		for status: String in live.split("\n",false):
			rows.append(status)
	return rows

func _draw() -> void:
	_terms.clear()
	Cut.slab(self, Rect2(Vector2.ZERO, size), Cut.INK, 2)
	Cut.slab(self, Rect2(14, 15, _side_width - 18, size.y - 30), Cut.ME, 1)
	var x := _side_width + 28.0
	var w := size.x - x - 28.0
	if w < 1 or size.y < 90:
		return
	Cut.slab(self, Rect2(x-16, 12, w+28, size.y-24), Cut.PAPER)
	_heading(x, w)
	var rows := _rows()
	var flavor := str(card.get("flavor", ""))
	var h := minf(49.0, (size.y - (147 if flavor else 102)) / maxi(1, rows.size()))
	for i: int in rows.size():
		_line(rows[i], Rect2(x, 84 + i*h, w, h))
	if flavor:
		Cut.text(self, flavor, Rect2(x, size.y - 65, w, 40), Cut.px(), Cut.FOE, false, HORIZONTAL_ALIGNMENT_LEFT)
	if _explain:
		var r := Rect2(x-8, size.y-73 if flavor else 15, w+12, 56)
		Cut.slab(self, r, Cut.INK, 1)
		Cut.text(self, WORDS[_explain], r.grow(-7), Cut.px(), Cut.PAPER)

func _heading(x: float, w: float) -> void:
	var tags: Variant = card.get("tags", [])
	var label := " · ".join(tags) if tags is Array else str(tags)
	var secs := int(card.get("secs", 0))
	var speed := "%d 秒" % secs if secs else "不接雨"
	var meta := "%d 格  %s  %s  %s" % [int(card.get("cells", 1)), label, speed,
		Cut.TIERS[clampi(int(card.get("tier", 0)), 0, 3)]]
	Cut.text(self, str(card.get("name", "")), Rect2(x, 17, w*0.47, 60), Cut.px(41),
		Cut.INK, true, HORIZONTAL_ALIGNMENT_LEFT)
	Cut.text(self, meta, Rect2(x+w*0.47, 18, w*0.53, 58), Cut.px(26),
		Cut.INK, false, HORIZONTAL_ALIGNMENT_RIGHT)
	Cut.cut(self, Vector2(x,80), Vector2(x+w,76), 7, Cut.INK)

func _line(line: String, rect: Rect2) -> void:
	var point := Cut.px(27)
	var width := Cut.body().get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, point).x
	if width > rect.size.x:
		point = maxi(24, floori(point * rect.size.x / width))
	var color := Cut.FOE if line.begins_with("☆") else Cut.INK
	Cut.text(self, line, rect, point, color, false, HORIZONTAL_ALIGNMENT_LEFT)
	for word: String in WORDS:
		var start := line.find(word)
		if start < 0:
			continue
		var left := Cut.body().get_string_size(line.left(start), HORIZONTAL_ALIGNMENT_LEFT, -1, point).x
		var box := Rect2(rect.position + Vector2(left,0), Vector2(point * word.length(), rect.size.y))
		_terms.append({"word":word, "box":box})
		if box.end.x > rect.end.x + 1:
			continue
		for i: int in range(3, box.size.x, 7):
			draw_rect(Rect2(box.position.x+i, box.end.y-4, 4, 3), Cut.FOE)
