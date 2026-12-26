extends RefCounted
## 名词解释（15：关键词压到 30 个左右，每个一句大白话）：一栏大字，图标加名字加一句话，按组排。
## 词多于一屏时跟着选中的词翻；滚轮、PageUp/PageDown、方向键都能换词。不再分「这局碰到过的」和「全部」，也不放居民的话。
const Page := preload("res://src/view/screens/screen.gd")
const Pictures := preload("res://src/view/screens/term_pictures.gd")
const ROOT := "res://data/story/"
const TOP := 120.0
const ROW := 76.0
const LEFT := 120.0
const WIDTH := 1680.0
var words: Dictionary = {}
var order: Array[String] = []
var flow: Array[String] = []          # 「#组名」和词键，按组排
var pictures := Pictures.new()
var current: String = ""
var first_row: int = 0

func read() -> void:
	if not words.is_empty():
		return
	words = JSON.parse_string(FileAccess.get_file_as_string(ROOT+"terms.json")).terms
	var groups: Array[String] = []
	for key: String in words:
		var g: String = str(words[key].get("group",""))
		if not groups.has(g):
			groups.append(g)
	for g: String in groups:
		flow.append("#"+g)
		for key: String in words:
			if str(words[key].get("group","")) == g:
				flow.append(key)
				order.append(key)
	if current == "" and not order.is_empty():
		current = order[0]

## 滚轮、PageUp/PageDown：按顺序换到上一个或下一个词。
func step(direction: int) -> String:
	read()
	var i: int = order.find(current)
	current = order[posmod(i+direction,order.size())]
	return "word_"+current

## 卡底的词点进来：直接停在那一条（旧键找不到就停在第一条）。
func show_word(key: String) -> void:
	read()
	if words.has(key):
		current = key

func visible_rows() -> int:
	return int((1060.0-TOP)/ROW)

func paint(s: Page) -> void:
	read()
	var key: String = s.focus_id.trim_prefix("word_")
	if words.has(key):
		current = key
	s.paper(s.PAPER)
	s.draw_rect(Rect2(-s.margin.x,-s.margin.y,s.size.x+2,s.margin.y+100),s.INK)
	s.words(Rect2(LEFT,10,600,80),"名词解释",48,s.PAPER,true)
	s.words(Rect2(LEFT+620,10,700,80),"滚轮或方向键翻看",24,s.PAPER,false)
	# 选中的那条总在这一屏里
	var at: int = flow.find(current)
	var n: int = visible_rows()
	if at < first_row:
		first_row = maxi(0,at-1)
	elif at >= first_row+n:
		first_row = at-n+1
	first_row = clampi(first_row,0,maxi(0,flow.size()-n))
	for i: int in range(first_row,mini(flow.size(),first_row+n)):
		var r := Rect2(LEFT,TOP+(i-first_row)*ROW,WIDTH,ROW-6)
		var entry: String = flow[i]
		if entry.begins_with("#"):
			s.words(Rect2(r.position.x,r.position.y+16,r.size.x,r.size.y-16),entry.substr(1),26,s.PLUM,true)
			s.draw_line(Vector2(r.position.x,r.end.y),Vector2(r.end.x,r.end.y),s.PLUM,2)
		else:
			row(s,entry,r)
	if first_row > 0:
		s.words(Rect2(LEFT+WIDTH-200,TOP-26,200,26),"↑ 上面还有",22,s.PLUM,false,2)
	if first_row+n < flow.size():
		s.words(Rect2(LEFT+WIDTH-200,1050,200,26),"↓ 下面还有",22,s.PLUM,false,2)
	s.button("back",Rect2(1720,12,170,76),"返回",{},true,"",32)

func row(s: Page, key: String, r: Rect2) -> void:
	var entry: Dictionary = words[key]
	var active: bool = current == key
	if active:
		s.draw_rect(r,s.PAPER.lerp(s.GREEN,0.22))
		s.draw_rect(r,s.INK,false,4)
	var icon := Rect2(r.position+Vector2(10,6),Vector2(r.size.y-12,r.size.y-12))
	pictures.draw(s,key,icon)
	var name_w: float = 220
	s.words(Rect2(icon.end.x+18,r.position.y,name_w,r.size.y),str(entry.show),34,s.INK,true)
	s.words(Rect2(icon.end.x+18+name_w,r.position.y,r.end.x-(icon.end.x+18+name_w)-10,r.size.y),str(entry.text),30,s.INK,false,0,2)
	s.target("word_"+key,r)
