extends "res://src/view/screens/screen.gd"
const Shelf := preload("res://src/view/screens/shelf.gd")
const Copy := preload("res://src/view/common/card_copy.gd")

const Live := preload("res://src/view/screens/live_cards.gd")
const Peek := preload("res://src/view/screens/peek.gd")
var peek: Peek
var changes := Live.new()
var preview_action: Callable
var rack := Shelf.new()
var world := preload("res://src/view/screens/scenery.gd").new()
var pair: Array[Dictionary] = []
## 主人 12-27：拖到另一件上不弹整屏。要问的时候（放进去、会丢东西的合成）场景和架子照常，只把右侧换成「现在／之后」和按钮。
var pending: String = ""   # "merge" / "nest" / ""
var marks: Array = []
var last_read: Dictionary = {}
var drift: Vector2
var speed: Vector2
var tilt: float

func reset_page() -> void:
	changes.reset(view,preview_action)
	rack.setup(view)
	if view.phase in ["event","map","rack","wild","pick","plank","shop"]:
		world.setup(view,motion)
		if world.progress < 1:
			set_process(true)
	last_read = {}
	if peek != null:
		peek.hide()
		peek.source = ""
		peek.foot_id = ""
	speed = Vector2.ZERO
	tilt = 0.0
	pending = ""
	pair.clear()
	marks.clear()

func take(z: Dictionary) -> void:
	super.take(z)
	drift = carry_target()
	speed = Vector2.ZERO
	if motion == 2 and not z.card.is_empty():
		drift.y += 23
		speed.y = -180

func carry_target() -> Vector2:
	var r: Rect2 = zone(focus_id).get("rect",Rect2(900,577,120,100))
	var pos: Vector2 = r.get_center() if keyboard else pointer
	return pos.clamp(Vector2(95,139),Vector2(1825,1053))

func point_at(pos: Vector2) -> void:
	super.point_at(pos)
	if motion == 2 and not held.is_empty():
		set_process(true)

func _process(delta: float) -> void:
	super._process(delta)
	if world.advance(delta,motion):
		set_process(true)
	if held.is_empty() or held.get("card",{}).is_empty() or motion != 2 or keyboard:
		return
	var dest: Vector2 = carry_target()
	# 指针的命中始终即时，只有图像慢半拍跟上，阻尼到位就停。
	var dt: float = minf(delta,0.034)*0.5
	for _step: int in 2:
		speed += ((dest-drift)*1150-speed*59)*dt
		drift += speed*dt
		drift = dest+(drift-dest).limit_length(32)
	tilt = clampf(-speed.x*0.000105,-0.115,0.115)
	if drift.distance_to(dest) > 0.7 or speed.length() > 2:
		set_process(true)
	else:
		drift = dest
		tilt = 0

func spendable() -> int:
	return int(top.get("spendable",top.money))

func money_hint(r: Rect2) -> void:
	if guiding() or view.phase != "rack":
		return   # 引导牌摆在场景区下沿，这时不写剩余金币那行；白天各页挪到顶栏金币底下（第六轮试玩二 8），只有傍晚还写整句
	# 15：「剩余 10 金币：开局增加 40 重量」，界面用骨架的数自己写，不再照抄旧句子。
	var pressure: Variant = top.get("money_pressure",body.get("money_pressure"))
	if pressure == null:
		return   # 骨架每页都给数（RunLive.money_pressure）；万一没给，整行不写，不写「一些」
	var line: String = "Coins left: %d. Start with +%d weight." % [int(top.money),int(pressure)]
	# 16：不能点的字不画成牌子，直接写字；前面一枚小水滴币（统筹 12-28）
	UI.at(self,"coin-small",Vector2(r.position.x+13,r.get_center().y))
	words(r.grow_individual(-34,-2,-2,-2),line,24,PLUM,false,0)

func full_panel() -> bool:
	return overlay in ["terms","shelf","swap","unflaw","scrap","service","nest","merge","replace","tonight"]

