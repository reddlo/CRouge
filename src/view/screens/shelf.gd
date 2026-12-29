extends RefCounted
const Cut := preload("res://src/view/common/cut_theme.gd")
## 架子只测量占格和指针命中。能否交易、合并、套入由 can、卡片提示和 act 决定。
const Screen := preload("res://src/view/screens/screen.gd")
const Placement := preload("res://src/view/common/placement_guide.gd")
const Item := preload("res://src/view/common/item_view.gd")
const Live := preload("res://src/view/screens/live_cards.gd")
const L := preload("res://src/view/screens/layout16.gd")
const Copy := preload("res://src/view/common/card_copy.gd")
const UI := preload("res://src/view/screens/ui_kit.gd")
const FIRST := 178.0
const SPAN := 1080.0
const BAG := 1340.0
const ROW := 827.0

var slots: Dictionary = {}
var focus_uid: int = -1
var owners: Array = []
var shelf: Dictionary
var bag: Dictionary
var count: int
var pitch: float
var capacity: int
var placement: Placement
var fits: Array[Rect2] = []
var links: Array[Dictionary] = []
var twins: Array[Item] = []
var arms: Array = []
var lit: Array[int] = []
## 我这边各段铺的板材名（段号 → 名字），傍晚前写在架子下的段名后面。
var plank_names: Dictionary = {}

func clear_placement() -> void:
	if placement != null and placement.visible:
		placement.clear()

func hints(s: Screen) -> void:
	if placement == null:
		placement = Placement.new()
		placement.z_index = 13
		placement.size = Vector2(1920,1080)
		s.add_child(placement)
	placement.position = s.margin
	if s.motion == 0:
		twins.clear()
	placement.setup(fits,links,twins)

func setup(view: Dictionary) -> void:
	focus_uid = -1
	shelf = view.get("shelf",{}).duplicate()
	arms = view.get("top",{}).get("arms",[1,2,3])
	shelf.items = Live.row(shelf.get("items",[]),shelf.get("live",[]),arms)
	bag = view.get("bag",{})
	count = int(shelf.get("cells",0))
	# 板始终有三段。架还没接到梢段时给板的梢头留位置，不画没开放的格。
	pitch = (SPAN if count > 6 else 900.0)/maxi(5,count)
	capacity = int(bag.get("cells",0))
	slots.clear()
	owners = shelf.get("items",[])+bag.get("items",[])
	for card: Dictionary in shelf.get("items",[]):
		var start: int = int(card.cell)
		for cell: int in range(start,start+int(card.cells)):
			slots[cell] = card

func why_at(card: Dictionary, at: int) -> String:
	if at < 1 or at + int(card.cells) > count + 1:
		return "Needs %s together." % Plural.of(card.cells,"slot")
	for i: int in range(at,at+int(card.cells)):
		if slots.has(i) and slots[i].uid != card.uid:
			return "Here: " + str(slots[i].name)
	return ""

## 第五轮 15：两格、三格的物品拖到能容下它的几格里任何一格都算，自动靠齐到放得下的那个起头格。
func fit_at(card: Dictionary, at: int) -> int:
	if why_at(card,at) == "":
		return at
	for back: int in range(1,int(card.get("cells",1))):
		if why_at(card,at-back) == "":
			return at-back
	return at

## 拖到第 at 格：空着放得下就一步 move；占着就按先后插进去，别的让位，整排一次交给骨架（arrange）。
## 往外拖插在那件后面，往里拖或从背囊拿来插在那件前面。架子总共挂不下才说。
func place(card: Dictionary, at: int) -> Dictionary:
	at = fit_at(card,at)
	if why_at(card,at) == "":
		return {"action":{"do":"move","uid":int(card.uid),"cell":at},"why":""}
	var others: Array = shelf.get("items",[]).filter(func(c: Dictionary) -> bool: return int(c.uid) != int(card.uid))
	others.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.cell) < int(b.cell))
	var total: int = int(card.cells)
	for o: Dictionary in others:
		total += int(o.cells)
	if total > count:
		return {"action":{},"why":"No room on the shelf. Use the bag first."}
	var index: int = others.size()
	for i: int in others.size():
		var first: int = int(others[i].cell)
		if at <= first+int(others[i].cells)-1:
			var outward: bool = int(card.cell) > 0 and int(card.cell) < first
			index = i+1 if outward and at >= first else i
			break
	var order: Array = []
	var before: int = 0
	for i: int in others.size():
		if i == index:
			order.append(int(card.uid))
		order.append(int(others[i].uid))
		if i < index:
			before += int(others[i].cells)
	if index >= others.size():
		order.append(int(card.uid))
	var start: int = clampi(at-before,1,count-total+1)
	return {"action":{"do":"arrange","order":order,"start":start},"why":""}

