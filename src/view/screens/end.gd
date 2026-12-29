extends "res://src/view/screens/screen.gd"
const Parts := preload("res://src/view/screens/page_parts.gd")

## 结局页标题：先说输赢，再说发生了什么（剧情线 12-28）。
const TITLES := {"先住下":"Lost: Tied to the Yard","动了一下":"Won: It Moved","本户":"Won: Life at the Bottom",
	"今晚我来":"Won: Under the Plank","平":"Won: Lift the Jar","差一粒":"Won: One Grain Short"}
const ENDINGS := {"先住下":"ending_settle","动了一下":"ending_moved","本户":"ending_household",
	"今晚我来":"ending_tonight","平":"ending_flat","差一粒":"ending_flat"}
var world := preload("res://src/view/screens/scenery.gd").new()
const BattleParts := preload("res://src/view/battle/battle_parts.gd")
const BattleFrame := preload("res://src/view/battle/battle_frame.gd")
var selected: int
var progress: float
var swallowing: bool
var cards: Array[Dictionary] = []
var offset: int

func reset_page() -> void:
	selected = 0
	offset = 0
	progress = 0
	swallowing = false
	cards.clear()
	if ENDINGS.has(body.kind):
		world.still(ENDINGS[body.kind])
	# 架上空时骨架从背囊里列；can 里没有 pick 就不让挑，只给「回去」。
	if not can("pick"):
		return
	for choice: Dictionary in body.pick:
		var item_card: Dictionary = choice.get("card",choice)
		for c: Dictionary in view.get("shelf",{}).get("items",[])+view.get("bag",{}).get("items",[]):
			if int(c.get("uid",-1)) == int(choice.get("uid",-2)):
				item_card = c
		cards.append(item_card)


func hover(_z: Dictionary) -> void:
	pass

func back() -> void:
	if not swallowing:
		super.back()

func activate(z: Dictionary) -> void:
	if swallowing:
		return
	if z.id == "flip":
		offset = 0 if offset+PER >= cards.size() else offset+PER
		selected = offset
	elif z.id.begins_with("swallow"):
		selected = int(z.id.trim_prefix("swallow"))
	elif z.id == "eat":
		swallow(z.action)
	else:
		super.activate(z)

## 选中的那件飞进提手嘴里，飞完再结算。
func swallow(action: Dictionary) -> void:
	swallowing = true
	if motion > 0:
		var tween := create_tween()
		tween.tween_method(move_board,0.0,1.0,0.83 if motion == 2 else 0.38)
		await tween.finished
	else:
		move_board(1)
		await get_tree().process_frame
	if swallowing:
		send(action)

func move_board(t: float) -> void:
	progress = t
	queue_redraw()

## 16：信息栏写「结局：……」和这一局的账；左边场景区是结局的画；右边说明栏写结局的话，下面是按钮。
## 要挑一件给提手吃掉时，最下面是我的区（架子上的物品，点一件选中，再点主按钮）；
## 不用挑的时候用不到我的区，画铺满左边，说明栏铺到底，主按钮下面写这一局的账。
func paint() -> void:
	var still: bool = ENDINGS.has(body.kind) and cards.is_empty() and (body.get("choices",[]).is_empty() or not can("choose"))
	if still:
		world.paint(self,margin,1.0)
		ending_motion()
	elif str(body.kind) in ["","<null>"] and PackedArt.exists("res://assets/art/scenes/v3/fengkoujia.png"):
		low_board()
	else:
		if PackedArt.exists("res://assets/art/scenes/v3/fengkoujia.png"):
			# 吞物品那段：天、远景、水用新的最低处整张，板照转（板本身还是程序画的，等板单独出图再换）
			if world.key != "fengkoujia":
				world.still("fengkoujia")
			world.paint(self,margin,1.0,false)
		else:
			sky(0.28,Vector2(640,-16))
			water(PIVOT.y+120)
			if body.kind != "先住下":
				far_board(Vector2(8,271))
		ending_board()
	var title: String = str(TITLES.get(str(body.kind),"Ending: %s" % body.kind)) if str(body.kind) != "" else ("You won Night 8!" if body.get("pick",[]).size() > 0 or body.get("choices",[]).size() > 0 else "Run over")
	Parts.page_bar(self,title,record() if not cards.is_empty() else "",["seen","settings","pause"])
	if cards.is_empty():
		Parts.side_column(self)
	else:
		side_panel()
	var choices: Array = body.get("choices",[]) if can("choose") else []
	var top_button: float = L.PRIMARY.position.y
	var slot: int = 0
	for i: int in choices.size():
		var c: Dictionary = choices[i]
		var action := {"do":"choose","i":int(c.i)}
		if cards.is_empty() and i == 0:
			primary_button("ending%d" % i,choice_text(c),action)
		else:
			second_button(slot,"ending%d" % i,choice_text(c),action)
			top_button = L.SECOND[slot].position.y
			slot += 1
	if not cards.is_empty():
		choose_item()
		var pick_action := {"do":"pick","i":int(body.pick[selected].i)}
		primary_button("eat","Eat it to gain weight",pick_action)
	elif choices.is_empty():
		var done: bool = body.get("done",false)
		primary_button("next","Main menu" if done else "Continue",{"do":"title" if done else "next"})
	story(Rect2(1300,98,600,top_button-112))
	if cards.is_empty():
		account(Rect2(1300,796,600,228))