func paint_shelf() -> void:
	rack.paint(self,can("sell"))
	if pending != "" and pair.size() == 2 and held.is_empty():
		pending_buttons()

## 整理架子（事件里点「看架子」、路口拿起一件时）：跟商店、战前一样分区——左边场景区写怎么整理，
## 右边说明栏是统一的物品卡，下面是我的区；按钮由各页自己放在右下（拿着物品时换成出售、放回去）。
func organize() -> void:
	header()
	side_panel()
	mine_edge()
	words(Rect2(24,96,1232,80),"Sort shelf",52,INK,true)
	var tip: String = "Click an item, then a spot. Or drag it there.\nHover to see what it does."
	if not held.is_empty():
		tip = "Pick a lit spot or drag it there. Use Put back to cancel."
	elif rack.owners.is_empty():
		tip = "Shelf empty."
	words(Rect2(24,190,1232,150),tip,32,PLUM,false,0,3)
	money_hint(L.MONEY)
	paint_shelf()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and peek != null:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			if peek.turn(-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1):
				accept_event()
				return
	super._gui_input(event)

func key(code: Key) -> bool:
	if code in [KEY_I,KEY_BRACKETLEFT,KEY_BRACKETRIGHT] and peek != null:
		return peek.turn(-1 if code == KEY_BRACKETLEFT else 1)
	if code == KEY_TAB:
		if overlay == "tonight":
			back()
		elif overlay == "" and not zone("tonight").is_empty():
			open_panel("tonight")
		return true
	return super.key(code)

func activate(z: Dictionary) -> void:
	match z.id:
		"tonight":
			open_panel("tonight")
		"merge","nest":
			# 确认钮是上一帧画的：同一帧里先按了取消（配对已清掉）、又点到它，不能拿空的配对去取（深查猴子撞出来的，弹出错面板）
			if pair.size() == 2:
				send(pair_action())
		"change_prev","change_next":
			changes.turn(-1 if z.id == "change_prev" else 1)
		"exchange":
			if pair.size() == 2:
				send({"do":"move","uid":int(pair[0].uid),"cell":int(pair[1].cell)})
		_:
			if z.id.begins_with("dent"):
				var dent: String = z.action.dent
				if marks.has(dent):
					marks.erase(dent)
				elif marks.size() < 3:
					marks.append(dent)
				else:
					show_error("Keep up to 3 perks.")
			elif z.action.has("cell") or z.action.has("bag"):
				if can("move") or can("bag"):   # 第五轮 13：这一步本来就不能挪（挑委托容器、铺木板）时不出这句
					show_error("Pick an item first.")
			elif not z.card.is_empty() and z.action.is_empty():
				last_read = z.card
				if peek != null:
					peek.turn(1)
			else:
				super.activate(z)

func drop(z: Dictionary) -> void:
	if z.get("id","") == "put_back":
		back()
		return
	var card: Dictionary = held.card
	var uid: int = int(card.uid)
	var id: String = z.get("id","")
	var action: Dictionary = z.get("action",{})
	if id == "" or id == held.id:
		held = {}
	elif id == "sell":
		send({"do":"sell","uid":uid})
	elif id == "take_out":
		send({"do":"take_out","uid":uid})
	elif action.has("bag"):
		if int(card.cell) == 0:
			held = {}
		elif can("bag"):
			send({"do":"bag","uid":uid})
		else:
			put_back("Can't put it away now.")
	elif action.has("cell"):
		var spot: Dictionary = rack.place(card,int(action.cell))
		if not can("move"):
			put_back("Can't move items now.")
		elif spot.why != "":
			put_back(spot.why)
		else:
			send(spot.action)
	elif id.begins_with("own"):
		compare(card,z.card)
	else:
		put_back("Pick a lit spot.")

## 14 第 21 条：放不成就自动放回原处，再说为什么，手上不留东西。
func put_back(why: String) -> void:
	held = {}
	pressed = {}
	dragged = false
	show_error(why)