## 背包里的一件和架上的一件对调（第六轮试玩二 7：背包满时把钥匙拖到长嘴壶上，直接换）：
## 架上那件进背包，背包那件挂到它的位置上；架子挂不下才说。两件都在架上、都在背包里的不归这里管。
func swap_with(card: Dictionary, other: Dictionary) -> Dictionary:
	var up: Dictionary = card if int(card.cell) == 0 else other	  # 从背包上架的
	var down: Dictionary = other if int(card.cell) == 0 else card	# 从架上进背包的
	if int(up.cell) != 0 or int(down.cell) == 0:
		return {"action":{},"why":""}
	var others: Array = shelf.get("items",[]).duplicate()
	others.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.cell) < int(b.cell))
	var order: Array = []
	var total: int = 0
	var start: int = count+1
	for o: Dictionary in others:
		var c: Dictionary = up if int(o.uid) == int(down.uid) else o
		order.append(int(c.uid))
		total += int(c.cells)
		start = mini(start,int(o.cell))
	if total > count:
		return {"action":{},"why":"%s is bigger than %s. No room." % [up.name,down.name]}
	return {"action":{"do":"arrange","order":order,"start":clampi(start,1,count-total+1)},"why":""}

## 近、中、梢三段在架子下的分界（画面横坐标）。傍晚前对面的板材条用同一组分界，格子和段严丝合缝。
const RULE_PER_SEG := 3   # 每段几格（data/rules.json 的 cells_per_seg）

func edges() -> Array[float]:
	return [FIRST,FIRST+3*pitch,FIRST+minf(6*pitch,SPAN-167),FIRST+SPAN]

func has_room(card: Dictionary) -> bool:
	if bag.get("items",[]).size() < capacity:
		return true
	for i: int in range(1,count+1):
		if why_at(card,i) == "":
			return true
	return false

func twin(a: Dictionary, b: Dictionary) -> bool:
	for uid: Variant in a.get("partners",[]):
		if int(uid) == int(b.uid):
			return true
	return false

## 同名不同级的拖到一起只会换位置：说一声为什么没合成（第七轮试玩：以为会合成，结果换了位置，没人说为什么）。
static func not_merged(s: Screen, a: Dictionary, b: Dictionary) -> String:
	if not s.can("merge") or str(a.get("id","")) != str(b.get("id","")) or int(a.get("uid",-1)) == int(b.get("uid",-1)):
		return ""
	return "Match the level to merge. Swap only." if int(a.get("tier",0)) != int(b.get("tier",0)) else ""

func merge_action(a: Dictionary, b: Dictionary) -> Dictionary:
	var kept: Array = []
	for d: Dictionary in a.get("dents",[])+b.get("dents",[]):
		if kept.size() < 3 and not kept.has(d.id):
			kept.append(d.id)
	return {"do":"merge","a":int(a.uid),"b":int(b.uid),"dents":kept}

## 这一局开了哪几类物品：架子左边常驻一排小图标，鼠标停上去出名字和一句话（重玩诊断 1）。
func kinds(s: Screen) -> void:
	var rows: Array = s.top.get("fam_cards",[]) if s.top.get("fam_cards") is Array else []
	if rows.is_empty():
		return
	s.words(Rect2(14,934,150,30),"This run",20,s.PAPER,false,1)
	for i: int in rows.size():
		var k: Dictionary = rows[i]
		var r := Rect2(16+(i%3)*50,968+(i/3)*50,44,44)
		if not s.mark("families",str(k.get("fam","")),r,true):
			s.words(r,str(k.get("name","")).left(1),24,s.PAPER,true,1)
		s.tip(r,str(k.get("name","")),str(k.get("text","")))

