extends RefCounted
## 名词解释（15：关键词压到 30 个左右，每个一句大白话）：一栏大字，图标加名字加一句话，按组排。
## 按页排：上面一排分类，下面「上一页 / 第几页 / 下一页」；上下键、滚轮换一条，左右键、PageUp/PageDown 翻一页，全部条目都翻得到。不再分「这局碰到过的」和「全部」，也不放居民的话。
const Page := preload("res://src/view/screens/screen.gd")
const Pictures := preload("res://src/view/screens/term_pictures.gd")
const UI := preload("res://src/view/screens/ui_kit.gd")
const ROOT := "res://data/story/"
const TOP := 186.0
const BOTTOM := 990.0
const ROW := 76.0
const LEFT := 120.0
const WIDTH := 1680.0
const GROUPS := {"胜负":"Winning","位置":"Zones","块":"Pieces","动作":"Actions","物品":"Items","标签":"Tags"}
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
	return int((BOTTOM-TOP)/ROW)

## 这一条在第几页（按固定的页切，不跟着选中的词滑动，「第 2 / 5 页」才对得上）。
func page_of(key: String) -> int:
	return maxi(0,flow.find(key))/visible_rows()

func pages() -> int:
	return ceili(flow.size()/float(visible_rows()))

## 翻到第 p 页：停在那一页第一个词上。
func open_page(p: int) -> String:
	read()
	p = posmod(p,pages())
	for i: int in range(p*visible_rows(),flow.size()):
		if not flow[i].begins_with("#"):
			current = flow[i]
			break
	return "word_"+current

func groups() -> Array[String]:
	var out: Array[String] = []
	for entry: String in flow:
		if entry.begins_with("#"):
			out.append(entry.substr(1))
	return out

func group_of(key: String) -> String:
	return str(words.get(key,{}).get("group",""))

## 页上的小键：分类、上一页、下一页。点到了返回 true。
func press(id: String) -> bool:
	read()
	if id.begins_with("wgroup_"):
		var g: String = id.trim_prefix("wgroup_")
		for key: String in order:
			if group_of(key) == g:
				current = key
				break
		return true
	if id in ["wpage_prev","wpage_next"]:
		open_page(page_of(current)+(-1 if id == "wpage_prev" else 1))
		return true
	return false

## 键盘：上下换一条，左右和 PageUp/PageDown 翻一页，全部条目都走得到。
func key(code: Key) -> bool:
	read()
	if code in [KEY_UP,KEY_DOWN]:
		step(-1 if code == KEY_UP else 1)
	elif code in [KEY_LEFT,KEY_RIGHT,KEY_PAGEUP,KEY_PAGEDOWN]:
		open_page(page_of(current)+(-1 if code in [KEY_LEFT,KEY_PAGEUP] else 1))
	else:
		return false
	return true

func paint(s: Page) -> void:
	read()
	var key: String = s.focus_id.trim_prefix("word_")
	if words.has(key):
		current = key
	s.paper(s.PAPER)
	s.draw_rect(Rect2(-s.margin.x,-s.margin.y,s.size.x+2,s.margin.y+100),s.INK)
	s.words(Rect2(LEFT,10,600,80),"Glossary",48,s.PAPER,true)
	s.words(Rect2(LEFT+560,10,1000,80),"Use the arrows, scroll or click Next.",24,s.PAPER,false)
	s.button("back",Rect2(1720,12,170,76),"Back",{},true,"",32)
	tabs(s)
	var n: int = visible_rows()
	var first: int = page_of(current)*n
	for i: int in range(first,mini(flow.size(),first+n)):
		var r := Rect2(LEFT,TOP+(i-first)*ROW,WIDTH,ROW-6)
		var entry: String = flow[i]
		if entry.begins_with("#"):
			s.words(Rect2(r.position.x,r.position.y+16,r.size.x,r.size.y-16),GROUPS.get(entry.substr(1),entry.substr(1)),26,s.PLUM,true)
			UI.draw(s,"info-rule",Rect2(r.position.x,r.end.y-4,r.size.x,8))
		else:
			row(s,entry,r)
	pager(s)

## 分类一排：点一下跳到那一类的第一条。
func tabs(s: Page) -> void:
	var list: Array[String] = groups()
	var w: float = WIDTH/maxi(1,list.size())
	var mine: String = group_of(current)
	for i: int in list.size():
		var r := Rect2(LEFT+i*w,112,w-12,60)
		UI.draw(s,"book-tab-selected" if list[i] == mine else "book-tab",r.grow(1))   # 分页底（统筹 12-28）
		s.words(r.grow(-4),GROUPS.get(list[i],list[i]),28,s.PAPER,true,1)
		s.target("wgroup_"+list[i],r)

## 最下面：上一页、第几页、下一页。真按钮，点了只翻页，不关这一页。
func pager(s: Page) -> void:
	var y: float = BOTTOM+10
	s.button("wpage_prev",Rect2(LEFT,y,300,64),"Back",{},false,"",28)
	s.words(Rect2(LEFT+320,y,WIDTH-640,64),"Page %d / %d" % [page_of(current)+1,pages()],28,s.PLUM,false,1)
	s.button("wpage_next",Rect2(LEFT+WIDTH-300,y,300,64),"Next",{},false,"",28)

func row(s: Page, key: String, r: Rect2) -> void:
	var entry: Dictionary = words[key]
	var active: bool = current == key
	if active:
		UI.draw(s,"book-filter",r)   # 当前这一条的选中底
	var icon := Rect2(r.position+Vector2(10,6),Vector2(r.size.y-12,r.size.y-12))
	pictures.draw(s,key,icon)
	var name_w: float = 312
	s.words(Rect2(icon.end.x+18,r.position.y,name_w,r.size.y),str(entry.show),34,s.INK,true)
	s.words(Rect2(icon.end.x+18+name_w,r.position.y,r.end.x-(icon.end.x+18+name_w)-10,r.size.y),str(entry.text),30,s.INK,false,0,2)
	s.target("word_"+key,r)
