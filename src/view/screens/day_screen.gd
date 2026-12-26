extends "res://src/view/screens/screen.gd"
const Shelf := preload("res://src/view/screens/shelf.gd")
const L := preload("res://src/view/screens/layout16.gd")
const Copy := preload("res://src/view/common/card_copy.gd")

const Live := preload("res://src/view/screens/live_cards.gd")
const Peek := preload("res://src/view/screens/peek.gd")
var peek: Peek
var changes := Live.new()
var preview_action: Callable
var rack := Shelf.new()
var world := preload("res://src/view/screens/scenery.gd").new()
var pair: Array[Dictionary] = []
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
	# 15：「剩余 10 金币：开局增加 40 重量」，界面用骨架的数自己写，不再照抄旧句子。
	var pressure: Variant = top.get("money_pressure",body.get("money_pressure"))
	var line: String = "剩余 %d 金币：开局增加 %s 重量" % [int(top.money),str(int(pressure)) if pressure != null else "一些"]
	# 16：不能点的字不画成牌子，直接写字。
	words(r.grow(-2),line,24,PLUM,false,0)

func full_panel() -> bool:
	return overlay in ["terms","shelf","swap","unflaw","scrap","service","nest","merge","replace"]

## 16：信息栏（墨色整条、白字、只能看）加系统区（浅一档、细线小键）。desk 参数留着兼容旧调用。
func header(_desk: bool = true) -> void:
	var info: Rect2 = L.INFO
	draw_rect(Rect2(-margin.x,-margin.y,info.end.x+margin.x,info.size.y+margin.y),INK)
	var x: float = 28
	words(Rect2(x,4,190,76),"第 %d 天" % int(top.day),38,PAPER,true)
	x += 196
	var step: String = "傍晚" if view.phase == "rack" else "第 %d / %d 步" % [int(top.get("step",1)),int(top.get("steps",3))]
	words(Rect2(x,4,170,76),step,26,PAPER)
	x += 176
	words(Rect2(x,4,200,76),"%d 金币" % int(top.money),32,PAPER,true)
	x += 206
	var lost: int = int(top.high)
	var limit: int = int(top.high_max)
	words(Rect2(x,4,190,76),"还能输 %d 次" % maxi(0,limit-lost),26,PAPER)
	for k: int in limit:
		life(Vector2(x+186+44*k,20),k < lost)
	x += 186+44*limit+20
	var tonight: Dictionary = top.get("tonight",{})
	var who: String = str(tonight.get("name",""))
	words(Rect2(x,4,info.end.x-x-12,76),"今晚的对手：" + (with_role(who) if who != "" else "还看不清"),26,PAPER,false,0,2)
	system_keys()

func system_keys() -> void:
	var area: Rect2 = L.SYS
	draw_rect(Rect2(area.position.x,-margin.y,area.size.x+margin.x,area.size.y+margin.y),INK.lerp(PAPER,0.22))
	var w: float = area.size.x/L.SYS_KEYS.size()
	for k: int in L.SYS_KEYS.size():
		var id: String = L.SYS_KEYS[k][0]
		var r := Rect2(area.position.x+w*k+10,12,w-20,60)
		if k > 0:
			draw_line(Vector2(area.position.x+w*k,14),Vector2(area.position.x+w*k,70),PAPER,2)
		sys_key(id,r,L.SYS_KEYS[k][1])

## 系统键：细线描边、没有实心底、字小。
func sys_key(id: String, r: Rect2, label: String) -> void:
	var hot: bool = focus_id == id
	draw_rect(r,PAPER if hot else Color(PAPER,0.7),false,2)
	words(r.grow(-4),label,24,PAPER,false,1)
	var action: Dictionary = {"do":id} if id in ["seen","settings","pause"] else {}
	target(id,r,action)

## 场景区右边三分之一：说明栏底板。
func side_panel() -> void:
	draw_rect(Rect2(L.SIDE.position.x,L.SIDE.position.y,L.SIDE.size.x+margin.x,L.SIDE.size.y),PAPER.lerp(INK,0.06))
	draw_line(Vector2(L.SIDE.position.x,L.SIDE.position.y),Vector2(L.SIDE.position.x,L.SIDE.end.y),INK,4)

