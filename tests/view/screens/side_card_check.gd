extends SceneTree
## 右侧物品卡（主人 12-27）：全部物品乘四档、带配件和带缺陷的件、全部木板，普通和大字号、两种按钮数各画一遍。
## 每张卡的效果都完整显示：一条不少、字不缩小到 20 像素以下、不出框、没有省略号、没有第二页。
## 要全局类表，只在 check.py --live 导入过的副本里跑。
const Cut := preload("res://src/view/common/cut_theme.gd")
const Copy := preload("res://src/view/common/card_copy.gd")
const Peek := preload("res://src/view/screens/peek.gd")
const L := preload("res://src/view/screens/layout16.gd")

var bad: Array[String] = []
var counts := {"cards":0,"draws":0,"rows":0}

func _initialize() -> void:
	_run.call_deferred()

func _fail(card: Dictionary, where: String, why: String) -> void:
	if bad.size() < 40:
		bad.append("%s#%d%s %s %s" % [card.get("id",card.get("name","?")),int(card.get("tier",0)),"大" if Cut.text_scale > 1 else "",where,why])
	elif bad.size() == 40:
		bad.append("……")

## 右侧最矮（主按钮上面一排次按钮，商店、路口、路边战斗都是这样）和只有主按钮两种高度，和 day_screen.side_read_rect 同一算法。
func _areas() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for top: float in [L.SECOND[0].position.y, L.PRIMARY.position.y]:
		out.append(Rect2(L.SIDE.position.x+10,L.SIDE.position.y+8,L.SIDE.size.x-20,top-L.SIDE.position.y-20))
	return out

func _run() -> void:
	root.size = Vector2i(1280,720)
	root.content_scale_size = Vector2i(1920,1080)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	var cards := _cards()
	var peek := Peek.new()
	root.add_child(peek)
	peek.fonts()
	for large: bool in [false,true]:
		Cut.text_scale = 1.25 if large else 1.0
		for card: Dictionary in cards:
			for area: Rect2 in _areas():
				await _check(peek,card,area,large)
	counts.cards = cards.size()
	print("卡 %d 张，画了 %d 次，效果行 %d 条" % [counts.cards,counts.draws,counts.rows])
	if counts.draws == 0 or counts.rows == 0:
		bad.append("一张也没画成")
	if bad.is_empty():
		print("SIDE_CARD_PASS")
	else:
		for line: String in bad:
			printerr(line)
		print("SIDE_CARD_FAIL")
	quit(0 if bad.is_empty() else 1)

func _cards() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var ids: Array = RunData.items().keys()
	ids.sort()
	for id: String in ids:
		for tier: int in 4:
			out.append(RunCards.card({"uid":1,"id":id,"tier":tier,"cell":1}))
	# 带配件：口、底各一半，按编号固定步长抽，重跑结果一样
	var patched := 0
	var k := 0
	while patched < 100 and k < ids.size()*4:
		var slot: String = "mouth" if k%2 == 0 else "bottom"
		var card := RunCards.card({"uid":2,"id":ids[(k*7)%ids.size()],"tier":k%4,"cell":1,slot:{"from":ids[(k*13+5)%ids.size()],"abil":0,"act":0}})
		k += 1
		if card.get("patched",{}).get(slot) != null:
			out.append(card)
			patched += 1
	if patched == 0:
		bad.append("没抽到带配件的件")
	var flawed: Array = ids.filter(func(id: String) -> bool: return str(RunData.item(id).get("flaw","")).is_valid_int() and int(RunData.item(id).flaw) > 0)
	for j: int in mini(100,flawed.size()*4):
		out.append(RunCards.card({"uid":4,"id":flawed[(j*5)%flawed.size()],"tier":j%4,"cell":1}))
	# 木板：名字加一句效果
	var planks := 0
	for p: Variant in RunData.get_all().get("planks",[]):
		if p is Dictionary and str(p.get("text","")) != "":
			out.append({"id":str(p.get("id","")),"name":str(p.get("name","")),"tier":0,"cells":0,"lines":[str(p.text)]})
			planks += 1
	if planks == 0:
		bad.append("没读到木板")
	return out.filter(func(c: Dictionary) -> bool: return not c.is_empty())

func _check(peek: Control, card: Dictionary, area: Rect2, large: bool) -> void:
	peek.page = 0
	var one: Array[Dictionary] = [card]
	peek.present(Vector2.ZERO,large,area,one)
	peek.queue_redraw()
	await process_frame
	counts.draws += 1
	if counts.draws % 500 == 0:
		print("…画到第 %d 张" % counts.draws)
	if peek.pages != 1:
		_fail(card,"页数","%d 页" % peek.pages)
	var want: Array[String] = []
	want.append_array(Copy.rows(card))
	var main_count: int = want.size()
	want.append_array(peek.side_extras(card))
	var drawn: Array = peek.side_rows.map(func(r: Dictionary) -> String: return r.text)
	if drawn != want:
		_fail(card,"条数","画了 %d 条，应 %d 条" % [drawn.size(),want.size()])
		return
	var scale: float = 1.25 if large else 1.0
	for i: int in peek.side_rows.size():
		var row: Dictionary = peek.side_rows[i]
		counts.rows += 1
		if not area.grow(1).encloses(row.box):
			_fail(card,"出框","%s %s 栏 %s" % [row.text,row.box,area])
		if i < main_count and roundi(int(row.point)*scale) < 30:
			_fail(card,"字号","效果 %d 画出来小于 30（20 像素）：%s" % [row.point,row.text])
		var seen := PackedStringArray()
		for entry: Dictionary in peek.audit:
			if entry.box == row.box:
				if int(entry.size) < 24 or (i < main_count and int(entry.size) < 30):
					_fail(card,"缩字","%s 画成 %d" % [entry.text,entry.size])
				if entry.rect.size.x > row.box.size.x+2:
					_fail(card,"出框","%s 宽 %d" % [entry.text,entry.rect.size.x])
				seen.append(entry.text)
		var joined := "".join(seen)
		if joined.replace(" ","") != str(row.text).replace("\n","").replace(" ",""):
			_fail(card,"截断","画的「%s」≠「%s」" % [joined,row.text])
		if joined.contains("…") and not str(row.text).contains("…"):
			_fail(card,"省略号",joined)
