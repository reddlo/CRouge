extends RefCounted
const Cut := preload("res://src/view/common/cut_theme.gd")
## 契约四 2.3。只认流程层给的本格实数与预览结果，同一视图中的同一动作只问一次。
const Screen := preload("res://src/view/screens/screen.gd")
const Detail := preload("res://src/view/common/item_card.gd")
const Copy := preload("res://src/view/common/card_copy.gd")
const Tags := preload("res://src/view/common/card_tags.gd")
var query: Callable
var results: Dictionary = {}
var current_key: String
var merging: bool
var page: int
var shown: Array
var error: String
var arms: Array

func reset(data: Dictionary, callback: Callable) -> void:
	query = data.get("preview",callback) if data.get("preview",callback) is Callable else callback
	arms = data.get("top",{}).get("arms",[1,2,3])
	results.clear()
	current_key = ""
	merging = false
	page = 0
	shown = []

static func with_lines(card: Dictionary, effect: Dictionary) -> Dictionary:
	var out: Dictionary = card.duplicate()
	if effect.has("lines") and not effect.has("terms"):
		out["original_lines"] = card.get("original_lines",card.get("lines",[]))
	if effect.has("lines") and not effect.has("says"):
		out.erase("says")   # 预览只给了新的 lines：旧的整句不能留着冒充新数
	for k: String in ["says","lines","n","name","tier","tier_name","tags","badges","secs","star","belly","dents","patched","terms","tonight_only"]:
		if effect.has(k):
			out[k] = effect[k]
	return out

## 用架子的同一组段签替换「正下方」。骑缝显示两段，绝不在界面拆分落块数。
static func under(card: Dictionary, at: int, marks: Array) -> Dictionary:
	if at < 1 or card.is_empty() or not card.has("cells"):
		return card
	var left: int = at-1+floori((int(card.cells)-1)*0.5)
	var right: int = at-1+ceili((int(card.cells)-1)*0.5)
	var label: String = ""
	for i: int in mini(3,marks.size()):
		if left >= (i+1)*3 or right < i*3:
			continue
		if label != "":
			label += ", "
		label += ["Inner","Middle","Outer"][i]+" ×%d" % marks[i]
	var out: Dictionary = card.duplicate()
	var rows: Array = card.get("lines",[]).duplicate()
	for i: int in rows.size():
		if rows[i] is Dictionary and str(rows[i].get("to","")) in ["下方","下方那段","below"]:
			var line: Dictionary = rows[i].duplicate()
			line.to = label
			rows[i] = line
	out.lines = rows
	return out

static func row(cards: Array, live: Array, marks: Array = [1,2,3]) -> Array:
	var out: Array = []
	for old: Dictionary in cards:
		var card: Dictionary = old
		for effect: Dictionary in live:
			if not effect.get("plank",false) and effect.get("cell",-1) == old.get("cell",0) and effect.get("id","") == old.get("id",""):
				card = with_lines(old,effect)
				break
		out.append(under(card,int(card.cell),marks))
	return out

func request(action: Dictionary) -> Dictionary:
	if not query.is_valid():
		return {}
	var key: String = JSON.stringify(action)
	if not results.has(key):
		var value: Variant = query.call(action.duplicate(true))
		if not value is Dictionary or not value.has("ok"):
			push_error("view.preview 未返回 ok 字段，动作 "+key)
			return {}
		results[key] = value
	return results[key]

# 两件的动作顺序不变。预览里仍有 after 的那一行才是合成件，另一行可能是取下。
static func recipient(result: Dictionary, a: Dictionary, b: Dictionary) -> Dictionary:
	for item: Dictionary in [a,b]:
		for entry: Dictionary in result.get("cards",[]):
			if entry.get("plank",false) or entry.get("after") == null or entry.id != item.id:
				continue
			if entry.get("where") == "bag" and int(item.cell) == 0:
				return item
			if int(entry.cell) == int(item.cell):
				return item
	# 合成留在放下的位置（骨架 a79314cd）：合成件可能是拿起那件的名字、落在另一件的格子里，按名字认
	for item: Dictionary in [a,b]:
		for entry: Dictionary in result.get("cards",[]):
			if not entry.get("plank",false) and entry.get("after") != null and entry.id == item.id:
				return item
	return a if int(a.cell) > 0 or int(b.cell) == 0 else b