func compare(card: Dictionary, other: Dictionary) -> void:
	# 14 第 1 条：还没开的（top.opens）拖过去当场说第几天开，不装也不挪。
	var opens: Dictionary = top.get("opens",{}) if top.get("opens") is Dictionary else {}
	if not can("merge") and opens.has("merge") and str(card.get("id","")) == str(other.get("id","")) \
			and int(card.get("tier",0)) == int(other.get("tier",0)):
		put_back("Merge: "+str(opens.merge))
		return
	if not can("nest") and opens.has("nest") and int(card.get("cells",1)) < int(other.get("cells",1)):
		put_back("Inside: "+str(opens.nest))
		return
	var plan: Dictionary = drop_plan(card,other)
	var merge: bool = plan.kind == "merge"
	if not plan.kind in ["merge","nest"]:
		if plan.action.is_empty():
			put_back(str(plan.why))
		else:
			_say_next = rack.not_merged(self,card,other)
			if str(plan.get("note","")) != "":
				_say_next = str(plan.note)
			send(plan.action)
		return
	pair = [card,other]
	marks = rack.merge_action(card,other).dents
	pending = "merge" if merge else "nest"
	# 一样的两件直接合：右侧悬停时的「现在／之后」已经看过了；只有会丢配件、强化、里面的物品（lose）才问
	if merge:
		var answer: Dictionary = changes.request(pair_action()) if changes.query.is_valid() else {}
		if not answer.is_empty() and answer.get("ok",true) and not answer.get("lose",false):
			send(pair_action())
			return
	held = {}
	pressed = {}
	dragged = false
	queue_redraw()

## 拖一件到另一件上松手会怎样（松手前画在目标上，松手时照它做；第六轮试玩一 8、二 7）：
## merge 合成升级；nest 放得进去（再问一下放进去还是互换）；move 换位置（架上挪、背包和架上对调）；none 做不成，why 写原因。
func drop_plan(card: Dictionary, other: Dictionary) -> Dictionary:
	if can("merge") and rack.twin(card,other):
		return {"kind":"merge","action":rack.merge_action(card,other),"why":""}
	# 第五轮 3：放得进去（骨架预览说成）才问「放进去」；放不进去就直接换位置，两个方向一个样
	var nest_why: String = ""   # 第五轮 14：放不进去的真原因（里面已经装了东西、太大……），挪也挪不成时说它
	if can("nest"):
		var belly: Variant = other.get("belly")
		if belly is Dictionary and str(belly.get("name","")) != "":
			nest_why = "%s already holds %s" % [other.name,belly.name]
		else:
			var nest_try := {"do":"nest","uid":int(card.uid),"into":int(other.uid)}
			var answer: Dictionary = changes.request(nest_try) if changes.query.is_valid() else {"ok":int(card.get("cells",1)) < int(other.get("cells",1))}
			if answer.is_empty() or bool(answer.get("ok",true)):
				return {"kind":"nest","action":nest_try,"why":""}
			nest_why = str(answer.get("error",""))
	if not can("move"):
		return {"kind":"none","action":{},"why":nest_why if nest_why != "" else "Here: "+str(other.name)}
	# 第七轮试玩二（0813–0818、0903–0910）：小件拖到大件上放不进去、换了位置，要说为什么（两件一样大的正常换位不说）
	var note: String = ""
	if nest_why != "" and int(card.get("cells",1)) < int(other.get("cells",1)):
		# 骨架的原因带书名号、说法长（「「漏气皮球」装过配件，放不进别的物品里」），提示条里收成一句
		note = nest_why.strip_edges().trim_suffix(".").replace("\"","").replace("\"","").replace("Too big to fit inside.","No room inside.")+" Swap only."
	if (int(card.cell) == 0) != (int(other.cell) == 0):
		var swap: Dictionary = rack.swap_with(card,other)
		if not swap.action.is_empty():
			return {"kind":"move","action":swap.action,"why":"","note":note}
		return {"kind":"none","action":{},"why":str(swap.why)}
	if int(other.cell) > 0:
		var spot: Dictionary = rack.place(card,int(other.cell))
		if spot.why == "":
			return {"kind":"move","action":spot.action,"why":"","note":note}
		return {"kind":"none","action":{},"why":nest_why if nest_why != "" and int(card.get("cells",1)) <= int(other.get("cells",1)) else str(spot.why)}
	return {"kind":"none","action":{},"why":nest_why if nest_why != "" else "Both are in the bag."}

