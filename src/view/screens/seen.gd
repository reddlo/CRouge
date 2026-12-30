extends "res://src/view/screens/day_screen.gd"
const Parts := preload("res://src/view/screens/page_parts.gd")
## 图鉴只展示外壳交来的内容，未见过的条目不注册详情热区。
## 16：信息栏写「图鉴」；左边场景区上面一排分页（物品、居民、以前的架子、名词解释），下面是这一页的东西；
## 右边说明栏是统一的物品卡（和商店那张一样，效果全显示），点一件就固定显示那一件；主按钮「回去」。
## 图鉴和这一局的架子无关，不画我的区：左边铺到底放更多物品，说明栏主按钮下面写一共见过多少。
const TABS := ["Items","Neighbors","Past shelves","Glossary","Planks & parts"]   # 名词解释还在第四个（点了去词表），新的一页排最后
const PER_PAGE := 15
var tab: int
var families: Array[String] = []
var fam: int
var page: int
var quote_page: int
var entries: Array = []
var picked: Dictionary = {}

func reset_page() -> void:
	super.reset_page()
	families.clear()
	for c: Dictionary in body.get("items",[]):
		if not families.has(c.fam):
			families.append(c.fam)
	select_tab(0)

func select_tab(index: int) -> void:
	tab = index
	page = 0
	fam = 0
	filter_entries()

func filter_entries() -> void:
	quote_page = 0
	page = 0
	picked = {}
	entries = []
	# 分页和分类的热区是上一帧画的：同一帧里先换了分页、又点到旧分类上，下标会超出这一页的分类数（深查猴子撞出来的，弹出错面板）
	fam = clampi(fam, 0, maxi(0, (MARK_KINDS.size() if tab == 4 else families.size()) - 1))
	if tab == 4:
		entries = body.get("marks",{}).get(MARK_KINDS[fam],[])
	elif tab != 0:
		entries = body.get("people" if tab == 1 else "past",[])
	elif not families.is_empty():
		for c: Dictionary in body.items:
			if c.fam == families[fam]:
				entries.append(c)

func back() -> void:
	if overlay != "":
		super.back()
	else:
		send({"do":"back"})

func full_panel() -> bool:
	return overlay == "terms" or super.full_panel()

func activate(z: Dictionary) -> void:
	if z.id == "tab3":
		open_terms()
	elif z.id.begins_with("tab"):
		select_tab(int(z.id.trim_prefix("tab")))
	elif z.id.begins_with("family"):
		fam = int(z.id.trim_prefix("family"))
		filter_entries()
	elif z.id in ["prev","more"]:
		page += -1 if z.id == "prev" else 1
		quote_page = 0
		picked = {}
	elif z.id in ["earlier","later"]:
		quote_page += -1 if z.id == "earlier" else 1
	elif not z.card.is_empty() and z.action.is_empty():
		picked = z.card
		last_read = {}
	else:
		super.activate(z)

## 物品卡放在右边说明栏，占满信息栏下到本页按钮上的整块。
func reading_area() -> Rect2:
	if overlay != "":
		return super.reading_area()
	return side_read_rect()

func paint() -> void:
	Parts.page_bar(self,"Collection",page_note())
	Parts.side_column(self)
	tabs()
	if tab == 4:
		mark_kinds()
	if entries.is_empty():
		words(Rect2(40,400,1200,200),"Not seen yet.",50,PLUM,true,1)
	elif tab == 0:
		catalog()
	elif tab == 4:
		mark_page()
	elif tab == 1:
		resident(entries[page])
	else:
		old_shelf(entries[page])
	var total: int = page_count()
	if total > 1:
		var unit: String = "page" if tab in [0,4] else ("neighbor" if tab == 1 else "shelf")
		button("prev",L.cell(0,0,2),"Previous "+unit,{},false,"First "+unit if page == 0 else "",30)
		button("more",L.cell(0,1,2),"Next "+unit,{},false,"Last "+unit if page+1 >= total else "",30)
	return_id = "back"   # 图鉴的「回去」用墨底返回键（左箭头在底图上）
	primary_button("back","Back",{})
	UI.put(self,"book-log")
	Parts.paragraph(self,Rect2(1300,912,600,150),count_text(),24 if tab == 2 else 26,PLUM,10)

