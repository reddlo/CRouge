extends SceneTree
## 卡面四行：说明卡、固定说明栏、「现在→之后」三处都画满引擎给的行，续行缩进，不出框。
## 全部物品乘四档，另抽带零件、带托付、带毛病各一百件；1280×720 和大字号各画一遍。
## 要全局类表，只在 check.py --live 导入过的副本里跑。
const Cut := preload("res://src/view/common/cut_theme.gd")
const Copy := preload("res://src/view/common/card_copy.gd")
const Detail := preload("res://src/view/common/item_card.gd")
const Peek := preload("res://src/view/screens/peek.gd")
const Live := preload("res://src/view/screens/live_cards.gd")
const Probe := preload("res://tests/view/screens/four_lines_probe.gd")
const PEEKS := [Rect2(41,316,1398,363), Rect2(117,703,1685,167), Rect2(1290,92,620,484)]   # 第三块是右侧物品卡（主按钮上面一排次按钮时最矮）
const TIPS := [Vector2(1448,494), Vector2(1398,370), Vector2(720,420)]

var bad: Array[String] = []
var counts := {"cards":0,"four":0,"follow":0,"draws":0}

func _initialize() -> void:
	_run.call_deferred()

func _fail(card: Dictionary, where: String, why: String) -> void:
	if bad.size() < 40:
		bad.append("%s#%d %s %s" % [card.get("id","?"),int(card.get("tier",0)),where,why])
	elif bad.size() == 40:
		bad.append("……")

func _run() -> void:
	root.size = Vector2i(1280,720)
	root.content_scale_size = Vector2i(1920,1080)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	var cards := _cards()
	var tip := Detail.new()
	root.add_child(tip)
	var peek := Peek.new()
	root.add_child(peek)
	var board: Control = Probe.new()
	root.add_child(board)
	for large: bool in [false,true]:
		for i: int in cards.size():
			var card: Dictionary = cards[i]
			_rows(card)
			_tip(tip,card,TIPS[i%TIPS.size()],large)
			await _peek(peek,card,PEEKS[i%PEEKS.size()],large)
			await _compare(board,card,large)
	print("卡 %d 张，四行 %d 张，续行 %d 行，画了 %d 次" % [counts.cards,counts.four,counts.follow,counts.draws])
	if bad.is_empty():   # 15：一张卡最多三句、不再有续行；只查行数一致、不出框
		print("FOUR_LINES_PASS")
	else:
		for line: String in bad:
			printerr(line)
		print("FOUR_LINES_FAIL")
	quit(0 if bad.is_empty() else 1)

## 全部物品乘四档，加带零件、带托付、带毛病各一百件。按编号排、固定步长抽，重跑结果一样。
func _cards() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var ids: Array = RunData.items().keys()
	ids.sort()
	for id: String in ids:
		for tier: int in 4:
			out.append(RunCards.card({"uid":1,"id":id,"tier":tier,"cell":1}))
	var quests: Array = []
	for q: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/run/quests.json")):
		quests.append(q.id)
	var flawed: Array = ids.filter(func(id: String) -> bool: return str(RunData.item(id).get("flaw","")).is_valid_int() and int(RunData.item(id).flaw) > 0)
	var patched := 0
	var k := 0
	while patched < 100 and k < ids.size()*4:
		var host: String = ids[(k*7)%ids.size()]
		var donor: String = ids[(k*13+5)%ids.size()]
		var slot: String = "mouth" if k%2 == 0 else "bottom"
		var card := RunCards.card({"uid":2,"id":host,"tier":k%4,"cell":1,slot:{"from":donor,"abil":0,"act":0}})
		k += 1
		if card.get("patched",{}).get(slot) != null:
			out.append(card)
			patched += 1
	_need(patched,"带零件")
	for j: int in 100:
		out.append(RunCards.card({"uid":3,"id":ids[(j*11+3)%ids.size()],"tier":j%4,"cell":1,"quest":quests[j%quests.size()]}))
	_need(quests.size(),"托付")
	for j: int in 100:
		if flawed.is_empty():
			break
		out.append(RunCards.card({"uid":4,"id":flawed[(j*5)%flawed.size()],"tier":j%4,"cell":1}))
	_need(flawed.size(),"带毛病")
	return out.filter(func(c: Dictionary) -> bool: return not c.is_empty())

func _need(n: int, what: String) -> void:
	if n <= 0:
		bad.append("没抽到"+what+"的件")