## 主按钮（橙色实心，每屏一个）和次按钮（墨色实心，在主按钮上面）。
func primary_button(id: String, label: String, action: Dictionary, why: String = "") -> void:
	button(id,L.PRIMARY,label,action,true,why,40)

func second_button(slot: int, id: String, label: String, action: Dictionary, why: String = "") -> void:
	button(id,L.SECOND[slot],label,action,false,why,30)

## 我的区上沿：整条换底色加一道墨线。
func mine_edge() -> void:
	draw_line(Vector2(-margin.x,L.MINE_Y),Vector2(1920+margin.x,L.MINE_Y),INK,6)

func life(at: Vector2, lost: bool) -> void:
	if lost:
		shape([0,48,6,12,14,5,36,4,42,12,47,47],PAPER,at)
		shape([8,47,12,17,18,11,33,11,37,17,40,48],PLUM,at)
		shape([-3,44,51,41,49,51,-3,53],PAPER,at)
		shape([5,3,12,1,45,41,37,44],INK,at)
	else:
		shape([1,5,48,3,43,44,36,50,13,51,6,43],PAPER,at)
		shape([7,13,41,12,37,39,32,43,15,43,12,40],INK,at)
		shape([10,23,41,19,37,39,33,43,14,43,12,39],WATER,at)
		shape([-2,1,51,-1,51,9,-1,10],PAPER,at)
		shape([15,26,33,22,21,28],PAPER,at)

func paint_shelf() -> void:
	rack.paint(self,can("sell"))

func organize() -> void:
	header()
	words(Rect2(59,112,830,110),"整理架子",57,INK,true)
	money_hint(Rect2(1206,128,650,75))
	var card: Dictionary = held.get("card",zone(focus_id).get("card",{}))
	if card.is_empty() and not rack.owners.is_empty():
		card = rack.owners[0]
	if not card.is_empty():
		var tip: String = "亮起来的地方\n能挂这件" if not held.is_empty() else "拿起一件\n再点挂的位置"
		words(Rect2(1485,310,357,218),tip,34,PLUM,false,1,2)
	else:
		words(Rect2(215,266,1490,117),"架子还是空的。",43,PLUM,false,1)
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
			send(pair_action())
		"change_prev","change_next":
			changes.turn(-1 if z.id == "change_prev" else 1)
		"exchange":
			send({"do":"move","uid":int(pair[0].uid),"cell":int(pair[1].cell)})
		_:
			if z.id.begins_with("dent"):
				var dent: String = z.action.dent
				if marks.has(dent):
					marks.erase(dent)
				elif marks.size() < 3:
					marks.append(dent)
				else:
					show_error("只能留三道强化")
			elif z.action.has("cell") or z.action.has("bag"):
				show_error("先拿起一件")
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
			put_back("现在不能收进背囊")
	elif action.has("cell"):
		var spot: Dictionary = rack.place(card,int(action.cell))
		if not can("move"):
			put_back("现在不能挪架子")
		elif spot.why != "":
			put_back(spot.why)
		else:
			send(spot.action)
	elif id.begins_with("own"):
		compare(card,z.card)
	else:
		put_back("放到亮着的位置")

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
		put_back("合成升级"+str(opens.merge))
		return
	if not can("nest") and opens.has("nest") and int(card.get("cells",1)) < int(other.get("cells",1)):
		put_back("里面"+str(opens.nest))
		return
	var merge: bool = can("merge") and rack.twin(card,other)
	if not merge and (not can("nest") or other.get("belly") != null):
		if can("move") and int(other.cell) > 0:
			var spot: Dictionary = rack.place(card,int(other.cell))
			if spot.why != "":
				put_back(spot.why)
			else:
				send(spot.action)
		else:
			put_back("里面占着" if can("nest") else "这里挂了"+str(other.name))
		return
	pair = [card,other]
	marks = rack.merge_action(card,other).dents
	open_panel("merge" if merge else "nest")