## 按结局编号把简短选项写成动作；旧样例没有编号时用选项原文。
func choice_text(c: Dictionary) -> String:
	var by_kind := {"今晚我来":"Take Mat's place","平":"Lift Jar by the lid"}
	var by_text := {"Under the planks":"Take Mat's place","The lid":"Lift Jar by the lid"}
	return str(by_kind.get(str(c.get("kind","")),by_text.get(str(c.text),str(c.text))))

## 说明栏：结局的场面（紫）和每一句话（墨），整段按行数分高度，放不下就一起缩。
func story(box: Rect2) -> void:
	var lines: Array[String] = [str(body.stage)]
	for part: Dictionary in body.lines:
		lines.append(said_line(part))
	var rows: Array[int] = []
	var total: int = 0
	for line: String in lines:
		var count: int = maxi(1,wrap_text(_body,line,34 if large else 28,box.size.x).size())
		rows.append(count)
		total += count
	var gap: float = 12
	var step: float = minf(42,(box.size.y-gap*(lines.size()-1))/maxi(1,total))
	var y: float = box.position.y
	for i: int in lines.size():
		var last: bool = i == lines.size()-1 and i > 0
		words(Rect2(box.position.x,y,box.size.x,step*rows[i]),lines[i],28,PLUM if i == 0 or last else INK,false,0,rows[i])
		y += step*rows[i]+gap

## 第五轮 16：谁说的一句写成「你：「一。」」，不再「你　一。」（像缺字）；旁白照原样。
static func said_line(part: Dictionary) -> String:
	var text: String = str(part.get("text",""))
	var who: String = str(part.get("who",""))
	if who == "" or who == "<null>":
		return text
	if not text.begins_with("\""):
		text = "\"%s\"" % text
	return show_of(who)+": "+text

## 主按钮下面这一局的账：放不下就从次要的先略掉（结局线索、见过多少——图鉴里都有），不压到进度条。
const ACCOUNT_PX := 26
func account(box: Rect2) -> void:
	var px: int = roundi(ACCOUNT_PX*(1.25 if large else 1.0))
	var kept: Array[Dictionary] = account_lines(px,box.size.x)
	var fits := func() -> bool: return account_rows(kept,px,box.size.x)*px*1.17+6 <= box.size.y
	while kept.size() > 1 and not fits.call():
		var worst: int = 0
		for i: int in kept.size():
			if int(kept[i].keep) > int(kept[worst].keep):
				worst = i
		kept.remove_at(worst)
	var msg := "\n".join(kept.map(func(l: Dictionary) -> String: return str(l.text)))
	var used: float = Parts.paragraph(self,box,msg,ACCOUNT_PX,INK,account_rows(kept,px,box.size.x))
	unlock_bar(Rect2(box.position.x,box.position.y+used+8,box.size.x,18))

func account_rows(lines: Array[Dictionary], px: int, limit: float) -> int:
	var n: int = 0
	for l: Dictionary in lines:
		n += wrap_text(_body,str(l.text),px,limit).size()
	return n