func guide_busy() -> bool:
	return pending != ""

func send(action: Dictionary) -> void:
	pending = ""
	super.send(action)

func back() -> void:
	if pending != "" and held.is_empty():
		pending = ""
		pair.clear()
		queue_redraw()
		return
	super.back()

## 右侧在问的时候：按钮换成「放进去／合成升级」「互换位置」「取消」，提示写在场景区最下一行。
func pending_buttons() -> void:
	var top_y: float = L.SECOND[2].position.y-8
	clear_area(Rect2(L.SIDE.position.x+2,top_y,L.SIDE.size.x+margin.x,L.MINE_Y-top_y),PAPER.lerp(INK,0.06))
	var action: Dictionary = pair_action()
	var answer: Dictionary = changes.request(action) if changes.query.is_valid() else {}
	var why: String = "" if answer.get("ok",true) else str(answer.get("error",""))
	if not answer.is_empty():
		changes.select(answer,Live.recipient(answer,pair[0],pair[1]) if pending == "merge" else pair[1],action)
	var label: String = "Merge" if pending == "merge" else "Put inside"
	if why == "":
		primary_button(pending,label,action)
	else:
		# 17：做不成时按钮只写「合成升级」，原因写在右侧卡的最下面（按钮上方），不往按钮里塞长句
		slab(L.PRIMARY,IDLE_FILL,-3)
		words(L.PRIMARY.grow(-7),label,40,IDLE_INK,true,1)
		target(pending,L.PRIMARY,action,why)
	var row: Array = []
	if can("move") and int(pair[1].cell) > 0:
		row.append(["exchange","Swap"])
	if changes.shown.size() > 1:   # 不止一件跟着变：一件一件翻着看
		row.append(["change_next","Next %d/%d" % [changes.page+1,changes.shown.size()]])
	row.append(["back","Cancel"])
	for i: int in row.size():
		row_button(i,row.size(),row[i][0],row[i][1],{})
	var note: String = "Put %s in %s" % [pair[0].name,pair[1].name]
	if pending == "merge":
		note = "Merge %s and %s" % [pair[0].name,pair[1].name]
		if answer.get("lose",false):
			# 审查四 14：照骨架算的那句写（「合成以后会丢掉：……」），不再一律说会丢配件、强化或里面的物品
			var lose: String = str(answer.get("lose_text",""))
			note += "."+lose if lose != "" else ". Some items will be lost."
	if not answer.get("drops",[]).is_empty():
		note += " Replace "+", ".join(answer.drops)
	# 17：路口的去处卡一直伸到我的区上沿，这一行会盖住卡上的「需要」；路口上只在合成会丢东西时写
	if view.phase == "map" and not answer.get("lose",false):
		return
	clear_area(L.MONEY.grow(2),PAPER)
	words(L.MONEY.grow_individual(-12,0,-12,0),note,26,INK,false,0)

func paint_overlay() -> void:
	match overlay:
		"tonight":
			preview(body.get("foe",top.get("tonight",{})))
		_:
			super.paint_overlay()

