extends RefCounted
## 四道竖栏摊开整张词表。正文从 terms 读，只有上沿署名的那一句来自居民的话。
const Page := preload("res://src/view/screens/screen.gd")
const Pictures := preload("res://src/view/screens/term_pictures.gd")
const EDGES := [15,480,936,1461,1909]
const GROUPS := ["水和响","斗和水面","块","板和段","物品五处","标签","别的"]
const ROOT := "res://data/story/"
const Notes := preload("res://src/view/common/term_notes.gd")
## 默认只列这一局碰到过的词（字放大）；all 为真时列全部。
var all: bool = false
var _flow: Array[String] = []
var _built_for: String = ""
var alias: Dictionary = {}
var visible: Array[String] = []
var words: Dictionary = {}
var stories: Dictionary = {}
var lists: Array[Array] = [[],[],[],[]]
var edges: Array[int] = [15,480,936,1461,1909]
var pictures := Pictures.new()
var current: String = "圆"
var order: Array[String] = []

func read() -> void:
	if not words.is_empty():
		return
	words = JSON.parse_string(FileAccess.get_file_as_string(ROOT+"terms.json")).terms
	stories = JSON.parse_string(FileAccess.get_file_as_string(ROOT+"glossary.json")).terms
	var known: Dictionary = {}
	var flow: Array[String] = []
	# 按 terms.json 的分组排，组前一行组名（「#组名」）。断声、抢声、凹痕等别名保留解释入口，只印一次。
	for group: String in GROUPS:
		var first := true
		for key: String in words:
			var entry: Dictionary = words[key]
			if entry.group != group:
				continue
			var pair: String = str(entry.show)+"·"+str(entry.text)
			if known.has(pair):
				var printed: String = known[pair]
				alias[key] = printed
				if not stories.has(printed) and stories.has(key):
					stories[printed] = stories[key]
				continue
			known[pair] = key
			if first:
				flow.append("#"+group)
				first = false
			flow.append(key)
			order.append(key)
	_flow = flow


## 滚轮、PageUp/PageDown：按词表顺序换到上一个或下一个词。
func step(direction: int) -> String:
	read()
	layout()
	var pool: Array[String] = visible if not visible.is_empty() else order
	var i: int = pool.find(current)
	current = pool[posmod(i+direction,pool.size())]
	return "word_"+current

## 跳到某个词（卡底的词点进来）；没碰到过的词就切到「全部」。
func show_word(key: String) -> void:
	read()
	key = str(alias.get(key,key))
	if not words.has(key):
		return
	current = key
	layout()
	if not visible.has(key):
		all = true
		layout()
		current = key

## 按当前模式（碰到过的 / 全部）把词流排进四栏；词流按组排，组前一行组名。
func layout() -> void:
	var met: Array[String] = []
	for k: String in Notes.met():
		var printed: String = str(alias.get(k,k))
		if not met.has(printed):
			met.append(printed)
	var showing_all: bool = all or met.is_empty()
	var key: String = str(showing_all)+"|"+",".join(met)
	if key == _built_for:
		return
	_built_for = key
	var flow: Array[String] = []
	var heading: String = ""
	for item: String in _flow:
		if item.begins_with("#"):
			heading = item
		elif showing_all or met.has(item):
			if heading != "":
				flow.append(heading)
				heading = ""
			flow.append(item)
	# 词少时两栏放宽，字不用压窄；词多（全部）四栏。
	var cols: int = 2 if flow.size() <= 26 else 4
	lists.resize(cols)
	for col: int in cols:
		lists[col] = []
	edges = [15]
	for col: int in cols:
		edges.append(roundi(15+1894.0*(col+1)/cols))
	visible = []
	for item: String in flow:
		if not item.begins_with("#"):
			visible.append(item)
	# 四栏等高地往下排；一组跨栏时新栏头上补一行「（续）」。词少时也至少按四栏的高度排，字大。
	var per: int = maxi(ceili(flow.size()/float(cols))+1,12)
	var col := 0
	var group := ""
	for item: String in flow:
		if item.begins_with("#"):
			group = item.substr(1)
			if lists[col].size()+4 > per and col < cols-1 and not lists[col].is_empty():
				col += 1
		elif lists[col].size() >= per and col < cols-1:
			col += 1
			lists[col].append("#"+group+"（续）")
		lists[col].append(item)
	if not visible.is_empty() and not visible.has(current):
		current = visible[0]

func showing_all() -> bool:
	return all or Notes.met().is_empty()