func select(result: Dictionary, owner: Dictionary, action: Dictionary) -> void:
	var key: String = JSON.stringify(action)
	if key == current_key:
		return
	current_key = key
	merging = action["do"] == "merge"
	page = 0
	error = "" if result.get("ok",true) else str(result.get("error","Can't swap."))
	shown = result.get("cards",[]).duplicate()
	if error != "" or result.is_empty():
		return
	var verb: String = action["do"]
	if verb == "merge":
		shown = shown.filter(func(c: Dictionary) -> bool: return c.get("after") != null)
	var at: int = int(action.get("cell",owner.get("cell",0)))
	# 先展示收件的一方。同名物品另有联动时，买入只认刚上架的那件。
	for i: int in shown.size():
		var entry: Dictionary = shown[i]
		if entry.get("id","") != owner.get("id") or entry.get("plank",false):
			continue
		if entry.get("where") == "bag" and entry.has("uid") and entry.uid != owner.get("uid") and verb != "merge":
			continue
		if verb == "buy":
			if entry.get("now") != null or entry.get("after") == null:
				continue
		elif verb == "merge" and entry.get("after") != null:
			pass   # 合成后留下的那件可能落在另一件的格子里（合成开局：异名两件合在后放的格）
		elif int(entry.cell) != at and not (entry.get("where") == "bag" and at == 0):
			continue
		if i > 0:
			shown.push_front(shown.pop_at(i))
		return
	if verb in ["swap_part","merge","nest"]:
		# 契约只发有变化的卡。接收件没变也要给它留第一页，不能把供件消失当作接收件的效果。
		shown.push_front({"id":owner.id,"cell":at,"same":true})

func unchanged() -> bool:
	return not shown.is_empty() and shown[page].get("same",false)

func bought_at(owner: Dictionary) -> int:
	var entry: Dictionary = shown[page] if not shown.is_empty() else {}
	if entry.get("id","") == owner.get("id") and entry.get("now") == null and entry.get("after") != null:
		return int(entry.cell)
	return 0

func captions(action: Dictionary, owner: Dictionary, money: int, after: int, target: int = -1) -> Array[String]:
	var name: String = owner.get("name","")
	var next: String = {"merge":"Merge","nest":"Put inside","bag":"To bag","take_out":"Take out","sell":"Sell",
		"swap_part":"Fit "+str({"mouth":"Trigger part","bottom":"Effect part","lining":"Boost part"}.get(action.get("slot",""),""))}.get(action["do"],"")
	if action["do"] == "merge":
		next = "Merge in slot %d" % int(owner.cell) if int(owner.cell) > 0 else "Merge in bag"
	elif action["do"] == "move":
		next = "Slot %d" % int(action.cell)
	elif action["do"] == "buy":
		next = "Buy"
		var at: int = bought_at(owner)
		if at > 0:
			next = "Start in slot %d" % at if target >= 0 and target != at else "Buy · Slot %d" % at
	if after != money or action["do"] in ["buy","sell"]:
		name += " · "+Cut.coin_text(money)
		if error == "":
			next += " · "+Cut.coin_text(after)+" left"
	return [name,next]

func resolve(action: Dictionary, card: Dictionary, pair: Array[Dictionary]) -> String:
	var verb: String = action["do"]
	var entry: Dictionary = shown[page] if not shown.is_empty() else {}
	if verb in ["buy","move"]:
		pair[0] = card
		if verb == "buy" and bought_at(card) == 0:
			return "Goes in the bag for tonight."
		if entry.get("id","") != card.get("id") or entry.get("after") == null:
			return "Shelf stays the same."
	if verb == "bag":
		return "In the bag tonight."
	if verb == "sell":
		return "Sold. Off the shelf tonight."
	if unchanged() and int(card.get("cell",0)) == 0:
		return "In the bag. Put it on the shelf to use it."
	if shown.is_empty() or unchanged():
		return "Shelf stays the same."
	return ""