## 17：「看今晚的对手」不再整屏弹窗，照战前页的分区画：左边场景区是对手、它的招和整排架子，
## 右边说明栏停在对方物品上看卡，主按钮回到本页；下面照旧是我的区。
func preview(foe: Dictionary) -> void:
	header()
	side_panel()
	var name_text: String = str(foe.get("name",""))
	if name_text != "":
		standing(str(foe.get("who",name_text)),149,293,180,mood(foe))
	name_with_role(Rect2(272,96,990,70),name_text if name_text != "" else "Tonight's rival is still hidden.",42,INK)
	var trick: String = str(foe.get("trick",""))
	var hint: String = str(foe.get("hint",""))
	if RunWords.FAM_NAMES.has(hint):
		hint = "Likes %s items." % Copy.family_name(hint)
	var desc: String = ("Trick: "+trick) if trick != "" else (str(foe.get("line","")) if str(foe.get("line","")) != "" else hint)
	words(Rect2(276,166,986,124),desc,32 if trick != "" else 28,INK if trick != "" else PLUM,trick != "",0,3)
	var cards: Variant = foe.get("shelf",[])
	if cards is Dictionary:
		cards = cards.get("items",[])
	if cards.is_empty():
		words(Rect2(16,380,1248,120),"Can't see the shelf yet.",40,PLUM,true,1)
	else:
		row(Live.row(cards,foe.get("live",[]),foe.get("arms",rack.arms)),Rect2(16,330,1248,300))
	var r: Rect2 = L.READ
	words(Rect2(r.position.x,r.position.y,r.size.x,50),"Hover over their items for details.",28,INK,true)
	primary_button("back","Back to "+{"map":"Crossroads","shop":"Shop","wild":"here"}.get(str(view.phase),"this page"),{})
	paint_shelf()

func row(cards: Array, area: Rect2, prefix: String = "foe") -> void:
	UI.draw(self,"rack-rail",Rect2(area.position+Vector2(0,-3),Vector2(area.size.x,28)))   # 横杆零件（统筹 12-28）
	# 样例中的小板偶尔给两件重叠的占格。按既有顺序展开展示，保留卡片原格号。
	var total: int = 0
	var starts: Array[int] = []
	for c: Dictionary in cards:
		starts.append(maxi(total,int(c.cell)-1))
		total = starts.back()+int(c.cells)
	if total == 0:
		return
	var pitch: float = minf(area.size.x/total,174.0)
	var start: float = area.get_center().x-pitch*total/2
	var boxes: Array[Rect2] = []
	for i: int in cards.size():
		boxes.append(Rect2(start+starts[i]*pitch,area.position.y+24,cards[i].cells*pitch,area.size.y-24))
	var labels: Array[Rect2] = []
	if prefix == "foe" and view.phase != "seen":
		labels = item_labels(cards,boxes)
	for i: int in cards.size():
		var c: Dictionary = cards[i]
		var rect := boxes[i]
		var art: Rect2 = rect
		if not labels.is_empty():
			art.size.y = named_item(c,labels[i]).size.y
		item(c,art.grow(-6),false,area.position.y+17)
		target(prefix+str(i),rect,{},"",foe_card(c) if view.phase != "seen" else c)

## 第五轮 2：对手架子上的卡交给说明栏时带上 foe_view，卡上「对方」「我方」统一换成「你」「它」（Copy.pov_text）。
## 第六轮试玩二 10：卡上「每有 1 金币……」说的是对手自己的钱，带上它现在有多少（今晚的对手才有这个数）。
func foe_card(c: Dictionary) -> Dictionary:
	var d: Dictionary = c.duplicate()
	d["foe_view"] = true
	var tonight: Dictionary = top.get("tonight",{}) if top.get("tonight") is Dictionary else {}
	if view.phase != "wild" and tonight.has("money"):
		d["foe_money"] = int(tonight.money)
	return d