func paint(s: Screen, selling: bool) -> void:
	fits.clear()
	links.clear()
	twins.clear()
	# 16：我的区——紫色整块，上沿一道墨线，左上角写「我的架子」。
	s.draw_rect(Rect2(-s.margin.x,780,s.size.x+10,320+s.margin.y),s.PLUM)
	s.draw_line(Vector2(-s.margin.x,780),Vector2(1920+s.margin.x,780),s.INK,6)
	s.words(Rect2(14,786,160,44),"My shelf",28,s.PAPER,true,0)
	s.words(Rect2(14,873,150,53),Plural.of(count,"slot"),28,s.PAPER,false,1)
	kinds(s)
	# 16：金币只在信息栏写一次，我的区不再重复。
	var carry: Dictionary = s.held.get("card",{})
	var w: float = count * pitch
	var split := edges()
	var labels := segment_labels(s,split)
	# 统筹 12-28 界面零件：纸白底板（九宫格）、横杆（只拉横段）、每格一个吊扣
	UI.draw(s,"rack-frame",Rect2(FIRST-17,784,1114,272))
	UI.draw(s,"rack-rail",Rect2(FIRST-2,800,w+4,28))
	for i: int in count:
		slot(s,i+1,carry,labels[mini(2,i/RULE_PER_SEG)].contains("\n"))
	for card: Dictionary in shelf.get("items",[]):
		var area := Rect2(FIRST+(int(card.cell)-1)*pitch,ROW,card.cells*pitch,180)
		var stacked := false
		for j: int in 3:
			if labels[j].contains("\n") and area.position.x < split[j+1] and area.end.x > split[j]:
				stacked = true
		draw_card(s,card,area,carry,true,stacked)
	# 起点可以落在原物品覆盖的后半段，举起后也要逐格命中。
	if not carry.is_empty() and int(carry.cell) > 0:
		for i: int in range(int(carry.cell)+1,int(carry.cell)+int(carry.cells)):
			s.target("cell%d" % i,Rect2(FIRST+(i-1)*pitch,ROW,pitch,177),{"cell":i})
	segments(s,carry,split,labels)
	paint_bag(s,carry)
	if not carry.is_empty():
		tools(s,carry,selling)
		hints(s)
	else:
		clear_placement()

func slot(s: Screen, cell: int, carry: Dictionary, stacked: bool) -> void:
	var x: float = FIRST+(cell-1)*pitch
	var rect := Rect2(x,ROW,pitch,177)
	if s.view.get("phase","") == "rack":
		# 开打前：我方横杆上每格一个格号底写格号，跟对方那排一格对一格
		UI.at(s,"rack-stud-me",Vector2(x+pitch*0.5,814))
		s.words(Rect2(x+pitch*0.5-22,794,44,40),str(cell),22,s.PAPER,true,1)
	else:
		UI.at(s,"rack-tab",Vector2(x+pitch*0.5,814))
	if not carry.is_empty() and why_at(carry,fit_at(carry,cell)) == "":
		fits.append(rect.grow(-6))
	if not slots.has(cell):
		# 空格：吊扣下挂一只空钩，下面一个虚线框写格号
		UI.at(s,"rack-hook",Vector2(x+pitch*0.5,821))
		var box := Rect2(x+pitch*0.5-minf(67,pitch*0.5-6),858,minf(134,pitch-12),108 if stacked else 119)
		UI.draw(s,"rack-empty",box)
		s.words(box,str(cell),33,s.PLUM,true,1)
		s.target("cell%d" % cell,rect,{"cell":cell})
	elif not carry.is_empty() and slots[cell].uid != carry.get("uid",-1):
		# 拿着东西时，挂了别人的格子在横杆上也能落：插进这一格，别的让位（14 第 6 条）。
		var strip := Rect2(x,787,pitch,44)
		if s.focus_id == "cell%d" % cell:
			s.slab(Rect2(x+2,790,8,40),s.WATER)
		s.target("cell%d" % cell,strip,{"cell":cell})