func turn(step: int) -> void:
	if not shown.is_empty():
		page = posmod(page+step,shown.size())

func cards_for(owner: Dictionary, owners: Array, planks: Array) -> Array[Dictionary]:
	var entry: Dictionary = shown[page] if not shown.is_empty() else {}
	var card: Dictionary = owner
	if entry.get("plank",false):
		card = {}
		for plank: Dictionary in planks:
			if plank.get("id") == entry.id:
				card = plank
				break
	elif entry.get("where") == "bag":
		for c: Dictionary in owners:
			if c.get("uid",-1) == entry.get("uid",-2):
				card = c
				break
	elif not entry.is_empty() and not unchanged():
		for c: Dictionary in owners:
			if int(c.get("cell",0)) == int(entry.cell) and c.get("id","") == entry.id:
				card = c
				break
		if card.get("id","") != entry.id:
			card = owner if owner.get("id","") == entry.id else {}   # 合成后换了格子：还是拿起的那件
	var before: Variant = entry.get("now",card)
	if before == null and entry.get("after") != null and not card.is_empty() and merging:
		before = card   # 合成后落在别的格子，引擎在新格子上只给 after；合成前就是拿起的那件
	var after: Variant = entry.get("after",card)
	var from: Dictionary = with_lines(card,before) if before is Dictionary else {}
	var to: Dictionary = with_lines(card,after) if after is Dictionary else {}
	if entry.get("plank",false) and str(card.get("text","")) != "":
		# 木板的说法用卡上手写的那一句（写作线统一过），不用引擎拼的「下方那一段放了块时……」
		for d: Dictionary in [from,to]:
			if not d.is_empty():
				d.erase("says")
				d["lines"] = [{"on":str(card.text),"do":"","to":"","limit":""}]
	var cell: int = 0 if entry.get("where") == "bag" else int(entry.get("cell",card.get("cell",0)))
	if not to.is_empty() and entry.get("after") is Dictionary and not entry.after.has("tier") and merging:
		# 合成只合同等级的两件，合完升一级（规则 ops.can_merge）；引擎预览不带等级，界面按这条补上
		if from.has("tier"):
			to.tier = mini(3,int(from.tier)+1)
		else:
			to.erase("tier")
	return [under(from,cell,arms),under(to,cell,arms)]

func paint(s: Screen, owner: Dictionary, owners: Array, y: float) -> void:
	# 铺板时还没铺上的那块在 body.options 里（写作线 12-27：预览用卡上那一句）
	var planks: Array = s.view.get("shelf",{}).get("planks",[]).duplicate()
	if s.view.get("phase","") == "plank" and s.view.get("body",{}).get("options") is Array:
		planks.append_array(s.view.body.options)
	var shows: Array[Dictionary] = cards_for(owner,owners,planks)
	note(s,shows[0],shows[1],113,y,false)
	note(s,shows[1],shows[0],1051,y,true,error)
	s.shape([0,0,59,0,59,-24,129,19,59,62,59,38,0,38],s.INK,Vector2(891,y+163))
	if shown.size() > 1:
		s.words(Rect2(875,y+254,170,55),"%d / %d" % [page+1,shown.size()],27,s.INK,false,1)
		s.button("change_prev",Rect2(888,y+335,63,69),"‹")
		s.button("change_next",Rect2(965,y+335,63,69),"›")