## 相邻的标签共用格间空白，按最长单词分配；物品和点击区仍对准原格。
func item_labels(cards: Array, boxes: Array[Rect2]) -> Array[Rect2]:
	var widths: Array[float] = []
	for c: Dictionary in cards:
		var need := 0.0
		for token: String in str(c.name).split(" "):
			need = maxf(need,width(_cut,token,30 if large else 24))
		widths.append(need+5)
	var labels: Array[Rect2] = []
	for i: int in boxes.size():
		var box := boxes[i]
		var left: float = box.position.x if i == 0 else maxf(box.position.x-maxf(0,widths[i]-box.size.x),labels.back().end.x+5)
		var right := box.end.x
		if i+1 < boxes.size():
			right = minf(right,boxes[i+1].end.x-widths[i+1])
		if left < box.position.x and right-box.position.x >= widths[i]:
			left = box.position.x
		right = maxf(right,left+widths[i])
		labels.append(Rect2(left,box.position.y,right-left-5,box.size.y))
	return labels

func named_item(card: Dictionary, rect: Rect2) -> Rect2:
	var label: String = card.name
	var two: bool = width(_cut,label,30 if large else 24) > rect.size.x
	var h: float = (76 if large else 61) if two else (45 if large else 41)
	var box := Rect2(rect.position.x,rect.end.y-h,rect.size.x,h)
	words(box,label,27,INK,true,1,2 if two else 1)
	return Rect2(rect.position,Vector2(rect.size.x,rect.size.y-h))

func hover_action(z: Dictionary, card: Dictionary) -> Dictionary:
	var id: String = z.get("id","")
	var dest: Dictionary = z.get("action",{})
	if (id.begins_with("good") or id == "buy") and held.is_empty():
		return dest
	if held.is_empty() or card.is_empty() or id == held.id:
		return {}
	if held.id.begins_with("good"):
		if dest.has("cell") and rack.why_at(card,rack.fit_at(card,int(dest.cell))) != "":
			return {}
		return held.action if dest.has("cell") or dest.has("bag") or id == "buy" else {}
	if id in ["sell","take_out"]:
		return {"do":id,"uid":int(card.uid)}
	if dest.has("cell") and can("move"):
		return rack.place(card,int(dest.cell)).action
	if dest.has("bag") and int(card.cell) != 0 and can("bag"):
		return {"do":"bag","uid":int(card.uid)}
	if not id.begins_with("own"):
		return {}
	var other: Dictionary = z.card
	var opens: Dictionary = top.get("opens",{}) if top.get("opens") is Dictionary else {}
	if (not can("nest") and opens.has("nest") and int(card.get("cells",1)) < int(other.get("cells",1))) \
			or (not can("merge") and opens.has("merge") and str(card.get("id","")) == str(other.get("id","")) and int(card.get("tier",0)) == int(other.get("tier",0))):
		return {}   # 没开的不预览挪动；放下时说第几天开
	return drop_plan(card,other).action

## 读条只占各页划出的空地。货价、按钮、两方架子的热区从不被它代替。
func reading_area() -> Rect2:
	if overlay == "tonight":
		return side_read_rect()
	if overlay == "shelf" or (view.phase == "map" and not held.is_empty()):
		return side_read_rect()
	if overlay != "":
		return Rect2()
	match view.phase:
		"shop","map":
			return side_read_rect()
		"rack":
			return side_read_rect()   # 第八晚也跟前七晚同一个版式（统筹 12-27）
		"wild":
			return side_read_rect()
		"plank","pick":
			if view.phase == "pick" and body.get("kind","") == "dent":
				return Rect2(52,635,1800,104)
			return Rect2(47,600,1824,88 if guiding() else (116 if not held.is_empty() else 174))   # 上面三选一的说明会长到四行
		"seen":
			return Rect2(455,671,1407,236)
	return Rect2()

func default_reading() -> Dictionary:
	if overlay == "shelf" and not rack.owners.is_empty():
		return rack.owners[0]
	return {}