## 七格架的外侧只有一格宽。先量段名和板数，放不下时给板数留第二行。
const EXTRA_ROW := 31.0

func segment_labels(s: Screen, split: Array[float]) -> PackedStringArray:
	var labels := PackedStringArray()
	for j: int in 3:
		var label: String = ["Inner","Middle","Outer"][j]+" ×%d" % arms[j]
		if plank_names.has(j+1) and j*RULE_PER_SEG < count:
			var planks := "Planks: %d" % plank_names[j+1].size()
			var one := label+" · "+planks
			var room := split[j+1]-split[j]-12
			label = one if s.width(s._body,one,33 if s.large else 26) <= room else label+"\n"+planks
		labels.append(label)
	return labels

func segments(s: Screen, carry: Dictionary, split: Array[float], labels: PackedStringArray) -> void:
	lit.clear()
	var at: int = int(s.zone(s.focus_id).get("action",{}).get("cell",carry.get("cell",0)))
	var pin: float = -1
	if not carry.is_empty() and at > 0:
		at = fit_at(carry,at)
	if not carry.is_empty() and at > 0 and why_at(carry,at) == "":
		# 和物品挂点共用横坐标。正好压在分界线上的挂钩同时点亮两侧。
		pin = FIRST+(at-1+carry.cells*0.5)*pitch
	var pin_y := 1007.0
	for j: int in 3:
		var r := Rect2(split[j]+2,1003,split[j+1]-split[j]-4,47)
		var label := labels[j]
		if label.contains("\n"):
			r = r.grow_individual(0,EXTRA_ROW,0,0)
		var hot: bool = pin >= split[j]-0.01 and pin <= split[j+1]+0.01
		if hot:
			lit.append(j+1)
			s.slab(r,s.WATER,-2)
			pin_y = minf(pin_y,r.position.y+4)
		if j:
			UI.at(s,"rack-seam",Vector2(split[j]-3,1026.5))
		var first_out: int = 2*int(RULE_PER_SEG)+1
		if j == 2 and count < first_out:
			# 未开通的外侧上方没有物品，给说明留两行。
			r = r.grow_individual(0,33,-12,0)
			s.words(r,label+"\nat "+Plural.of(first_out,"slot"),24,Color(s.PLUM,0.65),false,1,2)
			continue
		if j == 2:
			r.size.x -= 12   # 避开右下的铆钉
		s.words(r,label,26,s.INK if hot else s.PLUM,false,1,2)
	if pin > 0:
		s.shape([-13,0,14,0,0,-15],s.WATER,Vector2(pin,pin_y))

const SPARES_TAG := Rect2(1524,776,150,52)
var _spares_seen: int = -1

func paint_bag(s: Screen, carry: Dictionary) -> void:
	s.words(Rect2(BAG,786,472,44),"Bag  %d / %d" % [bag.get("items",[]).size(),capacity],28,s.PAPER,true)
	var spares: Array = bag.get("loose",[])
	UI.put(s,"bag-base")
	# 第七轮试玩（0281–0283）：「配件 N」原来压在背包提手底下，挪到提手左边、画在背包图上层；
	# 没装的时候橙底，一眼看得见。刚买到一件（数变多）提示条说下一步。
	if not spares.is_empty() and carry.is_empty() and s.can("swap_part"):
		var tag := SPARES_TAG
		s.slab(tag,s.LIVE)
		s.words(tag.grow(-6),"Parts %d" % spares.size(),26,s.INK,true,1)
		s.target("spares",tag,{})
		if _spares_seen >= 0 and spares.size() > _spares_seen:
			s.call_deferred("show_error","Click a part above the bag to fit it.")
	_spares_seen = spares.size()
	if capacity <= 0:
		s.words(Rect2(BAG,848,510,178),"No bag",34,s.PLUM,true,1)
		return
	var bag_pitch: float = 520.0 / capacity
	for i: int in capacity:
		var rect := Rect2(BAG+i*bag_pitch,851,bag_pitch,172)
		var cell := Rect2(rect.position.x,850,bag_pitch-1,174)
		if i < bag.items.size():
			UI.draw(s,"bag-slot",cell)
			draw_card(s,bag.items[i],rect,carry,false)
		else:
			UI.draw(s,"bag-empty",cell)
			if not carry.is_empty() and (int(carry.cell) != 0 or s.held.id.begins_with("good")):
				fits.append(rect.grow(-6))
			s.target("bag%d" % i,rect,{"bag":true})