func note(s: Screen, data: Dictionary, other: Dictionary, x: float, y: float, later: bool, why: String = "") -> void:
	var bg: Color = s.GREEN if later else s.PLUM
	s.slab(Rect2(x,y,753,444),s.INK,-4)
	s.slab(Rect2(x+11,y+12,731,415),s.PAPER,-5)
	s.slab(Rect2(x+13,y+11,188,117),bg,-6)
	s.words(Rect2(x+24,y+11,163,115),"After" if later else "Now",38,s.PAPER,true,1)
	if why != "":
		# 第六轮试玩二 4：写做不到的具体原因（「安装要 3 金币，你有 2」），不只写「做不到」
		s.words(Rect2(x+48,y+140,650,70),"Can't do that.",38,s.PLUM,true,1)
		s.words(Rect2(x+48,y+214,650,150),why,30,s.INK,false,1,3)
		return
	if later and unchanged() and int(data.get("cell",0)) == 0:
		s.words(Rect2(x+48,y+152,650,161),"Put it on the shelf to use it.",33,s.PLUM,false,1)
		return
	if data.is_empty():
		s.words(Rect2(x+48,y+152,650,161),"Removed" if later else "Off the shelf",41,s.PLUM,true,1)
		return
	if data.has("uid"):
		s.item(data,Rect2(x+207,y+19,122,114))
	s.words(Rect2(x+336,y+12,279,106),data.get("name",""),37,s.INK,true,0,2)
	if int(data.get("n",-1)) >= 0:
		var color: Color = bg if data.n != other.get("n") else s.INK
		s.words(Rect2(x+615,y+18,107,96),str(data.n),44,color,true,2)
	s.beam(Rect2(x+30,y+138,688,11),-3)
	var rows: Array = data.get("lines",[])
	var previous: Array = other.get("lines",[])
	var box := Rect2(x+58,y+151,657,265)
	_effect_rows(s,rows,previous,box.grow_individual(0,box.position.y-tag_row(s,data,box,27),0,0),bg)

## 本事小标签另起一行（描边小框，和正文同一档 27），放不下折行；返回正文从哪开始，没有本事不留空行。
func tag_row(s: Screen, data: Dictionary, box: Rect2, pt: int) -> float:
	var boxes: Array[Dictionary] = Tags.place(data,Rect2(box.position+Vector2(0,6),Vector2(box.size.x,0)),roundi(pt*(1.25 if s.large else 1.0)))
	for b: Dictionary in boxes:
		Tags.frame(s,b.rect,s.INK,false)
		s.words(b.rect.grow_individual(2-Tags.PAD,0,2-Tags.PAD,0),b.text,pt,s.INK,false,1)
	return box.position.y if boxes.is_empty() else boxes.back().rect.end.y+Tags.ROW_GAP

## 四行全画。放不下先收行间空隙，再一号一号减字，最小到正文下限，不截断。
func _effect_rows(s: Screen, rows: Array, previous: Array, box: Rect2, bg: Color) -> void:
	var count := mini(Copy.MAX_LINES,rows.size())
	if count == 0:
		return
	var texts: Array[String] = []
	for i: int in count:
		texts.append(Copy.line(rows,i).strip_edges(false,true))   # 句尾空白不算宽，免得一行量着放得下、画出来出框
	var scale: float = 1.25 if s.large else 1.0
	var point := 27
	var heights: Array[float] = []
	while true:
		var px := roundi(point*scale)
		heights.clear()
		var total := 0.0
		for text: String in texts:
			heights.append(s.wrap_text(s._body,text,px,box.size.x).size()*px*1.17)
			total += heights.back()
		if total <= box.size.y or px <= 24:
			break
		point -= 1
	var used := 0.0
	for h: float in heights:
		used += h
	var gap := maxf(0,minf((box.size.y-used)/count,100-float(heights.max())))
	var top := box.position.y
	for i: int in count:
		var cell := Rect2(box.position.x,top,box.size.x,heights[i]+gap)
		var changed: bool = i >= previous.size() or previous[i] != rows[i]
		if changed:
			s.slab(Rect2(box.position.x-29,cell.position.y+maxf(4,gap*0.5),14,maxf(12,heights[i]-8)),bg,-3)
		var lines := roundi(heights[i]/(roundi(point*scale)*1.17))
		s.words(cell,texts[i],point,bg if changed else s.INK,false,0,maxi(1,lines))
		top = cell.end.y