func hover_changes(z: Dictionary) -> void:
	if peek != null:
		peek.hide()
	var area: Rect2 = reading_area()
	if not area.has_area():
		last_read = {}
		return
	if pending != "" and pair.size() == 2 and held.is_empty() and changes.query.is_valid():
		var host: Dictionary = pair[1] if pending == "nest" else pair[0]
		show_changes(pair_action(),host if pending == "nest" else pair[0],false)
		if peek != null and peek.visible:
			return
	var card: Dictionary = held.get("card",z.get("card",{}))
	var action: Dictionary = hover_action(z,card) if changes.query.is_valid() and not z.is_empty() else {}
	if not action.is_empty():
		if action["do"] == "buy":
			card = body.goods[int(action.i)].card
		elif action["do"] == "nest":
			card = z.card
		show_changes(action,card,false)
		if peek != null and peek.visible:
			last_read = {}
			return
	if not card.is_empty():
		last_read = card
	elif z.is_empty() and area.has_point(pointer) and not keyboard:
		card = last_read
	else:
		last_read = {}
	if card.is_empty():
		card = default_reading()
	if not card.is_empty():
		ensure_panel()
		peek.present(margin,large,area,[card])

func ensure_panel() -> void:
	if peek == null:
		peek = Peek.new()
		add_child(peek)

func show_changes(action: Dictionary, card: Dictionary, small: bool) -> void:
	var result: Dictionary = changes.request(action)
	if result.is_empty():
		return
	if action["do"] == "merge":
		card = Live.recipient(result,card,zone(focus_id).card)
	changes.select(result,card,action)
	var pair_view: Array[Dictionary] = changes.cards_for(card,rack.owners,rack.shelf.get("planks",[]))
	var dest: Dictionary = zone(focus_id).get("action",{})
	var target_cell: int = 0 if dest.has("bag") else int(dest.get("cell",-1))
	var text: Array[String] = changes.captions(action,card,top.money,result.get("money",top.money),target_cell)
	var hint: String = changes.resolve(action,card,pair_view)
	ensure_panel()
	var area: Rect2 = Rect2(117,703,1685,167) if small else reading_area()
	# 主人 12-27：普通买、挪、收、卖只看这一件的卡，不摆「现在/之后」；只有等级变了（合成）才两张对照。
	var tier_up: bool = not pair_view[0].is_empty() and not pair_view[1].is_empty() \
		and int(pair_view[0].get("tier",0)) != int(pair_view[1].get("tier",0))
	if action["do"] in ["buy","move","bag","sell"] and not tier_up and area.size.x < 900:
		peek.present(margin,large,area,[card],text)
		return
	peek.present(margin,large,area,pair_view,text,changes.error,hint)

func pair_action() -> Dictionary:
	if overlay == "merge" or pending == "merge":
		return {"do":"merge","a":int(pair[0].uid),"b":int(pair[1].uid),"dents":marks.duplicate()}
	return {"do":"nest","uid":int(pair[0].uid),"into":int(pair[1].uid)}

func paint_front() -> void:
	super.paint_front()
	# 右侧是物品卡时，提示条（「去试试」、放不成的原因）写在场景区最下面，不盖物品卡（主人 12-27）
	var area: Rect2 = reading_area()
	# 第五轮 13：提示条有固定的空位，不盖说明：说明在右侧时放场景区最下一行；说明在场景区下面时放到说明的上面
	front.notice_area = Rect2(L.MONEY.position.x,L.MINE_Y-96,L.MONEY.size.x,90) if area.position.x >= L.SIDE.position.x or not area.has_area() \
		else Rect2(area.position.x,maxf(100,area.position.y-84),area.size.x,78)
	if view.phase in ["map","event"] and overlay == "":
		front.notice_area.position.y = 96   # 路口的牌子、事件的选项都在下半边：提示条放到上面，只盖图不盖字（第八轮试玩）
	if held.is_empty():
		rack.clear_placement()
	var z: Dictionary = zone(focus_id)
	hover_changes(z)
	if peek != null:
		peek.hot_tag = focus_id.trim_prefix("tag_") if focus_id.begins_with("tag_") else ""
	if not held.is_empty():
		var p: Vector2 = drift if not keyboard and motion == 2 else carry_target()
		var h: float = 140+sin(pulse*PI)*18
		var grip: float = h*HOLD_AT
		var r := Rect2(p-Vector2(86,grip),Vector2(172,h))
		var figure: Control = common.place(held.card,r,layer)
		if figure != null:
			figure.pivot_offset = Vector2(86,grip)
			figure.rotation = 0 if keyboard else tilt
		else:
			item(held.card,r)
		drop_badge(z)