func draw_card(s: Screen, card: Dictionary, rect: Rect2, carry: Dictionary, hook: bool, stacked: bool = false) -> void:
	var id: String = "own%d" % card.uid
	s.target(id,rect,{},"",card,s.can("move") or s.can("bag") or s.can("sell") or s.can("nest") or s.can("merge"))
	if stacked:
		rect.size.y -= EXTRA_ROW   # 只给文字让位，仍能点整格
	var art: Rect2 = rect.grow(-7)
	if not carry.is_empty() and carry.uid == card.uid:
		s.draw_rect(rect.grow(-4),s.PLUM,false,4)
		return
	var merge: bool = not carry.is_empty() and s.can("merge") and twin(carry,card)
	if merge:
		s.slab(rect.grow(-2),s.GREEN)
	elif s.focus_id == id or focus_uid == int(card.uid):
		s.slab(rect.grow(-2),s.GREEN)
	var benched: bool = bool(card.get("bench",false))
	var labeled: bool = card.get("tonight_only",false) or benched
	if labeled:
		art.size.y -= 77
		var stamp := Rect2(rect.position.x+3,rect.end.y-79,rect.size.x-6,75)
		s.slab(stamp,s.INK,-2)
		# 第六轮试玩一 6：挑了「今晚不上场」的那件，架上变灰、底下写「今晚歇着」
		s.words(stamp,"Out\ntonight" if benched else "On\nloan",25,s.PAPER if benched else s.WATER,false,1,2)
	for quest: Dictionary in s.quests:
		if not labeled and int(quest.get("uid",-1)) == int(card.uid) and quest.get("want","") != "":
			labeled = true
			if hook:
				art.size.y -= 79
				parcel(s,quest,Rect2(rect.position.x+3,rect.end.y-81,rect.size.x-6,78))
			else:
				# 第六轮试玩一 9：背包格矮，两行的签把等级、秒数挤没了；背包里收成一行窄条，只写期限
				art.size.y -= 40
				parcel(s,quest,Rect2(rect.position.x+3,rect.end.y-42,rect.size.x-6,39),true)
			break
	art.size.y -= 34   # 第五轮 10：物品下面留一行写第一次什么时候动（物品图是浮在画布上的控件，签不能压在图上）
	s.item(card,art,false,826 if hook else -1,not hook)   # 背包里撑满格子、左下标占几格；架上照旧按格数
	if benched and s.common.available():
		s.common.items[s.common.item_index-1].modulate = Color(0.55,0.55,0.55,0.55)
	first_beat(s,card,Rect2(rect.position.x,art.end.y+1,rect.size.x,34))
	if merge and s.common.available():
		twins.append(s.common.items[s.common.item_index-1])
	if not s.common.available() and not labeled and card.get("belly") != null:
		s.slab(Rect2(rect.end.x-46,rect.end.y-42,42,42),s.INK)
		s.words(Rect2(rect.end.x-46,rect.end.y-42,42,42),"In",24,s.PAPER,true,1)   # 里面装着东西（15：不说「肚」）

