extends RefCounted
## 契约四 2.3。只认流程层给的本格实数与预览结果，同一视图中的同一动作只问一次。
const Screen := preload("res://src/view/screens/screen.gd")
const Detail := preload("res://src/view/common/item_card.gd")
var query: Callable
var results: Dictionary = {}
var current_key: String
var page: int
var shown: Array

func reset(data: Dictionary, callback: Callable) -> void:
	query = data.get("preview",callback) if data.get("preview",callback) is Callable else callback
	results.clear()
	current_key = ""
	page = 0
	shown = []

static func with_lines(card: Dictionary, effect: Dictionary) -> Dictionary:
	var out: Dictionary = card.duplicate()
	for k: String in ["lines","n","name","tier","tier_name","tags","secs","star","belly","dents","patched"]:
		if effect.has(k):
			out[k] = effect[k]
	return out

static func row(cards: Array, live: Array) -> Array:
	if live.is_empty():
		return cards
	var out: Array = []
	for old: Dictionary in cards:
		var card: Dictionary = old
		for effect: Dictionary in live:
			if effect.get("cell",-1) == old.get("cell",0) and effect.get("id","") == old.get("id",""):
				card = with_lines(old,effect)
				break
		out.append(card)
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

func select(result: Dictionary, owner: Dictionary, action: Dictionary) -> void:
	var key: String = JSON.stringify(action)
	shown = result.get("cards",[])
	if key == current_key:
		return
	current_key = key
	page = 0
	for i: int in shown.size():
		var change: Dictionary = shown[i]
		if change.get("after") == null:
			continue
		if change.get("cell",-1) == owner.get("cell",0):
			page = i
			break
		if shown[page].get("after") == null:
			page = i

func turn(step: int) -> void:
	if not shown.is_empty():
		page = posmod(page+step,shown.size())

func paint(s: Screen, owner: Dictionary, owners: Array, y: float) -> void:
	var entry: Dictionary = shown[page] if not shown.is_empty() else {}
	var card: Dictionary = owner
	for c: Dictionary in owners:
		if c.get("cell",0) == entry.get("cell",-1) and c.get("id","") == entry.get("id",""):
			card = c
			break
	var before: Variant = entry.get("now",card)
	var after: Variant = entry.get("after",card)
	var from: Dictionary = with_lines(card,before) if before is Dictionary else {}
	var to: Dictionary = with_lines(card,after) if after is Dictionary else {}
	note(s,from,to,113,y,false)
	note(s,to,from,1051,y,true)
	s.shape([0,0,59,0,59,-24,129,19,59,62,59,38,0,38],s.INK,Vector2(891,y+163))
	if shown.size() > 1:
		s.words(Rect2(875,y+254,170,55),"%d / %d" % [page+1,shown.size()],27,s.INK,false,1)
		s.button("change_prev",Rect2(888,y+335,63,69),"‹")
		s.button("change_next",Rect2(965,y+335,63,69),"›")

func note(s: Screen, data: Dictionary, other: Dictionary, x: float, y: float, later: bool) -> void:
	var bg: Color = s.GREEN if later else s.PLUM
	s.slab(Rect2(x,y,753,444),s.INK,-4)
	s.slab(Rect2(x+11,y+12,731,415),s.PAPER,-5)
	s.slab(Rect2(x+13,y+11,188,117),bg,-6)
	s.words(Rect2(x+24,y+11,163,115),"之后" if later else "现在",38,s.PAPER,true,1)
	if data.is_empty():
		s.words(Rect2(x+48,y+152,650,161),"已取下" if later else "还没挂上",41,s.PLUM,true,1)
		return
	s.item(data,Rect2(x+207,y+19,122,114))
	s.words(Rect2(x+336,y+12,279,106),data.get("name",""),37,s.INK,true,0,2)
	if int(data.get("n",-1)) >= 0:
		var color: Color = bg if data.n != other.get("n") else s.INK
		s.words(Rect2(x+615,y+18,107,96),str(data.n),44,color,true,2)
	s.beam(Rect2(x+30,y+138,688,11),-3)
	var rows: Array = data.get("lines",[])
	var previous: Array = other.get("lines",[])
	var height: float = minf(100,265.0/maxi(1,mini(3,rows.size())))
	for i: int in mini(3,rows.size()):
		var line: String = Detail.effect(rows[i]) if rows[i] is Dictionary else str(rows[i])
		var changed: bool = i >= previous.size() or previous[i] != rows[i]
		var offset: float = y+151+height*i
		if changed:
			s.slab(Rect2(x+29,offset+10,14,height-21),bg,-3)
		s.words(Rect2(x+58,offset,657,height),line,27,bg if changed else s.INK,false,0,2)