func page_count() -> int:
	if tab == 4:
		return ceili(entries.size()/float(MARKS_PER_PAGE))
	return ceili(entries.size()/float(PER_PAGE)) if tab == 0 else entries.size()

func page_note() -> String:
	var note: String = ["Pick an item for details.","What they said","Shelves from past runs","","Hover over a plank or part for details."][tab]
	if page_count() > 1:
		note += "%d / %d %s" % [page+1,page_count(),"page" if tab in [0,4] else "shelf"]
	return note

func count_text() -> String:
	var seen: int = 0
	for c: Dictionary in body.get("items",[]):
		if c.get("seen",true):
			seen += 1
	var text: String = "Items: %d. Neighbors: %d. Shelves saved: %d." % [seen,body.get("people",[]).size(),body.get("past",[]).size()]
	var won: int = 0
	for c: Dictionary in body.get("items",[]):
		if c.get("won",false):
			won += 1
	if won > 0:
		text += " Won Night 8 with %s." % Plural.of(won,"item")
	var ends: Variant = body.get("endings")
	if ends is Dictionary:
		text += " Endings: %d / %d." % [int(ends.get("seen",0)),int(ends.get("all",5))]
		if tab == 2:
			# 重玩 3：「以前的架子」这一页，没见过的结局各露一句（居民说漏的，不写条件）
			text = "Endings: %d / %d." % [int(ends.get("seen",0)),int(ends.get("all",5))]
			for h: Variant in ends.get("hints",[]):
				text += "\n%s: \"%s\"" % [show_of(str(h.who)),str(h.text)]
	return text

## 分页：选中的那页绿底，其余墨色。
func tabs() -> void:
	var w: float = 1232.0/TABS.size()
	for i: int in TABS.size():
		var id: String = "tab%d" % i
		var r := Rect2(24+i*w,100,w-12,72)
		UI.draw(self,"book-tab-selected" if tab == i else "book-tab",r.grow(1))   # 分页底（统筹 12-28 界面零件）
		words(r.grow(-6),TABS[i],32,PAPER,true,1)
		target(id,r)
		option(id)
	UI.draw(self,"info-rule",Rect2(24,180,1232,8))

func default_reading() -> Dictionary:
	if overlay != "":
		return super.default_reading()
	if not picked.is_empty():
		return picked
	if tab == 0:
		for i: int in range(page*PER_PAGE,mini(page*PER_PAGE+PER_PAGE,entries.size())):
			if entries[i].get("seen",true):
				return entries[i]
	elif tab == 2 and not entries.is_empty():
		var shelf: Array = entries[page].get("shelf",[])
		if not shelf.is_empty():
			return shelf[0]
	return {}

## 物品页：一排类型（滚球、堆叠……），下面三排五列。
func catalog() -> void:
	var step: float = 1232.0/maxi(families.size(),1)
	for i: int in families.size():
		var r := Rect2(24+i*step,194,step-10,72)   # 高到放得下两行：大字号时「Time Skips」一行写不下
		var label: String = Copy.family_name(families[i])
		if i == fam:
			UI.draw(self,"book-filter",r.grow(2))
		mark("families",families[i],Rect2(r.position.x+6,r.position.y+14,44,44),true)
		words(Rect2(r.position.x+50,r.position.y,r.size.x-54,r.size.y),label,26,INK,i == fam,1,2)
		target("family%d" % i,r)
	var shown_n: int = mini(entries.size()-page*PER_PAGE,PER_PAGE)
	for i: int in shown_n:
		var c: Dictionary = entries[i+page*PER_PAGE]
		var seen: bool = c.get("seen",true)
		var r := Rect2(30+(i%5)*246,280+floori(i/5.0)*262,230,248)
		if seen and str(picked.get("id","")) == str(c.id):
			UI.draw(self,"book-selection",r.grow(2))   # 先画选中底，再画物品，再压搁板
		# 图撑满图框（留一成边），左下角小方格标占几格；下面名字，再下面「滚球 · 1 格 · 1 级」，和货卡一句
		var shown: Dictionary = c.duplicate()
		shown["hide_tier"] = true
		shown["hide_cells"] = not seen
		item(shown,Rect2(r.position.x+8,r.position.y+8,r.size.x-16,140),not seen,-1,true)
		words(Rect2(r.position.x,r.position.y+160,r.size.x,44),c.name if seen else "?",27,INK,true,1)
		if seen and c.get("won",false):
			# 重玩 4：带它赢过第八晚——右上角一小块绿底白字，只是个记号
			var badge := Rect2(r.end.x-78,r.position.y+6,72,30)
			draw_rect(badge,GREEN)
			words(badge,"Won",20,PAPER,true,1)
		if seen:
			var kind := Rect2(r.position.x-6,r.position.y+204,r.size.x+12,38)
			words(kind,Copy.kind_text(c),24,PLUM,true,1)
		if seen:
			target("entry%d" % i,r,{},"",c)
	# 每排一条通栏搁板（物品图是浮在画布上的控件，搁板画在它们底下的那条线上）
	for row: int in ceili(shown_n/5.0):
		UI.draw(self,"book-shelf",Rect2(15,414+row*262,1248,55))