## 第五轮 10：第一次什么时候动。按卡上真正按时触发的那个间隔（引擎给的 every，「每 10 秒」）算；没有按时触发的写「不计时」。
## 战斗里被减速、快进以后的真数在战斗悬停卡上（「还差 N 秒」）。
static func first_secs(card: Dictionary) -> String:
	if card.has("every"):
		var m := RegEx.create_from_string("Every ([0-9.]+)s").search(str(card.every))
		return m.get_string(1) if m != null else ""
	return str(float(card.get("secs",0))).trim_suffix(".0") if float(card.get("secs",0)) > 0 else ""

static func first_text(card: Dictionary) -> String:
	var n: String = first_secs(card)
	if n != "":
		return "First: %ss" % n
	# 写作线 12-27：没有「每 N 秒」的写它靠什么触发，不写「不计时」
	var when: String = trigger_of(card)
	return "When: %s" % when if when != "" else "Wait"

## 卡上头一句冒号前那半句（「右边的物品放块时」），就是它靠什么触发。
static func trigger_of(card: Dictionary) -> String:
	for row: String in Copy.rows(card):
		var at: int = row.find(":")
		if at > 0:
			return row.left(at).strip_edges()
	return ""

## 架上每件左上角一个小签：「10秒」，慢的一眼看得出来。
func first_beat(s: Screen, card: Dictionary, rect: Rect2) -> void:
	var n: String = first_secs(card)
	var label: String = "%ss" % n if n != "" else "Wait"
	var tag := Rect2(rect.position.x+4,rect.position.y,minf(rect.size.x-8,74 if n != "" else 92),32)
	UI.draw(s,"rack-clock",tag.grow(4))
	s.words(tag.grow_individual(-2,0,-2,0),label,22,s.INK,true,1)

func parcel(s: Screen, quest: Dictionary, area: Rect2, one_line: bool = false) -> void:
	var name: String = s.show_of(str(quest.want))   # want 是数据里的外号键，牌上写显示名
	var left: int = int(quest.get("nights_left",-1))
	var due: String = "No rush" if left < 0 else ("Today" if left == 0 else "%d left" % left)
	# 跟委托页同一句（审查四 15）：「今晚前」「明晚前」；再远的牌子上放不下，照旧写「剩 N 晚」，委托页里写全
	if str(quest.get("due_text","")) in ["Due today","Due tomorrow"]:
		due = str(quest.due_text).trim_prefix("Due ")
	s.slab(area,s.INK,-2)
	if one_line:
		s.words(area.grow_individual(-3,0,-3,0),due,22,s.WATER,false,1)   # 格子太窄，只写期限；给谁在委托页、悬停卡里
		return
	if s.width(s._body,"For "+name,31 if s.large else 25) <= area.size.x:
		name = "For "+name
	else:
		s.shape([-12,-12,12,-12,0,1],s.INK,Vector2(area.get_center().x,area.position.y+1))
	s.words(Rect2(area.position,Vector2(area.size.x,38)),name,25,s.PAPER,false,1)
	s.words(Rect2(area.position+Vector2(0,37),Vector2(area.size.x,38)),due,24,s.WATER,false,1)

func nested(card: Dictionary) -> bool:
	var belly: Variant = card.get("belly")
	return belly is Dictionary and belly.get("kind") == "套"

## 拿着物品时（主人 12-27）：不再横一条黑条压住场景和店主，只把右侧按钮换成「出售，得 N 金币」「放回去」等，
## 一句提示写在按钮上方。
func tools(s: Screen, card: Dictionary, selling: bool) -> void:
	s.layer = 3
	var msg: String = held_message(s,card)
	# 本页原来的右侧按钮让出来：热区去掉，底色盖住
	var top: float = L.SECOND[2].position.y-8
	s.clear_area(Rect2(L.SIDE.position.x+2,top,L.SIDE.size.x+s.margin.x,L.MINE_Y-top),s.PAPER.lerp(s.INK,0.06))
	var good: bool = s.held.id.begins_with("good")
	var row: Array = []   # [id, 字, 不能点的原因]
	if selling and not good:
		s.primary_button("sell","Sell · "+Cut.coin_text(int(card.sell)),{})
		row.append(["put_back","Put back",""])
	else:
		s.primary_button("put_back","Put back",{})
	if nested(card) and s.can("take_out"):
		row.append(["take_out","Take out "+str(card.belly.name),""])
	if s.can("scrap") and not good:
		var svc: Dictionary = s.body.service.get("scrap",{}) if s.body.get("service") != null else {}
		var price: String = "  "+Cut.coin_text(svc.price) if svc.has("price") else ""
		row.append(["scrap","Remove"+price,str(svc.get("why",""))])
	for i: int in row.size():
		s.row_button(i,row.size(),row[i][0],row[i][1],{},row[i][2])
	# 提示：落到哪、会怎样；骨架给的出售附带说明（「肚里的滚蛋还你」）跟在后面。写在场景区最下面那行（平时写剩余金币）。
	var note: String = str(card.get("sell_note","")).strip_edges() if selling and not good else ""
	var box: Rect2 = L.MONEY
	s.clear_area(box.grow(2),s.PAPER)
	s.words(box.grow_individual(-12,0,-12,0),"%s  ·  %s" % [card.name,msg]+("  "+note if note != "" else ""),26,s.INK,false,0)