func paint_overlay() -> void:
	match overlay:
		"tonight":
			preview(body.get("foe",top.get("tonight",{})))
		"merge","nest":
			compare_panel()
		_:
			super.paint_overlay()

func preview(foe: Dictionary) -> void:
	slab(Rect2(168,116,1590,906),PAPER,-9)
	var name_text: String = str(foe.get("name",""))
	if name_text != "":
		standing(str(foe.get("who",name_text)),1517,372,165,mood(foe))
	words(Rect2(240,225,1121,96),"今晚  "+name_text,56,INK,true)
	var trick: String = foe.get("trick","")
	var desc: String = str(foe.get("origin",foe.get("kind","")))+"  "+str(foe.get("hint",""))
	words(Rect2(240,321,1137,98),trick if trick != "" else desc,32,PLUM,false,0,3)
	var cards: Variant = foe.get("shelf",[])
	if cards is Dictionary:
		cards = cards.get("items",[])
	if cards.is_empty():
		words(Rect2(265,435,1360,185),"架子还看不清",42,PLUM,true,1)
	else:
		row(Live.row(cards,foe.get("live",[]),foe.get("arms",rack.arms)),Rect2(322,423,1276,242))
	button("back",Rect2(774,911,371,88),"回去",{},true)

func row(cards: Array, area: Rect2, prefix: String = "foe") -> void:
	beam(Rect2(area.position,Vector2(area.size.x,22)))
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
	for i: int in cards.size():
		var c: Dictionary = cards[i]
		var rect := Rect2(start+starts[i]*pitch,area.position.y+24,c.cells*pitch,area.size.y-24)
		var art: Rect2 = rect
		if prefix == "foe" and view.phase != "seen":
			art = named_item(c,rect)
		item(c,art.grow(-6),false,area.position.y+17)
		target(prefix+str(i),rect,{},"",c)

func named_item(card: Dictionary, rect: Rect2) -> Rect2:
	var label: String = card.name
	var two: bool = width(_cut,label,30 if large else 24) > rect.size.x-16
	var h: float = (76 if large else 61) if two else (45 if large else 41)
	if two:
		var split: int = ceili(label.length()*0.5)
		label = label.left(split)+"\n"+label.substr(split)
	var box := Rect2(rect.position.x+8,rect.end.y-h,rect.size.x-16,h)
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
		if dest.has("cell") and rack.why_at(card,dest.cell) != "":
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
	if can("merge") and rack.twin(card,other):
		return rack.merge_action(card,other)
	if can("nest") and other.get("belly") == null:
		return {"do":"nest","uid":int(card.uid),"into":int(other.uid)}
	if can("move") and int(other.cell) > 0:
		return rack.place(card,int(other.cell)).action
	return {}

## 读条只占各页划出的空地。货价、按钮、两方架子的热区从不被它代替。
func reading_area() -> Rect2:
	if overlay == "tonight":
		return Rect2(210,679,1500,213)
	if overlay == "shelf" or (view.phase == "map" and not held.is_empty()):
		return Rect2(41,310,1398,369)
	if overlay != "":
		return Rect2()
	match view.phase:
		"shop","map":
			return L.READ
		"rack":
			if int(top.day) == 8:
				return Rect2(17,112,675,523)
			return L.READ
		"wild":
			return Rect2(42,215,1055 if body.options.size() == 1 else 1824,199)
		"plank","pick":
			if view.phase == "pick" and body.get("kind","") == "dent":
				return Rect2(52,635,1800,104)
			return Rect2(47,523,1824,125 if guiding() else (153 if not held.is_empty() else 211))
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
	peek.present(margin,large,area,pair_view,text,changes.error,hint)

func pair_action() -> Dictionary:
	if overlay == "merge":
		return {"do":"merge","a":int(pair[0].uid),"b":int(pair[1].uid),"dents":marks.duplicate()}
	return {"do":"nest","uid":int(pair[0].uid),"into":int(pair[1].uid)}