## 骨架行和引擎行一一对应：不吞第四行，续行缩进且不写什么时候。
func _rows(card: Dictionary) -> void:
	counts.cards += 1
	var lines: Array = card.get("lines",[])
	if lines.size() > Copy.MAX_LINES:
		_fail(card,"引擎","给了 %d 行" % lines.size())
	if lines.size() == Copy.MAX_LINES:
		counts.four += 1
	var rows := Copy.rows(card)
	if rows.size() != mini(lines.size(),Copy.MAX_LINES) and not lines.is_empty():
		_fail(card,"骨架","画 %d 行，引擎 %d 行" % [rows.size(),lines.size()])
	for i: int in rows.size():
		var follow := Copy.is_follow(lines,i)
		if follow:
			counts.follow += 1
		if follow != rows[i].begins_with(Copy.INDENT):
			_fail(card,"骨架","第 %d 行缩进不对：%s" % [i+1,rows[i]])
		if rows[i].strip_edges().is_empty():
			_fail(card,"骨架","第 %d 行是空的" % (i+1))

func _tip(tip: Control, card: Dictionary, dims: Vector2, large: bool) -> void:
	Cut.text_scale = 1.25 if large else 1.0
	tip.size = dims
	tip.setup(card)
	var drawn: Array = tip.call("effect_boxes")
	counts.draws += 1
	var content := {}
	for row: Dictionary in drawn:
		content[row.index] = str(content.get(row.index,""))+str(row.text).replace(" ","")
	var expected := Copy.rows(card)
	for i: int in expected.size():
		if content.get(i,"") != expected[i].replace(" ",""):
			_fail(card,"说明卡","效果没画全 %s" % expected[i])
	for row: Dictionary in drawn:
		if not Rect2(Vector2.ZERO,dims).encloses(row.used.grow(-1)) or row.used.size.x > row.box.size.x+1 or row.point < 24:
			_fail(card,"说明卡","出框或字太小 %s %s 字号 %d" % [row.text,row.used,row.point])
	# 本事小标签另起一行：在卡里、在第一行效果上面、跟效果不压
	tip.queue_redraw()
	var tags: Array = tip.call("tag_boxes")
	if tags.size() != Copy.badges(card).size():
		_fail(card,"说明卡","本事标签画了 %d 个，应 %d 个" % [tags.size(),Copy.badges(card).size()])
	for t: Rect2 in tags:
		if not Rect2(Vector2.ZERO,dims).encloses(t) or (not drawn.is_empty() and t.end.y > drawn[0].used.position.y):
			_fail(card,"说明卡","本事标签出框或压着效果 %s" % t)

func _peek(peek: Control, card: Dictionary, area: Rect2, large: bool) -> void:
	var before: Dictionary = card.duplicate()
	var after: Dictionary = card.duplicate()
	for pair: Array in [[card],[before,after]]:
		var texts := PackedStringArray()
		peek.page = 0
		var pages := 1
		var p := 0
		while p < pages:
			var titles: Array[String] = []
			if pair.size() == 2:
				titles = ["Now","After"]
			var columns: Array[Dictionary] = []
			columns.assign(pair)
			peek.present(Vector2.ZERO,large,area,columns,titles)
			peek.page = p
			peek.queue_redraw()
			await process_frame
			pages = peek.pages
			counts.draws += 1
			for tag: Dictionary in peek.tag_boxes:
				if not area.grow(2).encloses(tag.rect):
					_fail(card,"说明栏","本事标签出框 %s %s 栏 %s" % [tag.key,tag.rect,area])
			for entry: Dictionary in peek.audit:
				var used: Rect2 = entry.rect
				if not area.grow(2).encloses(used) or used.size.x > entry.box.size.x+2:
					_fail(card,"说明栏","出框 %s %s 栏 %s" % [entry.text,used,area])
				texts.append(entry.text)
			p += 1
		var joined := "".join(texts).replace(" ","").replace("　","")
		# 17：窄说明栏里现在／之后只列变了的句子；这里两边一样，应写「效果不变」
		if pair.size() == 2 and area.size.x < 900:
			if not joined.contains("Nochange."):
				_fail(card,"说明栏2","两边一样却没写效果不变")
			continue
		for row: String in Copy.rows(card):
			if not joined.contains(row.replace(" ","").replace("　","").left(16)):
				_fail(card,"说明栏%d" % pair.size(),"缺一行：%s" % row)

func _compare(board: Control, card: Dictionary, large: bool) -> void:
	board.large = large
	board.show_pair(card)
	await process_frame
	counts.draws += 1
	var seen := PackedStringArray()
	for entry: Dictionary in board.audit:
		var used: Rect2 = entry.rect
		if entry.box.position.y >= board.BODY.position.y-1:
			if not board.BODY.grow(2).encloses(used) or used.size.x > entry.box.size.x+2:
				_fail(card,"现在→之后","出框 %s %s" % [entry.text,used])
			seen.append(entry.text)
	var joined := "".join(seen).replace(" ","").replace("　","")
	for row: String in Copy.rows(card):
		if not joined.contains(row.replace(" ","").replace("　","").left(16)):
			_fail(card,"现在→之后","缺一行：%s" % row)