func paint(s: Page) -> void:
	read()
	layout()
	var key: String = s.focus_id.trim_prefix("word_")
	if words.has(key):
		current = key
	s.paper(s.PAPER)
	banner(s)
	for col: int in lists.size():
		var x: int = edges[col]
		var w: int = edges[col+1]-x-10
		var count: int = lists[col].size()
		var step: float = minf(948.0/maxi(1,count),66.0)
		if col > 0:
			s.shape([x-7,135,x-3,131,x-4,952,x-7,1069,x-9,1066],s.PLUM)
		for i: int in count:
			var rect := Rect2(x,122+i*step,w,step)
			var entry: String = lists[col][i]
			if entry.begins_with("#"):
				heading(s,entry.substr(1),rect)
			else:
				row(s,entry,rect)
	var toggle: String = "只看碰到过的" if all else "全部 %d 个" % order.size()
	if not Notes.met().is_empty():
		s.button("terms_all",Rect2(1482,19,226,78),toggle,{},false,"",28)
	s.button("back",Rect2(1720,19,163,78),"回去",{},true,"",35)

func banner(s: Page) -> void:
	var entry: Dictionary = words[current]
	var quote: Dictionary = stories.get(current,{})
	s.slab(Rect2(-s.margin.x-18,-s.margin.y-20,s.size.x+42,s.margin.y+136),s.INK,-3)
	s.words(Rect2(18,3,136,66),"名词解释",46,s.PAPER,true,1)
	s.words(Rect2(11,63,155,42),entry.group,24,s.WATER,false,1)
	s.slab(Rect2(178,9,97,96),s.PAPER,-2)
	pictures.draw(s,current,Rect2(188,16,78,80))
	var y: int = 3 if not quote.is_empty() else 30
	var name_width: float = maxf(110,s.width(s._cut,entry.show,42)+38)
	s.words(Rect2(300,y,name_width,49),entry.show,36,s.WATER,true)
	s.words(Rect2(300+name_width,y,1387-name_width,49),entry.text,32,s.PAPER)
	if quote.is_empty():
		return
	var who: String = str(quote.who)
	s.slab(Rect2(302,59,164,45),s.PLUM,-2)
	s.words(Rect2(302,56,164,46),who,26,s.PAPER,true,1)
	s.words(Rect2(484,48,1214,65),str(quote.text),24,s.PAPER,false,0,2)

func heading(s: Page, group: String, r: Rect2) -> void:
	var bar := Rect2(r.position+Vector2(0,1),Vector2(r.size.x,r.size.y-2))
	s.slab(bar,s.INK,-1)
	s.words(bar.grow_individual(-8,0,0,0),group,mini(22,floori((r.size.y-2)/1.25)),s.WATER,true,0)

func row(s: Page, key: String, r: Rect2) -> void:
	var entry: Dictionary = words[key]
	var active: bool = current == key
	if active:
		s.slab(r,s.PLUM,-1)
	var side: float = minf(r.size.y-4,44)
	var icon := Rect2(r.position+Vector2(3,(r.size.y-side)*0.5),Vector2(side,side))
	if active:
		s.slab(icon.grow(1),s.PAPER)
	pictures.draw(s,key,icon)
	var caption: Rect2 = r.grow_individual(-(side+10),0,-5,0)
	letterpress(s,caption,entry.show,entry.text,active)
	s.target("word_"+key,r)

# 长行适度收窄字面。字高和字号档不变，指到的行在上方再按原字宽排一次。
func letterpress(s: Page, r: Rect2, title: String, meaning: String, active: bool) -> void:
	# 行高不够时字号跟着收，行与行不相压。
	var base: int = (30 if s.large else 24) if showing_all() else (42 if s.large else 34)
	var px: int = mini(base,maxi(20,floori(r.size.y-4)))
	var cut: Font = s._cut
	var body: Font = s._body
	var name_span: float = s.width(cut,title,px)
	var prose_span: float = s.width(body,meaning,px)
	var left: float = name_span+12
	var compress: float = minf(1,r.size.x/(left+prose_span))
	s.draw_set_transform(s.margin+r.position,0,Vector2(compress,1))
	letterline(s,title,cut,px,s.WATER if active else s.PLUM,r,compress,0,name_span)
	letterline(s,meaning,body,px,s.PAPER if active else s.INK,r,compress,left,prose_span)
	s.draw_set_transform(s.margin)

func letterline(s: Page, value: String, font: Font, px: int, color: Color, r: Rect2,
		compress: float, x: float, w: float) -> void:
	var baseline: float = r.size.y*0.5+(font.get_ascent(px)-font.get_descent(px))*0.5
	s.draw_string(font,Vector2(x,baseline),value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)
	var rect := Rect2(r.position.x+x*compress,r.get_center().y-px*0.5,w*compress,px)
	s.audit.append({"layer":s.layer,"text":value,"rect":rect,"box":r,"size":px,"cut":font == s._cut})
