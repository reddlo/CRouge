extends "res://src/view/screens/day_screen.gd"
## 图鉴只展示外壳交来的内容，未见过的条目不注册详情热区。
const TABS := ["物品","居民","旧提手","词表"]
var book := preload("res://src/view/screens/wordbook.gd").new()
var tab: int
var families: Array[String] = []
var fam: int
var page: int
var quote_page: int
var entries: Array = []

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
	entries = []
	if tab != 0:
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

func paint_overlay() -> void:
	if overlay == "terms":
		book.paint(self)
	else:
		super.paint_overlay()

func activate(z: Dictionary) -> void:
	if z.id == "tab3":
		open_panel("terms")
	elif z.id.begins_with("tab"):
		select_tab(int(z.id.trim_prefix("tab")))
	elif z.id.begins_with("family"):
		fam = int(z.id.trim_prefix("family"))
		filter_entries()
	elif z.id in ["prev","more"]:
		page += -1 if z.id == "prev" else 1
		quote_page = 0
	elif z.id in ["earlier","later"]:
		quote_page += -1 if z.id == "earlier" else 1
	else:
		super.activate(z)

func paint() -> void:
	slab(Rect2(-margin.x,-margin.y,margin.x+395,size.y+15),PLUM,3)
	words(Rect2(43,48,331,110),"见过的",69,PAPER,true)
	for i: int in TABS.size():
		var id: String = "tab%d" % i
		var r := Rect2(53,224+i*149,307,106)
		slab(r,PAPER if tab == i else INK,-7)
		words(r,TABS[i],40,INK if tab == i else PAPER,true,1)
		target(id,r)
		option(id)
	button("back",Rect2(57,891,292,104),"回去",{},true)
	if entries.is_empty():
		words(Rect2(526,392,1237,202),"还没碰见过。",50,PLUM,true,1)
		return
	if tab == 0:
		catalog()
	elif tab == 1:
		resident(entries[page])
	else:
		old_handle(entries[page])
	var total: int = ceili(entries.size()/10.0) if tab == 0 else entries.size()
	if page > 0:
		button("prev",Rect2(472,930,279,96),"前一页")
	if page+1 < total:
		button("more",Rect2(1539,930,277,96),"后一页")
	words(Rect2(835,921,640,103),"%d / %d" % [page+1,total],33,INK,true,1)

func default_reading() -> Dictionary:
	if overlay == "" and tab == 0:
		for i: int in range(page*10,mini(page*10+10,entries.size())):
			if entries[i].get("seen",true):
				return entries[i]
	return super.default_reading()

func catalog() -> void:
	var step: float = 1366.0/maxi(families.size(),1)
	for i: int in families.size():
		var r := Rect2(463+i*step,80,step-11,82)
		slab(r,GREEN if i == fam else INK,-4)
		var start: float = r.get_center().x
		if mark("families",families[i],Rect2(start-51,95,48,48),true):
			words(Rect2(start-1,80,55,82),families[i],32,PAPER,true,1)
		else:
			words(r,families[i],33,PAPER,true,1)
		target("family%d" % i,r)
	for i: int in 2:
		beam(Rect2(459,191+222*i,1394,20))
	for i: int in mini(entries.size()-page*10,10):
		var c: Dictionary = entries[i+page*10]
		var seen: bool = c.get("seen",true)
		var x: float = 471+(i%5)*278
		var y: float = 214+floori(i/5.0)*222
		var r := Rect2(x,y,245,197)
		draw_line(Vector2(x+123,y-7),Vector2(x+123,y+62),INK,6)
		item(c,Rect2(x+5,y+14,235,138),not seen)
		words(Rect2(x,y+152,245,50),c.name if seen else "？",27,INK,true,1)
		if seen:
			target("entry%d" % i,r,{},"",c)

func resident(p: Dictionary) -> void:
	words(Rect2(496,66,641,137),p.name,73,INK,true)
	standing(p.name,728,798,577)
	beam(Rect2(415,762,653,68),43)
	var total: int = ceili(p.lines.size()/4.0)
	if quote_page > 0:
		button("earlier",Rect2(1146,87,307,83),"前几句",{},false,"",29)
	if quote_page+1 < total:
		button("later",Rect2(1493,87,307,83),"后几句",{},false,"",29)
	var start: int = quote_page*4
	for i: int in range(start,mini(start+4,p.lines.size())):
		var raw: Variant = p.lines[i]
		var text: String = str(raw.text) if raw is Dictionary else str(raw)
		words(Rect2(1090,235+(i-start)*155,730,148),text,30,PLUM,false,0,4)

func old_handle(p: Dictionary) -> void:
	words(Rect2(477,87,1331,127),p.name,59,INK,true)
	words(Rect2(480,225,1314,142),p.origin,33,PLUM,false,0,3)
	row(p.shelf,Rect2(468,381,1359,273))

## 词表开着时，滚轮和 PageUp/PageDown 按词表顺序换词；Esc 回到原来那页。
func _gui_input(event: InputEvent) -> void:
	if overlay == "terms" and event is InputEventMouseButton and event.pressed \
			and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		focus_id = book.step(-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
		queue_redraw()
		accept_event()
		return
	super._gui_input(event)

func key(code: Key) -> bool:
	if overlay == "terms" and code in [KEY_PAGEUP,KEY_PAGEDOWN]:
		keyboard = true
		focus_id = book.step(-1 if code == KEY_PAGEUP else 1)
		queue_redraw()
		return true
	return super.key(code)