func held_message(s: Screen, card: Dictionary) -> String:
	var dest: Dictionary = s.zone(s.focus_id)
	var msg: String = "Pick a lit spot."
	if dest.has("action") and dest.action.has("cell"):
		var at: int = fit_at(card,int(dest.action.cell))   # 自动靠齐（第五轮 15）
		msg = why_at(card,at)
		if msg == "":
			msg = ("Buy · " if s.held.id.begins_with("good") else "")+"Slot %d" % at
			if not nested(card):
				neighbors(card,at)
	elif not dest.get("card",{}).is_empty() and dest.id.begins_with("own"):
		msg = relation(s,card,dest.card)
	elif dest.get("action",{}).has("bag"):
		msg = "Buy for bag" if s.held.id.begins_with("good") else "To bag"
	elif dest.get("id","") == "sell":
		msg = "Sell"
	elif dest.get("id","") == "take_out":
		msg = "Take out"
	if s.message != "":
		msg = s.message
	return msg

## 第五轮 3：放不放得进去照骨架预览；放不进去就说互换，跟松手以后真做的一样。
static func nest_fits(s: Screen, card: Dictionary, other: Dictionary) -> bool:
	var changes: Variant = s.get("changes")
	if changes == null or not changes.query.is_valid():
		return int(card.get("cells",1)) < int(other.get("cells",1))
	var answer: Dictionary = changes.request({"do":"nest","uid":int(card.uid),"into":int(other.uid)})
	return answer.is_empty() or bool(answer.get("ok",true))

func relation(s: Screen, card: Dictionary, other: Dictionary) -> String:
	if card.uid == other.uid:
		return "Put back"
	if s.can("merge") and twin(card,other):
		return "Buy & merge" if s.held.id.begins_with("good") else "Merge"
	if shelf.get("merge_hint","") != "":
		return str(shelf.merge_hint)
	if s.held.id.begins_with("good"):
		return "Here: "+str(other.name)
	if s.can("nest") and other.get("belly") == null and nest_fits(s,card,other):
		return "Put in %s" % other.name
	if s.can("move") and int(other.cell) > 0:
		return "Different levels. Swap only." if not_merged(s,card,other) != "" else "Swap with %s" % other.name
	return "Here: "+str(other.name)

func neighbors(card: Dictionary, at: int) -> void:
	for line: Dictionary in card.get("lines",[]):
		var to: String = str(line.get("to",""))
		for side: String in ["里","外"]:
			var cell: int = at-1 if side == "里" else at+int(card.cells)
			if not slots.has(cell) or slots[cell].uid == card.uid:
				continue
			if not (to.contains(side) or to in ["两侧","相邻","邻居","相邻的物品"]):
				continue
			var own_cell: int = at if side == "里" else at+int(card.cells)-1
			var a := Vector2(FIRST+(own_cell-0.5)*pitch,825)
			var b := Vector2(FIRST+(cell-0.5)*pitch,793)
			links.append({"from":a,"to":b,"text":"%s → %s" % [line["do"],slots[cell].name]})