func compare_panel() -> void:
	slab(Rect2(55,42,1810,1000),PAPER,-9)
	var merging: bool = overlay == "merge"
	var action: Dictionary = pair_action()
	var verb: String = "合起来" if merging else "套进去"
	var answer: Dictionary = changes.request(action)
	var host: Dictionary = Live.recipient(answer,pair[0],pair[1]) if merging else pair[1]
	var label: String = "把%s套进%s？" % [pair[0].name,pair[1].name]
	if merging:
		var where: String = "第 %d 格" % int(host.cell) if int(host.cell) > 0 else "背囊"
		label = "%s和%s合一档，%s留在%s？" % [pair[0].name,pair[1].name,host.name,where]
	words(Rect2(113,73,1675,96),label,49,INK,true,1)
	changes.select(answer,host,action)
	var why: String = "" if answer.get("ok",true) else str(answer.error)
	if answer.is_empty():
		pair_images()
	else:
		changes.paint(self,host,rack.owners,182)
	var dents: Array = pair[0].get("dents",[])+pair[1].get("dents",[])
	if merging and not dents.is_empty():
		words(Rect2(139,638,1620,65),"留下的强化，至多三道",28,PLUM,false,1)
		for i: int in dents.size():
			var d: Dictionary = dents[i]
			var x: float = 119+282*i
			var r := Rect2(x,713,267,72)
			var id: String = "dent%d" % i
			slab(r,GREEN if marks.has(d.id) else INK,-3)
			mark("dents",d.id,Rect2(x+12,724,48,48),true)
			words(Rect2(x+68,713,190,72),("留 " if marks.has(d.id) else "")+d.name,26,PAPER,true,1)
			target(id,r,{"dent":d.id})
	elif merging and host.get("star") is Dictionary:
		var star: Dictionary = host.star
		var label_text: String = "%s解锁：%s" % [TIERS[int(star.tier)],star.text]
		words(Rect2(181,654,1558,121),label_text,33,PLUM,false,1,3)
	elif not answer.get("drops",[]).is_empty():
		words(Rect2(130,676,1651,94),"换下"+"、".join(answer.drops),31,PLUM,false,1,2)
	if why != "":
		words(Rect2(130,787,1655,79),why,28,PLUM,false,1,2)
	button("back",Rect2(135,874,460,100),"算了",{},why != "")
	if can("move") and int(pair[1].cell) > 0:
		button("exchange",Rect2(736,874,453,100),"互换位置")
	if why == "":
		button(overlay,Rect2(1310,874,471,100),verb,action,true)

func pair_images() -> void:
	for i: int in 2:
		item(pair[i],Rect2(456+602*i,228,405,294))
		words(Rect2(427+602*i,532,461,68),pair[i].name,35,INK,true,1)
	words(Rect2(882,311,156,132),"＋" if overlay == "merge" else "→",88,PLUM,true,1)

func paint_front() -> void:
	super.paint_front()
	front.notice_area = reading_area()
	if held.is_empty():
		rack.clear_placement()
	var z: Dictionary = zone(focus_id)
	hover_changes(z)
	if not held.is_empty():
		var p: Vector2 = drift if not keyboard and motion == 2 else carry_target()
		var h: float = 140+sin(pulse*PI)*18
		var r := Rect2(p-Vector2(86,h*0.85),Vector2(172,h))
		var figure: Control = common.place(held.card,r,layer)
		if figure != null:
			figure.pivot_offset = Vector2(86,h*0.85)
			figure.rotation = 0 if keyboard else tilt
		else:
			item(held.card,r)

## 说明栏底下的词脚注能点：点一下打开词表，直接到那一条（14 第 8 条）。
func hit(pos: Vector2) -> Dictionary:
	if overlay == "" and peek != null and peek.visible:
		for note: Dictionary in peek.note_boxes:
			if note.rect.has_point(pos):
				return {"id":"note_"+str(note.key),"rect":note.rect,"action":{},"why":"","card":{},"lift":false}
	return super.hit(pos)

func trigger(id: String) -> void:
	if id.begins_with("note_"):
		open_terms(id.trim_prefix("note_"))
		queue_redraw()
		return
	super.trigger(id)