## 照显示的先后排；keep 越大越先略掉。第五轮 17：下一局有什么新东西（外壳按存档算好放在 body.next）。
func account_lines(px: int, limit: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = [{"text":record_rows(px,limit),"keep":0}]
	var n: Variant = body.get("next")
	if not n is Dictionary:
		return out
	if n.has("rank"):
		out.append({"text":"Next run: Difficulty %d of %d. %s" % [int(n.rank),int(n.rank_max),str(n.rank_text)],"keep":1})
	out.append({"text":"Endings: %d / %d. Items: %d / %d." % [int(n.endings_seen),int(n.endings_all),int(n.items_seen),int(n.items_all)],"keep":4})
	if n.get("hint") is Dictionary:
		out.append({"text":"Hint from %s: \"%s\"" % [show_of(str(n.hint.who)),str(n.hint.text)],"keep":5})
	var fresh: Array = n.get("unlocked_now",[])
	if not fresh.is_empty():
		out.append({"text":"Unlocked %s for your next run." % "".join(fresh.map(func(name: Variant) -> String: return "\"%s\"" % str(name))),"keep":2})
	var rows: Array = n.get("unlocks",[])
	if not rows.is_empty():
		var r: Dictionary = rows[0]
		out.append({"text":"Closest to \"%s\": %s (%d/%d)" % [str(r.name),str(r.left),int(r.have),int(r.need)],"keep":0})
	return out

## 重玩 2：最近的那种开局带一条进度（细框里填一截绿）。
func unlock_bar(r: Rect2) -> void:
	var n: Variant = body.get("next")
	if not n is Dictionary or (n.get("unlocks",[]) as Array).is_empty():
		return
	var row: Dictionary = n.unlocks[0]
	var part: float = clampf(float(row.get("part",float(row.have)/maxf(1.0,float(row.need)))),0.0,1.0)
	draw_rect(Rect2(r.position,Vector2(r.size.x*part,r.size.y)),GREEN)
	draw_rect(r,INK,false,3)

func record() -> String:
	return "  ".join(record_parts())

## 一行放得下就一行，放不下的那几项挪到下一行，不从一项中间断开。
func record_rows(px: int, limit: float) -> String:
	var rows: PackedStringArray = [""]
	for part: String in record_parts():
		var last: String = rows[-1]
		var wide: String = part if last == "" else last+"  "+part
		if last != "" and width(_body,wide,px) > limit:
			rows.append(part)
		else:
			rows[-1] = wide
	return "\n".join(rows)

func record_parts() -> PackedStringArray:
	var labels := {"nights_won":"Nights won: %d","nights_lost":"Nights lost: %d","items_seen":"Items seen: %d",
		"money_spent":"Coins spent: %d","rings":"Triggers: %d","delivered":"Deliveries: %d"}
	var values: PackedStringArray = []
	for key: String in labels:
		if body.stats.has(key) and not (key == "delivered" and int(body.stats[key]) == 0):
			values.append(labels[key] % int(body.stats[key]))
	return values

## 赢下第八晚（选结局那页）、输光了那页：背景用「最低处」整张（天里有水、远景淡），
## 提手站在那块大板上，板另一头是封口坛：赢了它受挫歪着，输了提手 down、坛子平常（统筹 12-27）。
## 崩出来的钉子等新结局图来了再换，先只画提手和坛子。
## 新结局图各一处慢动作（统筹 12-27），关掉动效时静止：
## 先住下：提手被盒子拽着轻轻晃；动了一下：提手慢慢往下掉；平：坛子离板一下；本户：板头压进水里的地方一圈圈波纹。
const MOVES := {"ending_settle":"hero","ending_moved":"hero","ending_flat":"sealed","ending_household":"splash"}
var _end_meta: Dictionary = {}
var _clock: float = 0.0

func _process(delta: float) -> void:
	super._process(delta)
	if motion > 0 and MOVES.has(world.key) and PackedArt.exists("res://assets/art/scenes/v3/%s.png" % world.key):
		_clock += delta
		set_process(true)
		queue_redraw()

func ending_motion() -> void:
	var gid: String = str(MOVES.get(world.key,""))
	var path: String = "res://assets/art/scenes/v3/%s-%s.png" % [world.key,gid]
	if gid == "" or not PackedArt.exists(path):
		return
	if _end_meta.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/art/scenes/v3/meta.json"))
		_end_meta = d.get("scenes",{}) if d is Dictionary else {}
	var box: Array = _end_meta.get(world.key,{}).get(gid,[0,0,3840,2160])
	var r := Rect2(box[0]*0.5,box[1]*0.5,(box[2]-box[0])*0.5,(box[3]-box[1])*0.5)
	var tex: Texture2D = Art.scene(path)
	var t: float = _clock if motion > 0 else 0.0
	if not is_processing() and motion > 0:
		set_process(true)
	match world.key:
		"ending_settle":
			var foot := Vector2(r.get_center().x,r.end.y)
			draw_set_transform(margin+foot,deg_to_rad(1.6)*sin(t*TAU/3.2))
			draw_texture_rect(tex,Rect2(-foot,Vector2(1920,1080)),false)
			draw_set_transform(margin)
		"ending_moved":
			var dy: float = 18.0*smoothstep(0.0,1.0,fmod(t,4.0)/4.0)
			draw_texture_rect(tex,Rect2(0,dy,1920,1080),false)
		"ending_flat":
			var lift: float = -12.0*pow(maxf(0.0,sin(t*TAU/4.5)),3.0)
			draw_texture_rect(tex,Rect2(0,lift,1920,1080),false)
		"ending_household":
			draw_texture_rect(tex,Rect2(0,0,1920,1080),false)
			var c := Vector2(r.get_center().x,world.waterline())
			for i: int in 3:
				var k: float = fmod(t/2.4+i/3.0,1.0)
				draw_arc(c,40+180*k,PI*1.05,TAU*0.97,48,Color(Color("#e3faff"),1.0-k),4.0)

func low_board() -> void:
	if world.key != "fengkoujia":
		world.still("fengkoujia")
	world.paint(self,margin,1.0)
	var won: bool = body.get("pick",[]).size() > 0 or body.get("choices",[]).size() > 0
	standing("提手",420,620,300,"idle" if won else "down")
	standing("封口",1060,620,360,"upset" if won else "idle")

func ending_board() -> void:
	if body.kind == "先住下":
		person("提手",Rect2(50,215,704,704),"aloft")
		return
	if body.kind == "今晚我来":
		beam(Rect2(-margin.x-36,548,margin.x+904,86))
		standing("垫子",512,553,542,"rest")
		person("提手",Rect2(274,570,394,394))
		return
	var angle: float = smoothstep(0.52,0.94,progress)*0.118
	if body.kind == "本户":
		angle = 0.26
	_new_board(angle)
	draw_set_transform(margin+PIVOT,angle)
	if not cards.is_empty():
		person("提手",Rect2(-154,-400,505,505))
		if swallowing:
			draw_swallow(angle)
	elif body.kind == "平":
		person("封口",Rect2(-239,-441,468,468))
		person("提手",Rect2(-103,-587,230,230))
	else:
		# 「动了一下」用 last；输光了（没有结局名）用 down；别的结局 idle（统筹 12-27）
		var kind: String = str(body.get("kind",""))
		var pose: String = "last" if kind == "动了一下" else ("down" if kind in ["","<null>","null"] else "idle")
		person("提手",Rect2(-221,-415,578,578),pose)
	draw_set_transform(margin)


## 板和支架用战斗的新零件（统筹 12-28）：两条木腿放大到脚底落到画面底边，板右头（我方端箍）在支点右边 392，
## 左头伸出画面外。板的上沿中心对着支点转。
const BOARD_RIGHT := 392.0
const LEG_SCALE := 1.41

func _new_board(angle: float) -> void:
	draw_set_transform(margin+PIVOT,0,Vector2.ONE*LEG_SCALE)
	BattleParts.put(self,"support",BattleParts.SUPPORT_AT-BattleFrame.PIVOT)
	draw_set_transform(margin+PIVOT,angle)
	BattleParts.put(self,"plank",Vector2(BOARD_RIGHT-BattleParts.PLANK_AXIS.x*2,0))
	draw_set_transform(margin)

func draw_swallow(angle: float) -> void:
	var t: float = smoothstep(0.0,0.58,progress)
	var from: Vector2 = card_rect(selected).get_center()-PIVOT
	var p: Vector2 = from.rotated(-angle).lerp(Vector2(73,-107),t)
	var rect := Rect2(PIVOT+p.rotated(angle)-Vector2(87,71),Vector2(174,142))
	var image: Control = common.place(cards[selected],rect,2)
	if image != null:
		image.rotation = angle
	else:
		item(cards[selected],Rect2(p-Vector2(87,71),Vector2(174,142)))

const PER := 9
const PIVOT := Vector2(480,650)

func card_rect(i: int) -> Rect2:
	return Rect2(250+(i-offset)*185,800,175,262)

## 我的区：架子上能吃掉的物品一排（架子最多九件，一排放得下；多了翻页）。点一件选中（绿框），再点主按钮。
func choose_item() -> void:
	draw_rect(Rect2(-margin.x,L.MINE_Y,1920+margin.x*2,1080+margin.y-L.MINE_Y),PLUM)
	mine_edge()
	words(Rect2(20,794,216,56),"My shelf",34,PAPER,true)
	words(Rect2(20,852,216,120),"Eat an item to gain weight.",26,PAPER,false,0,3)
	if cards.size() > PER:
		button("flip",Rect2(20,982,216,80),"Next row" if offset+PER < cards.size() else "First row",{},false,"",27)
	for i: int in range(offset,mini(cards.size(),offset+PER)):
		var id: String = "swallow%d" % i
		var r: Rect2 = card_rect(i)
		slab(r,GREEN if i == selected else PAPER,-4)
		if i != selected or not swallowing:
			item(cards[i],Rect2(r.position.x+8,r.position.y+10,r.size.x-16,160))
		words(Rect2(r.position.x+6,r.position.y+178,r.size.x-12,78),str(cards[i].name),26,PAPER if i == selected else INK,true,1,2)
		option(id)
		target(id,r)