## 拿起来的那件捏在哪（0 是顶、1 是底）：捏得太低，从背包拿起时整件浮上去，压住「背包 1 / 5」（第八轮两位都提到）。
const HOLD_AT := 0.6

## 拖着的那件停在另一件上：目标上方一块牌子，图标加字写松手会怎样（合成升级、放进去、换位置，做不成写原因）。
const DROP_WORDS := {"merge":["Merge","Drop to merge"],"nest":["Put inside","Drop inside"],"move":["Swap","Drop to swap"]}
func drop_badge(z: Dictionary) -> void:
	if z.is_empty() or not str(z.get("id","")).begins_with("own") or z.id == held.id or held.id.begins_with("good"):
		return
	var other: Dictionary = z.get("card",{})
	if other.is_empty():
		return
	var plan: Dictionary = drop_plan(held.card,other)
	var row: Array = DROP_WORDS.get(plan.kind,["",str(plan.why)])
	if str(plan.get("note","")) != "":
		row = ["Swap",str(plan.note)]   # 拖着悬停时就说放不进去的原因
	if str(row[1]) == "":
		return
	var r: Rect2 = z.rect
	var w: float = clampf(width(_body,str(row[1]),roundi(26*(1.25 if large else 1.0)))+(70 if row[0] != "" else 24),200,760)
	var box := Rect2(clampf(r.get_center().x-w*0.5,8,1912-w),maxf(90,r.position.y-62),w,56)
	slab(box,INK if plan.kind != "none" else PLUM,-2)
	var tx: float = box.position.x+12
	if row[0] != "":
		mark("words",row[0],Rect2(tx,box.position.y+6,44,44),true)
		tx += 54
	words(Rect2(tx,box.position.y,box.end.x-tx-8,box.size.y),str(row[1]),26,PAPER,true,0)

## 说明栏里的图标（强化、缺陷、配件）也能悬停看名字和效果。
func more_tips() -> Array[Dictionary]:
	return peek.tips if peek != null and peek.visible else ([] as Array[Dictionary])

## 说明栏底下的词脚注能点：点一下打开词表，直接到那一条（14 第 8 条）。
func hit(pos: Vector2) -> Dictionary:
	if overlay == "" and peek != null and peek.visible:
		for note: Dictionary in peek.note_boxes:
			if note.rect.has_point(pos):
				return {"id":"note_"+str(note.key),"rect":note.rect,"action":{},"why":"","card":{},"lift":false}
		# 卡头本事小标签：悬停出名词解释，点一下到词表那一条
		for tag: Dictionary in peek.tag_boxes:
			if tag.rect.has_point(pos):
				return {"id":"tag_"+str(tag.key),"rect":tag.rect,"action":{},"why":"","card":{},"lift":false}
	return super.hit(pos)

func trigger(id: String) -> void:
	if id.begins_with("note_") or id.begins_with("tag_"):
		open_terms(id.trim_prefix("note_").trim_prefix("tag_"))
		queue_redraw()
		return
	super.trigger(id)

## 右侧物品卡占满从信息栏下到本页按钮上的整块（按钮多少不一，看这一帧右侧最上面那个按钮）。
func side_read_rect() -> Rect2:
	var top_button: float = L.PRIMARY.position.y
	for z: Dictionary in zones:
		var r: Rect2 = z.rect
		if r.position.x >= L.SIDE.position.x and r.position.y > 300 and r.position.y < top_button:
			top_button = r.position.y
	return Rect2(L.SIDE.position.x+10,L.SIDE.position.y+8,L.SIDE.size.x-20,top_button-L.SIDE.position.y-20)