## 木板和配件页：上面两个开关（木板、配件），下面一页四行六列的图标；没见过的只给底，见过的停上去看名字和说明。
const MARK_KINDS := ["planks","parts"]
const MARKS_PER_PAGE := 24

func mark_kinds() -> void:
	var book: Dictionary = body.get("marks",{})
	for i: int in MARK_KINDS.size():
		var list: Array = book.get(MARK_KINDS[i],[])
		var known: int = list.filter(func(e: Dictionary) -> bool: return e.get("seen",false)).size()
		var r := Rect2(24+i*616,198,604,64)
		if i == fam:
			draw_rect(r,INK,false,4)
		words(r,"%s  Seen %d / %d" % [["Plank","Part"][i],known,list.size()],28,INK,i == fam,1)
		target("family%d" % i,r)

func mark_page() -> void:
	var group: String = MARK_KINDS[fam]
	for i: int in mini(entries.size()-page*MARKS_PER_PAGE,MARKS_PER_PAGE):
		var e: Dictionary = entries[i+page*MARKS_PER_PAGE]
		var r := Rect2(30+(i%6)*205,278+floori(i/6.0)*196,190,184)
		var icon := Rect2(r.get_center().x-52,r.position.y+5,104,104)
		slab(icon.grow(4),PAPER)
		if e.get("seen",false):
			mark(group,e.id,icon)
			tip(icon,["Plank","Part"][fam]+" · "+str(e.name),str(e.get("text","")))
		else:
			draw_rect(icon.grow(-10),PAPER.lerp(INK,0.12))   # 没见过：只给底
		words(Rect2(r.position.x,r.position.y+114,r.size.x,72),str(e.name),26,INK if e.get("seen",false) else PLUM,true,1,2)

## 居民页：左边站着的人，右边说过的话，一页四句。
func resident(p: Dictionary) -> void:
	name_with_role(Rect2(40,200,1200,90),str(p.name),56,INK)   # 身份小一号写在名字前面
	standing(p.name,330,1020,640)
	var total: int = ceili(p.lines.size()/4.0)
	var start: int = quote_page*4
	for i: int in range(start,mini(start+4,p.lines.size())):
		var raw: Variant = p.lines[i]
		var text: String = str(raw.text) if raw is Dictionary else str(raw)
		Parts.paragraph(self,Rect2(660,310+(i-start)*170,590,160),text,30,PLUM,4)
	if total > 1:
		button("earlier",Rect2(660,990,290,72),"Earlier",{},false,"No more" if quote_page == 0 else "",28)
		button("later",Rect2(960,990,290,72),"Later",{},false,"No more" if quote_page+1 >= total else "",28)

## 以前的架子：那一局的名字、怎么结束的，下面整排物品；停在一件上，右边看说明。
func old_shelf(p: Dictionary) -> void:
	words(Rect2(40,200,1200,90),str(p.name),52,INK,true)
	Parts.paragraph(self,Rect2(40,296,1200,130),str(p.get("origin","")),30,PLUM,3)
	row(p.get("shelf",[]),Rect2(40,470,1200,300))
