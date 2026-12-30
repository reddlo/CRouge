extends "res://src/view/screens/press.gd"
## 热区和版面一起生成。方向键浏览，回车走橙色操作，空格可操作任何焦点。
signal acted(action: Dictionary)

const L := preload("res://src/view/screens/layout16.gd")
const Mini := preload("res://src/view/battle/seesaw_mini.gd")
const UI := preload("res://src/view/screens/ui_kit.gd")
const REQUIRED := {
	"handle":"options", "map":"options", "shop":"who line goods reroll",
	"event":"who stage lines choices reply", "pick":"ask options skip", "plank":"options laid",
	"wild":"options", "rack":"foe warn", "night":"gains events tomorrow", "end":"kind stage lines pick stats"
}
const CARD_KEYS := ["uid","id","name","cells","cell","tier","lines"]

var view: Dictionary = {}
var body: Dictionary = {}
var top: Dictionary = {}
var allowed: Array = []
var motion: int = 2
var zones: Array[Dictionary] = []
var pointer := Vector2(-1,-1)
var focus_id: String = ""
var main_id: String = ""
var overlay: String = ""
var message: String = ""
var pressed: Dictionary = {}
var origin: Vector2
var dragged: bool = false
var held: Dictionary = {}
var pulse: float = 0
var turn: float = 0
var keyboard: bool = false
var _notice: float = 0
var guide: Dictionary = {}
var quests: Array = []
var quest_index: int
var plate := preload("res://src/view/screens/guide_plate.gd").new()
var front := preload("res://src/view/screens/front_plate.gd").new()
var _first: bool = true
var _accent: String = ""
var _guide_since: int = 0      # 这一条提示是什么时候亮出来的
var guide_missing: String = "" # 提示要指的东西这一屏没有（检查读它；牌子这时不画）
var _choices: Array[String] = []
## 契约四 2.3 末：top.news 逐条摆，全看完发 news_read。同一批话再来（暂停回来、读档）接着上次那条。
const NEWS_SKIP := ["pause","settings","seen","title","handle"]
## 词表（14 第 8 条）：哪一页都能按 H 打开，卡底的词点进来直接到那一条。
var book := preload("res://src/view/screens/wordbook.gd").new()
var news: Array = []
## 14 第 9 条：清早那一屏（top.morning）。看完发 morning_read；「去试」以后回到这页时停在要试的那件上。
var morning: Dictionary = {}
static var _try_uid: int = 0
static var _try_text: String = ""
static var _say_next: String = ""   # 这一下做完、新画面回来以后在提示条上说的一句（换画面会清掉当前那句）

## kind 为 now 的是这次动作当场的得失（得了、卖了、折了、合成了），写在本页，不弹层。
var news_now: Array[String] = []
var news_index: int = 0
var _news_key: String = ""

func _ready() -> void:
	fonts()
	common.setup(self)
	add_child(plate)
	add_child(front)
	add_child(icon_tip)
	resized.connect(queue_redraw)
	visibility_changed.connect(_visibility)
	set_process(turn > 0)

func _visibility() -> void:
	if not is_visible_in_tree():
		_first = true
		_notice = 0
		message = ""
		set_process(false)

func invalid(data: Dictionary) -> String:
	var phase: String = str(data.get("phase",""))
	if phase == "" or (scene_file_path != "" and phase != scene_file_path.get_file().get_basename()):
		return "view.phase 与场景不符，收到 "+phase
	if not data.get("body") is Dictionary or not data.get("top",{}) is Dictionary:
		return "view.body 与 view.top 应当是字典"
	if not data.get("can",[]) is Array or not data.get("settings",{}) is Dictionary:
		return "view.can 应当是数组，view.settings 应当是字典"
	if not REQUIRED.has(phase):
		return ""
	for k: String in str(REQUIRED[phase]).split(" "):
		if not data.body.has(k):
			return "缺 view.body."+k
		if k in ["options","goods","parts","lines","choices","pick","gains","events","warn","laid"] and not data.body[k] is Array:
			return "view.body.%s 应当是数组" % k
	if phase in ["map","wild","plank","handle"]:
		var maximum: int = 6 if phase == "handle" else 3
		var spare_only: bool = phase == "plank" and data.body.get("spare",[]) is Array and not data.body.get("spare",[]).is_empty()
		if (data.body.options.is_empty() and not spare_only) or data.body.options.size() > maximum:
			return "view.body.options 要有一至 %d 条记录，或给换下来的木板" % maximum
	if phase in ["handle","end"]:
		return ""
	for k: String in ["day","step","steps","money","high","high_max","sky"]:
		if not data.get("top",{}).has(k):
			return "缺 view.top."+k
	for k: String in ["shelf","bag"]:
		if not data.get(k) is Dictionary or not data[k].get("items") is Array or not data[k].has("cells"):
			return "view.%s 需要 cells 和 items" % k
		for i: int in data[k].items.size():
			var c: Variant = data[k].items[i]
			if not c is Dictionary or not c.has_all(CARD_KEYS):
				return "view.%s.items[%d] 物品卡字段不全" % [k,i]
	return ""

## 第五轮 1：在一页上挪、换、合、收东西，骨架回一个新画面；这只是「同一页刷新」，选中项、翻页、看对手那层都要留着。
## refreshed 由 show_view 按 page_key 判断，各页的 reset_page 看它决定保留还是从头来。
var refreshed: bool = false
var _terms_from: String = ""
var _page_key: String = ""
var _sent_overlay: String = ""
const KEEP_OVERLAYS := ["tonight","shelf"]   # 在这两层里整理架子，刷新后照样开着

## 同一页的身份：阶段、第几天第几步、店主或对手，以及去处、货、选项的名字（整理架子不会改它们）。
func page_key(data: Dictionary) -> String:
	var b: Dictionary = data.get("body",{})
	var t: Dictionary = data.get("top",{})
	var names := func(rows: Variant) -> Array:
		var out: Array = []
		if rows is Array:
			for r: Variant in rows:
				if r is Dictionary:
					var c: Variant = r.get("card",{})
					out.append(str(r.get("name",r.get("text",c.get("id","") if c is Dictionary else ""))))
		return out
	return JSON.stringify([data.get("phase",""),t.get("day",0),t.get("step",0),str(b.get("who","")),str(b.get("kind","")),
		names.call(b.get("options",[])),names.call(b.get("goods",[])),names.call(b.get("choices",[])),
		str(b.get("foe",{}).get("name","") if b.get("foe") is Dictionary else "")])

func show_view(data: Dictionary) -> void:
	var problem: String = invalid(data)
	if problem != "":
		push_error("%s: %s" % [scene_file_path,problem])
		return
	var key: String = page_key(data)
	refreshed = key == _page_key and not view.is_empty()
	_page_key = key
	var keep_overlay: String = _sent_overlay if refreshed and _sent_overlay in KEEP_OVERLAYS else ""
	_sent_overlay = ""
	var keep_quest: int = quest_index
	_reset_zones()
	_remember_weights(data)
	view = data
	body = data.get("body",{})
	top = data.get("top",{})
	allowed = data.get("can",[])
	quests = data.get("quests",[])
	quest_index = keep_quest if refreshed and keep_quest < quests.size() else 0
	var hint: Variant = data.get("guide",body.get("guide"))
	var was_id: String = str(guide.get("id",""))
	guide = hint if hint is Dictionary else {}
	guide_missing = ""
	if str(guide.get("id","")) != was_id:
		_guide_since = Time.get_ticks_msec()
	var settings: Dictionary = data.get("settings",{})
	large = settings.get("large",data.get("large",large))
	motion = int(settings.get("motion",motion))
	held = {}
	pressed = {}
	dragged = false
	overlay = ""
	message = ""
	if _say_next != "":
		message = _say_next
		_notice = 3.5
		_say_next = ""
		set_process(true)
	_take_news(data)
	if _first or data.phase != "settings":
		focus_id = ""
	pulse = 0
	reset_page()
	if keep_overlay != "" and overlay == "":
		overlay = keep_overlay
	_start_guard()
	_apply_try()
	turn = 0
	if _first and motion > 0 and not transparent_page():
		turn = 1
		set_process(true)
	_first = false
	queue_redraw()

func reset_page() -> void:
	pass

## 路边战斗的难度：骨架只在路口的选项里给 weight，进了路边战斗页和战前页 body 里没有。
## 界面在路口那步按名字记下来，后两页按名字取（骨架以后直接给了就用骨架的）。
static var _wild_weights: Dictionary = {}

func _remember_weights(data: Dictionary) -> void:
	if str(data.get("phase","")) != "map":
		return
	for o: Variant in data.get("body",{}).get("options",[]):
		if o is Dictionary and str(o.get("weight","")) != "":
			_wild_weights[str(o.get("name",""))] = str(o.weight)

func weight_of(entry: Dictionary) -> String:
	var given: String = str(entry.get("weight",""))
	return given if given != "" else str(_wild_weights.get(str(entry.get("name","")),""))

## 主人 12-27：换屏后 0.4 秒内不接主按钮的点击和键盘确认（从路口连点「前往」会误买第一件）。所有屏一样。
## 无界面跑的检查默认不拦（-1 = 有窗口才拦 0.4 秒），要验这条的检查自己设成 0.4。
static var guard_seconds: float = -1.0
var _guard_token: int = 0
var _guarded: bool = false

func _start_guard() -> void:
	var seconds: float = guard_seconds if guard_seconds >= 0 else (0.0 if DisplayServer.get_name() == "headless" else 0.4)
	_guard_token += 1
	_guarded = seconds > 0 and is_inside_tree()
	if _guarded:
		var token: int = _guard_token
		get_tree().create_timer(seconds).timeout.connect(func() -> void:
			if token == _guard_token:
				_guarded = false)

## 这一下是不是落在主按钮上（按位置认：各屏主按钮都在 L.PRIMARY）。
func _is_primary(id: String) -> bool:
	var z: Dictionary = zone(id)
	return not z.is_empty() and (id == main_id or z.rect == L.PRIMARY)

func _take_news(data: Dictionary) -> void:
	news = []
	news_now = []
	if str(data.get("phase","")) in NEWS_SKIP:
		return
	for row: Variant in data.get("top",{}).get("news",[]):
		if not row is Dictionary or str(row.get("text","")).strip_edges() == "":
			continue
		if str(row.get("kind","")) == "now":
			news_now.append(str(row.text).strip_edges())
		else:
			news.append(row)
	morning = data.get("top",{}).get("morning",{}) if data.get("top",{}).get("morning") is Dictionary else {}
	if not news_now.is_empty() and not inline_news():
		message = "  ".join(news_now)
		_notice = 6.0
		set_process(true)
	if not morning.is_empty() and not morning.get("items",[]).is_empty():
		overlay = "morning"   # 清早那一屏在台词前头
	if news.is_empty():
		_news_key = ""
		return
	var key: String = JSON.stringify(news)
	if key != _news_key:
		_news_key = key
		news_index = 0
	news_index = clampi(news_index,0,news.size()-1)
	if overlay == "":
		overlay = "news"

## 清早那一屏点了「去试」：清早和台词都看完以后，停在要试的那件上，提示条写怎么试。
func _apply_try() -> void:
	if overlay != "" or _try_uid <= 0 or zones_hint_missing():
		return
	focus_id = "own%d" % _try_uid
	keyboard = true
	message = _try_text
	_notice = 8.0
	_try_uid = 0
	_try_text = ""
	set_process(true)

func zones_hint_missing() -> bool:
	return not view.has("shelf")

func _process(delta: float) -> void:
	turn = maxf(0,turn-delta*(4.8 if motion == 2 else 10.0))
	pulse = maxf(0,pulse-delta*4)
	_money_bump = maxf(0,_money_bump-delta*2.5)
	_notice = maxf(0,_notice-delta)
	if _notice == 0:
		message = ""
	set_process(turn > 0 or pulse > 0 or _notice > 0 or _money_bump > 0)
	queue_redraw()

func show_error(why: String) -> void:
	message = why
	_notice = 2.2
	set_process(true)
	queue_redraw()

func can(action: String) -> bool:
	return not view.has("can") or allowed.has(action)

func send(action: Dictionary) -> void:
	if str(action.get("do","")) == "new":
		preload("res://src/view/common/term_notes.gd").reset()   # 新开一局：词脚注的计数清零
	held = {}
	pressed = {}
	dragged = false
	_sent_overlay = overlay   # 在哪一层里发的动作；同一页刷新回来时那一层照样开着（KEEP_OVERLAYS）
	if overlay != "":
		open_panel("")
	queue_redraw()
	acted.emit(action)

func _draw() -> void:
	var _c := FrameCost.begin()
	__draw_raw()
	FrameCost.add("画页面", _c)
	

func __draw_raw() -> void:
	if view.is_empty():
		return
	margin = ((size-Vector2(1920,1080))*0.5).round()
	draw_set_transform(margin)
	audit.clear()
	tips.clear()
	common.begin(margin,large,motion)
	common.enabled = overlay == ""
	front.label = ""
	layer = 0
	_reset_zones()
	if not transparent_page():
		paper()
	if overlay == "" or not full_panel():
		paint()
	if overlay != "":
		if not full_panel():
			draw_rect(Rect2(-margin,size),Color(INK,0.68))
		layer = 1
		common.enabled = true
		_reset_zones()
		paint_overlay()
	layer = 2
	paint_front()
	if not zone("put_back").is_empty() and not _accent.begins_with("seg"):
		main_id = "put_back"
		_accent = main_id
	if guiding():
		draw_guide()
	else:
		plate.hide()
	front.refresh(margin,size,large,motion,turn,message if held.is_empty() else "")
	common.finish()
	draw_set_transform(Vector2.ZERO)
	update_tip()

func guiding() -> bool:
	return overlay == "" and held.is_empty() and not guide.is_empty()

## 外壳单独换一条提示（上一条当场收掉以后的下一条），不重画整页的别的东西。
func set_guide(next: Dictionary) -> void:
	guide = next
	guide_missing = ""
	_guide_since = Time.get_ticks_msec()
	queue_redraw()

## 这一页正在等玩家确认一件事（右边整栏换成了确认的按钮和说明）：这时提示牌收起。
func guide_busy() -> bool:
	return false

## 提示带 then 的（先点一件、再点主按钮）：玩家点过第一下以后改指 then 那个热区。各页自己说点过没有。
func guide_then() -> bool:
	return false

func guided_zone() -> String:
	if str(guide.get("then","")) != "" and guide_then():
		return str(guide.then)
	if guide.has("uid"):
		return "own%d" % int(guide.uid)
	if guide.has("cell"):
		# 指一格：空着指那一格，挂着东西就指挂在那儿的那件
		var cell: int = int(guide.cell)
		if zone("cell%d" % cell).is_empty():
			for z: Dictionary in zones:
				if str(z.id).begins_with("own") and int(z.card.get("cell",0)) > 0 \
						and cell >= int(z.card.cell) and cell < int(z.card.cell)+int(z.card.get("cells",1)):
					return z.id
		return "cell%d" % cell
	var point: String = guide.get("point","")
	match point:
		"tonight","need":
			return point
		"top","foe":
			# 16：信息栏不能点；傍晚前指对方的第一件，别的页指「看今晚的对手」。
			return "foe0" if not zone("foe0").is_empty() else "tonight"
		"options","choices.marks":
			if view.phase == "map":
				for i: int in body.options.size():
					if body.options[i].kind == "\u644a\u5b50":   # 契约四的内部编码「摊子」
						return "path%d" % i
			for id: String in _choices:
				if zone(id).get("why","") == "":
					return id
		"quests":
			return "next" if zone("quests").is_empty() else "quests"
		"segs":
			return "seg2"
		"parts.lining":
			return "service" if zone("spares").is_empty() else "spares"
	for z: Dictionary in zones:
		var id: String = z.id
		if point == "goods" and id.begins_with("good") and z.why == "":
			return id
		if point == "shelf.empty" and id.begins_with("cell"):
			return id
		if not id.begins_with("own"):
			continue
		if point == "shelf.twin_result" and int(z.card.get("tier",0)) > 0:
			return id
		if point == "shelf.twin" and not z.card.get("partners",[]).is_empty():
			return id
		if point in ["shelf.nest","belly"] and z.card.get("belly") == null:
			return id
		if point == "shelf.item:"+str(z.card.id):
			return id
	return guide.get("target","")

func draw_guide() -> void:
	var id: String = guided_zone()
	var z: Dictionary = zone(id)
	if z.is_empty() and guide.has("id"):
		# 真的一局里：要指的东西这一屏没有（被卖了、翻页了、弹层盖着），这条先不画，不乱指
		guide_missing = str(guide.id)
		plate.hide()
		return
	guide_missing = ""
	var r: Rect2 = z.rect
	# 前半步做了（点了一件货），或者正照着做到一半（拖上去以后右边在问「合成／放进去」）：只圈出来，牌子收起，不挡他正在读的东西
	var then_step: bool = (str(guide.get("then","")) != "" and guide_then()) or guide_busy()
	plate.attach(r,str(guide.text),margin,large,guide_blockers(),str(guide.get("id","")),bool(guide.get("note",false)),then_step)
	if not then_step:
		if bool(guide.get("note",false)):
			target("guide_ok",plate.ok_rect(),{"do":"guide_seen","id":str(guide.get("id","")),"refresh":true})
		target("skip_guide",plate.hide_rect(),guide.get("skip_action",{"do":"skip_guide"}))
	_accent = id if guide.get("point","") != "segs" else main_id

## 这一页上牌子不许盖的东西：所有的字、所有画出来的物品、所有能点的热区、右边的物品说明卡、正亮着的黑条提示。
## 牌子据此找空处；检查据此核对（guide_overlaps）。
func guide_blockers() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for z: Dictionary in zones:
		if not str(z.id) in ["skip_guide","guide_ok"]:
			out.append(z.rect)
	for a: Dictionary in audit:
		out.append((a.rect as Rect2).grow(2))
	for i: int in common.item_index:
		var piece: Control = common.items[i]
		if piece.visible:
			out.append(Rect2(piece.position-margin,piece.size))
	var card: Variant = get("peek")
	if card != null and (card as Control).visible and (card.get("panel") as Rect2).has_area():
		out.append(card.get("panel"))
	if message != "" and held.is_empty():
		var bar := Rect2(250,634,1420,133)
		if front.notice_area.has_area():
			bar.size = front.notice_area.size.min(Vector2(1420,178))
			bar.position = front.notice_area.get_center()-bar.size*0.5
		out.append(bar)
	return out

## 牌子现在压着什么（空的就是没压）。给自动玩和测试查：每一页、各种分辨率、大字号都得是空的。
func guide_overlaps() -> Array[String]:
	var out: Array[String] = []
	if not plate.visible or plate.bare or not guiding():
		return out
	var box: Rect2 = plate.box()
	if not Rect2(0,0,1920,1080).encloses(box):
		out.append("出了画面 %s" % box)
	for z: Dictionary in zones:
		if not str(z.id) in ["skip_guide","guide_ok"] and box.intersects(z.rect):
			out.append("能点的 %s" % z.id)
	for a: Dictionary in audit:
		if box.intersects(a.rect):
			out.append("字「%s」" % str(a.text).left(24))
	for i: int in common.item_index:
		if common.items[i].visible and box.intersects(Rect2(common.items[i].position-margin,common.items[i].size)):
			out.append("物品 %s" % str(common.items[i].card.get("name","")))
	var card: Variant = get("peek")
	if card != null and (card as Control).visible and (card.get("panel") as Rect2).has_area() and box.intersects(card.get("panel")):
		out.append("右边的说明卡")
	# 牌子自己的字：折行以后最后一行不许只剩一个短词，也不许写出牌子
	var rows: Array = plate.audit.filter(func(a: Dictionary) -> bool: return a.box == plate.text_rect())
	if rows.size() > 1 and not str(rows[-1].text).strip_edges().contains(" "):
		out.append("牌子的字最后一行只剩一个词「%s」" % rows[-1].text)
	for a: Dictionary in plate.audit:
		if not box.grow(1).encloses(a.rect):
			out.append("牌子的字写出了牌子「%s」" % a.text)
	return out

## 提示写了 seen 的（panel:弹层名、zone:热区名开头）：玩家真打开、真点到了，这条当场收掉，并告诉外壳记下。
## 不走 send：那会把开着的弹层关掉。
func guide_seen_if(kind: String, name: String) -> void:
	var what: String = kind+":"+name
	var known: bool = what in ["panel:tonight","panel:quests"] or what.begins_with("zone:foe")
	var want: String = str(guide.get("seen",""))
	var mine: bool = want != "" and want.begins_with(kind+":") and name.begins_with(want.get_slice(":",1))
	if not mine and not (known and bool(view.get("guide_on",false))):
		return
	var id: String = str(guide.get("id","")) if mine else ""
	if mine:
		guide = {}
		plate.hide()
		queue_redraw()
	# 没亮着这一条也报：这一局里看过就算学会，之后不再教
	acted.emit({"do":"guide_seen","id":id,"saw":what if known else ""})

func _reset_zones() -> void:
	zones.clear()
	_choices.clear()
	main_id = ""
	_accent = ""

func full_panel() -> bool:
	return false

func transparent_page() -> bool:
	return false

func paint() -> void:
	pass

func quest_tab(r: Rect2) -> void:
	if not quests.is_empty():
		button("quests",r,"Deliveries: %d" % quests.size(),{},false,"",29)

func open_terms(key: String = "") -> void:
	if key != "":
		book.show_word(key)
	open_panel("terms")
	if key != "":
		focus_id = "word_"+book.current

func paint_overlay() -> void:
	if overlay == "terms":
		book.paint(self)
		return
	if overlay == "morning":
		paint_morning()
		return
	if overlay == "news":
		paint_news()
		return
	if overlay != "quests":
		return
	var q: Dictionary = quests[quest_index]
	var left: int = int(q.get("nights_left",-1))
	var sender: String = str(q.get("from",""))
	var dest: String = str(q.get("want",""))
	# 骨架给的「明晚前送到」「送到后得……」（审查四 15）；老存档没有时才自己写
	var due: String = str(q.get("due_text","")) if str(q.get("due_text","")) != "" else ("No rush" if left < 0 else ("Due today" if left == 0 else "Nights left: %d" % left))
	var title: String = str(q.get("name","This delivery"))
	for c: Dictionary in view.get("shelf",{}).get("items",[])+view.get("bag",{}).get("items",[]):
		if int(c.uid) == int(q.uid):
			title = c.name+" inside  ·  "+title
			break
	popup(Rect2(144,60,1637,920),title,44)
	words(Rect2(1365,150,308,60),"%d / %d" % [quest_index+1,quests.size()],35,PLUM,false,2)
	person(sender,Rect2(193,291,375,315))
	if dest != "任选":
		person(dest,Rect2(169,541,374,276))
	var rows: Array[String] = ["From %s to %s" % [with_role(sender),with_role(dest)],due,str(q.get("text","")),str(q.get("gain_text","")).trim_prefix("Deliver for ").strip_edges() if str(q.get("gain_text","")) != "" else str(q.get("gain",""))]
	var keys: Array[String] = ["Deliver to","Due","Inside","Reward"]
	for i: int in 4:
		var y: float = 262+i*134
		slab(Rect2(546,y+19,198,83),GREEN if i == 1 and left == 0 else INK,-3)
		words(Rect2(552,y+18,184,83),keys[i],32,PAPER,true,1)
		words(Rect2(766,y,935,124),rows[i],34,PLUM if i == 1 else INK,false,0,3)
		if i < 3:
			beam(Rect2(751,y+125,965,6),-2,PLUM)
	if quests.size() > 1:
		button("quest_prev",Rect2(333,830,333,98),"Previous")
		button("quest_next",Rect2(1254,830,333,98),"Next")
	button("back",Rect2(757,823,409,110),"Close",{},true)

## 右栏钉扣说明卡（info-frame）：从信息栏下到 bottom；返回卡里写字的那块（左边留 20，右边让开纸夹）。
func info_card(bottom: float) -> Rect2:
	UI.draw(self,"info-frame",Rect2(1297,91,606,bottom-91))
	return Rect2(1318,L.READ.position.y+8,566,bottom-L.READ.position.y-24)

## 弹窗（统筹 12-28 界面零件 popup-frame）：两根挂绳吊着，顶上正中一块墨色题签写标题。
## r 是整张图的框（含挂绳那截，约 81 高），正文从 r.y+81 往下排。
const POPUP_TOP := 81.0

func popup(r: Rect2, title: String = "", point: int = 44) -> void:
	UI.draw(self,"popup-frame",r)
	if title != "":
		words(Rect2(r.position.x+150,r.position.y+12,r.size.x-300,60),title,point,PAPER,true,1)

## 和事那页同一种对话框：下沿一条纸，说话的人画立绘和名牌，旁白不带人。
func paint_news() -> void:
	var row: Dictionary = news[news_index]
	var who: String = str(row.get("who","")).strip_edges()
	if who == "<null>":
		who = ""
	# 统筹 12-28：说话的人站在左下一块托板上（不再贴白底），话写在带尖的店主话框里；旁白不带人，话框铺满
	var x: float = 61
	var bubble := Rect2(20,690,1860,370)
	if who != "":
		UI.draw(self,"night-stage",Rect2(20,930,420,37))
		var tex: Texture2D = portrait(who,str(row.get("mood","idle")))
		if tex != null:
			var span: Vector2 = tex.get_size()*minf(400.0/tex.get_size().x,380.0/tex.get_size().y)
			stamp(tex,Rect2(Vector2(230-span.x*0.5,934-span.y),span))
		slab(Rect2(103,972,254,62),PLUM,-4)
		words(Rect2(110,970,240,62),show_of(who),32,PAPER,true,1)
		bubble = Rect2(400,690,1480,370)
		x = 470
	UI.draw(self,"shop-dialog",bubble)
	words(Rect2(x,735,1850-x,190),str(row.text),36,INK,false,0,4)
	if news.size() > 1:
		words(Rect2(1630,702,208,70),"%d / %d" % [news_index+1,news.size()],27,PLUM,false,2)
	target("news_speech",Rect2(38,706,1825,225))
	if news_index+1 < news.size():
		# 动作只作标记（外壳自动玩认带动作的主按钮）；点它由 activate 按 id 翻下一条，不送进流程。
		button("news_more",Rect2(1360,942,480,98),"Next",{"do":"news_next"},true)
	else:
		button("news_read",Rect2(1360,942,480,98),"Got it",{"do":"news_read"},true)

## 当场得失由本页自己画（事那页写在回话下面）；不画的页面在顶上的提示条里出六秒。
func inline_news() -> bool:
	return false

## 清早一屏：每样新开的东西一块——左边用现成的物品图拼「之前 → 之后」，右边名字、谁说的话、
## 底下一句「现在就能试」。板子按内容收高，居中。
func paint_morning() -> void:
	var items: Array = morning.get("items",[])
	var row_h: float = 340.0 if items.size() <= 2 else 257.0
	var panel_h: float = 120+row_h*items.size()+130
	var top_y: float = maxf(40,(1080-panel_h)*0.5)
	popup(Rect2(100,top_y-30,1720,panel_h+30),str(morning.get("title","Morning")),48)
	var trying: Dictionary = {}
	for i: int in items.size():
		var it: Dictionary = items[i]
		var y: float = top_y+120+row_h*i
		var pic := Rect2(130,y,760,row_h-24)
		slab(pic,BASE,-3)
		lesson(it,pic.grow(-12))
		var x: float = pic.end.x+40
		words(Rect2(x,y,1780-x,62),str(it.get("name","")),46,INK,true)
		var who: String = str(it.get("who",""))
		var line: String = (show_of(who)+": " if who != "" else "")+str(it.get("line",""))
		# 「现在就能试」一行放不下（大字号常见）就折两行，从上面那段话的高度里匀一截
		var try_line: String = "Try now: "+str(it.try_text) if str(it.get("try_text","")) != "" else ""
		var try_h: float = 50.0
		if try_line != "" and width(_body,try_line,roundi(28*(1.25 if large else 1.0))) > 1780-x:
			try_h = 72.0 if large else 60.0
		var line_top := 64.0
		words(Rect2(x,y+line_top,1780-x,row_h-20-try_h-line_top),line,32,INK,false,0,3)
		if try_line != "":
			words(Rect2(x,y+row_h-20-try_h,1780-x,try_h),try_line,28 if try_h <= 50.0 else 24,PLUM,false,0,1 if try_h <= 50.0 else 2)
		if int(it.get("try_uid",0)) > 0 and trying.is_empty():
			trying = it
	var by: float = top_y+panel_h-118
	if not trying.is_empty():
		button("morning_try",Rect2(1320,by,460,100),"Try it",{"do":"morning_read"},true)
		button("morning_read",Rect2(830,by,440,100),"Got it",{"do":"morning_read"},false)
	else:
		button("morning_read",Rect2(1320,by,460,100),"Got it",{"do":"morning_read"},true)

## 清早各课都有自己的小图（teach.json 里有 day 的题目都得在这里，screens 检查对着查）。
const LESSONS := ["merge","nest","plank","lining","fam5","margin","help","nails"]

## 用现成的物品图、零件图和族图标拼一课：之前 → 之后。
func lesson(it: Dictionary, r: Rect2) -> void:
	var what: String = str(it.get("what",""))
	var name: String = str(it.get("name",""))
	var h: float = r.size.y
	var cell: float = minf(h*0.85,r.size.x*0.22)
	var mid := Vector2(r.get_center().x,r.position.y+h*0.5)
	var small := {"id":"gundan","name":"Ball","tier":0,"cells":1}
	var big := {"id":"taohe","name":"Box","tier":0,"cells":2}
	match what:
		"merge":
			item(small,Rect2(r.position.x,mid.y-cell*0.5,cell,cell))
			words(Rect2(r.position.x+cell-10,mid.y-30,50,60),"+",48,INK,true,1)
			item(small,Rect2(r.position.x+cell+30,mid.y-cell*0.5,cell,cell))
			_arrow(Vector2(r.position.x+2*cell+50,mid.y))
			var after := small.duplicate()
			after.tier = 1
			item(after,Rect2(r.end.x-cell*1.1,mid.y-cell*0.55,cell*1.1,cell*1.1))
		"nest":
			# 之前：大的空着、小的在旁边；之后：小的套在大的肚里。宽度按画框分三份。
			var w: float = r.size.x
			var bw: float = minf(w*0.36,h*1.4)
			item(big,Rect2(r.position.x,mid.y-bw*0.4,bw,bw*0.8))
			item(small,Rect2(r.position.x+bw+6,mid.y-bw*0.1,bw*0.32,bw*0.32))
			_arrow(Vector2(r.position.x+w*0.52,mid.y))
			var box := Rect2(r.end.x-bw*1.15,mid.y-bw*0.46,bw*1.15,bw*0.92)
			item(big,box)
			item(small,Rect2(box.get_center()-Vector2(bw*0.16,bw*0.08),Vector2(bw*0.32,bw*0.32)))
		"plank":
			_plank_lesson(r)
		"lining":
			var w: float = r.size.x
			var host := {"id":"lengbandeng","name":"Bench","tier":0,"cells":2}
			var hw: float = minf(w*0.3,h*1.3)
			item(host,Rect2(r.position.x,mid.y-hw*0.36,hw,hw*0.72))
			mark("words","Part",Rect2(r.position.x+hw+8,mid.y-hw*0.15,hw*0.3,hw*0.3))
			_arrow(Vector2(r.position.x+w*0.55,mid.y))
			var box := Rect2(r.end.x-hw*1.1,mid.y-hw*0.4,hw*1.1,hw*0.8)
			item(host,box)
			# 衬夹在壁里：画在这件左上角，不压档签
			mark("words","Part",Rect2(box.position.x-4,box.position.y-4,hw*0.28,hw*0.28),true)
		"margin":
			_seesaw(Rect2(r.position,Vector2(r.size.x*0.42,h)),false)
			_arrow(Vector2(r.get_center().x,mid.y-h*0.12))
			_seesaw(Rect2(r.end.x-r.size.x*0.42,r.position.y,r.size.x*0.42,h),true)
		"help":
			_helped(r)
		"nails":
			_nailed(Rect2(r.position,Vector2(r.size.x*0.42,h)),false)
			_arrow(Vector2(r.get_center().x,mid.y))
			_nailed(Rect2(r.end.x-r.size.x*0.42,r.position.y,r.size.x*0.42,h),true)
		"fam5":
			_new_family(it,r)
		_:
			var icon := Rect2(mid-Vector2(cell*0.5,cell*0.5),Vector2(cell,cell))
			if not mark("families",name,icon) and book.pictures.known(name):
				book.pictures.draw(self,name,icon)

## 一根有粗细的直杆，从 a 到 b（斜着的板、钉子都用它）。
func _bar(a: Vector2, b: Vector2, thick: float, color: Color = INK) -> void:
	var n: Vector2 = (b-a).normalized().orthogonal()*thick*0.5
	draw_colored_polygon(PackedVector2Array([a+n,b+n,b-n,a-n]),color)

## 装水的半幅：战斗的新跷跷板（木腿、纸白板、箍桶、白底刻度）缩进 r，底下一道水。我方在右。
## tipped：我这头多压一块，板歪下去，我方的桶底刚好进水、桶里进了半格；没歪时两只桶都悬在水面上方。
const SEESAW_W := 1880.0   # 战斗坐标里整架的宽（两只桶外沿）
const SEESAW_H := 560.0

func _seesaw(r: Rect2, tipped: bool) -> void:
	var h: float = r.size.y
	var water_y: float = r.position.y+h*0.74
	draw_rect(Rect2(r.position.x,water_y,r.size.x,r.end.y-water_y),WATER)
	var k: float = minf(r.size.x/SEESAW_W,h/SEESAW_H)
	var pivot := Vector2(r.get_center().x,water_y-295*k)
	var angle: float = 0.0
	if tipped:
		# 桶底（挂点下 190）落到水面下一点
		angle = atan(((water_y+12*k)-(pivot.y+(23+190)*k))/(Mini.Frame.RADIUS*k))
	var base := Transform2D(0.0,Vector2(k,k),0.0,margin+pivot)
	var load := func(plank: Transform2D) -> void:
		draw_set_transform_matrix(plank)
		var spots: Array = [-520.0,520.0]
		if tipped:
			spots.append(300.0)
		for x: float in spots:
			_block(Vector2(x,0),150.0)
	Mini.draw(self,base,angle,[0.5 if tipped else 0.0,0.0],3,load)
	draw_set_transform(margin)

## 压在板上的一块（战斗新块的样子）：墨黑圆角方块加一道白高光，底边贴着 p。
func _block(p: Vector2, size: float) -> void:
	var r := Rect2(p.x-size*0.5,p.y-size,size,size)
	for q: Vector2 in [r.position,Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)]:
		draw_circle(q+(r.get_center()-q).sign()*size*0.06,size*0.06,INK)
	draw_rect(Rect2(r.position.x,r.position.y+size*0.06,size,size*0.88),INK)
	draw_rect(Rect2(r.position.x+size*0.06,r.position.y,size*0.88,size),INK)
	draw_line(r.position+Vector2(size*0.15,size*0.15),r.position+Vector2(size*0.42,size*0.15),PAPER,size*0.06)

## 压在板上的一块：墨框白心，底边贴着 p。
func _weight(p: Vector2, size: float) -> void:
	slab(Rect2(p.x-size*0.5,p.y-size-3,size,size),INK)
	slab(Rect2(p.x-size*0.5+5,p.y-size+2,size-10,size-10),PAPER)

## 木板（统筹 12-27：原来一条黑杠上一个小图标太抽象）：跷跷板你这半边，中间那段铺一块带图标的和泥板，
## 一个方块正落上去，板上冒出它的效果「和泥板：方块变泥巴」。
func _plank_lesson(r: Rect2) -> void:
	var h: float = r.size.y
	var y: float = r.position.y+h*0.62
	var x0: float = r.position.x+r.size.x*0.04
	var x1: float = r.position.x+r.size.x*0.86
	draw_rect(Rect2(r.position.x,r.position.y+h*0.84,r.size.x,h*0.16),WATER)
	shape([x1,y,x1+h*0.14,r.position.y+h*0.84,x1-h*0.14,r.position.y+h*0.84],INK)   # 支点在右头：这是你那半边
	draw_rect(Rect2(x0,y,x1-x0,h*0.07),INK)
	var seg: float = (x1-x0)/3.0
	for k: int in [1,2]:
		draw_rect(Rect2(x0+seg*k-2,y-h*0.02,4,h*0.11),PAPER)
	var names: Array = ["Outer","Middle","Inner"]
	for k: int in 3:
		words(Rect2(x0+seg*k,y+h*0.08,seg,h*0.12),names[k],maxi(20,int(h*0.08)),PLUM,false,1)
	# 中间那段铺的板：苔绿一条，上面贴板的图标
	var board := Rect2(x0+seg+6,y-h*0.13,seg-12,h*0.13)
	slab(board,GREEN)
	var icon: float = h*0.26
	mark("planks","hupiban",Rect2(board.end.x-icon-6,board.position.y-icon-4,icon,icon),true)
	# 刚落到板上的方块，上面几道下落的线
	var bx: float = board.position.x+board.size.x*0.3
	_weight(Vector2(bx,board.position.y+3),h*0.15)
	for k: int in 3:
		draw_line(Vector2(bx-h*0.05+k*h*0.05,board.position.y-h*0.3),Vector2(bx-h*0.05+k*h*0.05,board.position.y-h*0.21),INK,3)
	# 冒出来的效果
	var tag := Rect2(x0+seg*1.1,r.position.y+2,minf(r.size.x*0.62,h*1.9),h*0.2)
	slab(tag,LIVE)
	words(tag.grow(-4),"Mud plank: blocks turn to mud",maxi(22,int(h*0.09)),INK,true,1)
	for side: float in [-1.0,1.0]:
		for a: float in [-0.5,-0.15]:
			var d := Vector2(cos(a)*side,sin(a))
			var c := Vector2(bx+side*h*0.09,board.position.y-h*0.01)
			_bar(c+d*h*0.01,c+d*h*0.07,4,LIVE)

## 帮人：开店的居民，旁边它店里的价签从 3 金币划掉，改成 2 金币。
func _helped(r: Rect2) -> void:
	var h: float = r.size.y
	var ph: float = h*0.96
	_tight(portrait("一堆","eager"),Rect2(r.position.x,r.position.y+(h-ph)*0.5,ph*0.8,ph))
	var tw: float = minf(r.size.x*0.27,h*1.2)
	var th: float = minf(h*0.4,tw*0.5)
	var y: float = r.position.y+h*0.5-th*0.5
	var first := Rect2(r.position.x+ph*0.8+16,y,tw,th)
	_tag(first,"3 coins",true)
	var second := Rect2(r.end.x-tw,y,tw,th)
	_arrow(Vector2((first.end.x+second.position.x)*0.5,y+th*0.5))
	_tag(second,"2 coins",false)
	words(Rect2(second.position.x,y-th*0.75,tw,th*0.7),"Save 1",maxi(22,int(th*0.34)),LIVE,true,1)

## 裁掉图四周的透明边再等比撑满 r、底边对齐（物品图、立绘画布都留了大圈空白）。
func _tight(tex: Texture2D, r: Rect2) -> void:
	if tex == null:
		return
	var used: Rect2 = ItemView.used_of(tex)
	var src := Rect2(used.position*tex.get_size(),used.size*tex.get_size())
	var k: float = minf(r.size.x/maxf(1,src.size.x),r.size.y/maxf(1,src.size.y))
	var size: Vector2 = src.size*k
	draw_texture_rect_region(tex,Rect2(Vector2(r.get_center().x-size.x*0.5,r.end.y-size.y),size),src)

## 价签：左头尖、穿个孔；struck 的划一道。
func _tag(r: Rect2, label: String, struck: bool) -> void:
	var p: Vector2 = r.position
	var nose: float = r.size.y*0.4
	shape([p.x,p.y+r.size.y*0.5,p.x+nose,p.y,r.end.x,p.y,r.end.x,r.end.y,p.x+nose,r.end.y],INK)
	shape([p.x+7,p.y+r.size.y*0.5,p.x+nose+3,p.y+5,r.end.x-5,p.y+5,r.end.x-5,r.end.y-5,p.x+nose+3,r.end.y-5],PAPER)
	draw_circle(Vector2(p.x+nose*0.75,p.y+r.size.y*0.5),5,INK)
	words(Rect2(p.x+nose+4,p.y,r.size.x-nose-10,r.size.y),label,maxi(22,int(r.size.y*0.42)),INK,true,1)
	if struck:
		_bar(Vector2(p.x+nose,r.end.y-8),Vector2(r.end.x-6,p.y+8),6,LIVE)

## 钉子的半幅：一块板由两根柱子撑着，两头各钉两根钉子。popped：左头压上一件重的，右边一根钉子崩出来。
func _nailed(r: Rect2, popped: bool) -> void:
	var h: float = r.size.y
	var board := Rect2(r.position.x,r.position.y+h*0.5,r.size.x,h*0.12)
	var ground: float = r.position.y+h*0.92
	for x: float in [board.position.x+r.size.x*0.06,board.end.x-r.size.x*0.24]:
		draw_rect(Rect2(x,board.end.y,r.size.x*0.18,ground-board.end.y),PLUM)
	draw_rect(Rect2(r.position.x,ground,r.size.x,r.end.y-ground),INK)
	draw_rect(board,INK)
	draw_rect(board.grow(-4),GREEN)
	var len: float = h*0.28
	var xs: Array = [0.1,0.2,0.7,0.8]
	for i: int in xs.size():
		var x: float = board.position.x+r.size.x*float(xs[i])
		if popped and i == 3:
			var tip := Vector2(x+h*0.03,board.position.y-h*0.1)
			_nail(tip,0.35,len)
			for a: float in [-2.4,-1.6,-0.8]:
				var d := Vector2(cos(a),sin(a))
				_bar(Vector2(x,board.position.y-6)+d*h*0.06,Vector2(x,board.position.y-6)+d*h*0.14,5,LIVE)
		else:
			_nail(Vector2(x,board.position.y+len*0.75),0.0,len)
	if popped:
		# 左头压一件重的（直接盖物品原图，不带等级签，免得读成「1 级」）
		var size: float = h*0.46
		_tight(Art.get_art({"id":"zhuangmenmu","tier":0}).get("base"),Rect2(board.position.x+r.size.x*0.02,board.position.y-size+4,size,size))

## 一根钉子：tip 是钉尖，往上 len 是钉帽；lean 往右歪的弧度。
func _nail(tip: Vector2, lean: float, len: float) -> void:
	var up := Vector2(sin(lean),-cos(lean))
	var head: Vector2 = tip+up*len
	_bar(tip,head,6)
	var side: Vector2 = up.orthogonal()*len*0.2
	_bar(head-side,head+side,8)

## 第五族开了：族图标 → 这一族的货。套娃族画成大盒里套着一件小的，别的族并排摆一大一小。
func _new_family(it: Dictionary, r: Rect2) -> void:
	var h: float = r.size.y
	var mid: float = r.position.y+h*0.5
	var show: Array = it.get("show",[])
	var icon: float = minf(h*0.7,r.size.x*0.24)
	mark("families",str(it.get("fam","")),Rect2(r.position.x+10,mid-icon*0.5,icon,icon))
	_arrow(Vector2(r.position.x+icon+70,mid))
	if show.is_empty():
		return
	var room := Rect2(r.position.x+icon+130,r.position.y,r.end.x-(r.position.x+icon+130),h)
	var big: Dictionary = show[0]
	if str(it.get("fam","")) == "套" and show.size() > 1:
		var bw: float = minf(room.size.x*0.8,h*1.15)
		var box := Rect2(room.get_center()-Vector2(bw*0.5,bw*0.4),Vector2(bw,bw*0.8))
		item(big,box)
		item(show[1],Rect2(box.get_center()-Vector2(bw*0.15,bw*0.08),Vector2(bw*0.3,bw*0.3)))
		return
	var bw2: float = minf(room.size.x*0.55,h*1.1)
	item(big,Rect2(room.position.x,mid-bw2*0.4,bw2,bw2*0.8))
	if show.size() > 1:
		var sw: float = bw2*0.5
		item(show[1],Rect2(room.end.x-sw,mid-sw*0.5,sw,sw))

func _arrow(at: Vector2) -> void:
	shape([-34,-8,6,-8,6,-22,36,0,6,22,6,8,-34,8],INK,at)

## 16：信息栏（墨色整条、白字、只能看）加系统区（浅一档、细线小键）。desk 参数留着兼容旧调用。
func header(_desk: bool = true) -> void:
	var info: Rect2 = L.INFO
	draw_rect(Rect2(-margin.x,-margin.y,info.end.x+margin.x,info.size.y+margin.y),INK)
	var x: float = 28
	words(Rect2(x,4,190,76),"Day %d" % int(top.day),38,PAPER,true)
	x += 196
	var step: String = "Evening" if view.phase == "rack" else "Step %d / %d" % [int(top.get("step",1)),int(top.get("steps",3))]
	words(Rect2(x,4,170,76),step,26,PAPER)
	x += 176
	money_block(Rect2(x,4,200,76))
	x += 206
	var lost: int = int(top.high)
	var limit: int = int(top.high_max)
	if bool(top.get("last_night",false)):
		# 第八晚只打一次，输了就结束：不再写「还能输 3 次」（第六轮试玩一 1）
		words(Rect2(x,4,186+44*limit,76),"Final night. One try.",26,PAPER,true)
	else:
		words(Rect2(x,4,190,76),"Lives: %d" % maxi(0,limit-lost),26,PAPER)
		for k: int in limit:
			life(Vector2(x+186+44*k,20),k < lost)
	x += 186+44*limit+20
	var tonight: Dictionary = top.get("tonight",{})
	var who: String = str(tonight.get("name",""))
	words(Rect2(x,4,info.end.x-x-12,76),"Rival: " + (with_role(who) if who != "" else "Unknown"),26,PAPER,false,0,2)
	system_keys()

## 第六轮试玩二 8：「剩余 N 金币：开局增加 M 重量」两位玩家都到第五天才看到。挪到顶栏金币底下一小行，
## 金币一变（买、卖、得钱）整块跳一下。
var _money_seen: int = -1
var _money_bump: float = 0.0
func money_block(r: Rect2) -> void:
	var money: int = int(top.money)
	if _money_seen >= 0 and money != _money_seen:
		_money_bump = 1.0
		set_process(true)
	_money_seen = money
	var pressure: Variant = top.get("money_pressure")
	var lift: float = 0.0   # 字不挪（挪出信息栏会被出框检查抓），只闪底色
	if _money_bump > 0:
		draw_rect(Rect2(r.position.x-6,r.position.y+2-lift,r.size.x,r.size.y-4),Color(LIVE,0.55*_money_bump))
	if pressure == null:
		words(Rect2(r.position.x,r.position.y-lift,r.size.x,r.size.y),Cut.coin_text(money),32,PAPER,true)
		return
	words(Rect2(r.position.x,r.position.y-2-lift,r.size.x,46),Cut.coin_text(money),32,PAPER,true)
	words(Rect2(r.position.x,r.position.y+44-lift,r.size.x,30),"Start: +%d weight" % int(pressure),20,WATER,true)

func system_keys() -> void:
	var area: Rect2 = L.SYS
	draw_rect(Rect2(area.position.x,-margin.y,area.size.x+margin.x,area.size.y+margin.y),INK.lerp(PAPER,0.22))
	var w: float = area.size.x/L.SYS_KEYS.size()
	for k: int in L.SYS_KEYS.size():
		var id: String = L.SYS_KEYS[k][0]
		var r := Rect2(area.position.x+w*k+5,12,w-10,60)
		if k > 0:
			draw_line(Vector2(area.position.x+w*k,14),Vector2(area.position.x+w*k,70),PAPER,2)
		sys_key(id,r,L.SYS_KEYS[k][1])

## 系统键（统筹 12-28 界面零件）：btn-system 四种状态，左边一个细线白图标，字在右边。
const SYS_ICONS := {"seen":"sys-book","terms":"sys-word","settings":"sys-gear","pause":"sys-pause"}

func sys_key(id: String, r: Rect2, label: String) -> void:
	var down: bool = str(pressed.get("id","")) == id
	UI.draw(self,"btn-system-"+UI.state(true,down,focus_id == id),r)
	var dy: float = 4.0 if down else 0.0
	var icon: String = str(SYS_ICONS.get(id,""))
	# 大字号下「名词解释」放不下图标就只写字（字不缩）
	if icon == "" or width(_body,label,30 if large else 24) > r.size.x-44:
		words(Rect2(r.position.x,r.position.y+dy,r.size.x,r.size.y).grow(-4),label,24,PAPER,true,1)
	else:
		# 图标缩到 26 见方贴左边，字从图标右边起、两边各留出一截，不贴框
		UI.draw(self,icon,Rect2(r.position.x+6,r.position.y+17+dy,26,26))
		words(Rect2(r.position.x+32,r.position.y+dy,r.size.x-38,r.size.y),label,24,PAPER,false,1)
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

## 主按钮上面那一排并排的次按钮：第 i 个，共 n 个。
## 把这一块原来画的按钮、字收掉，换上底色（拿着物品、右侧在问时换右侧按钮用）：热区和字框登记一起去掉。
func clear_area(r: Rect2, color: Color) -> void:
	zones = zones.filter(func(z: Dictionary) -> bool: return not r.encloses(z.rect))
	audit = audit.filter(func(e: Dictionary) -> bool: return not r.encloses(e.box) and not r.encloses(e.rect))
	draw_rect(r,color)

func row_button(i: int, n: int, id: String, label: String, action: Dictionary, why: String = "") -> void:
	button(id,L.cell(0,i,n),label,action,false,why,30 if n < 3 else 26)

## 我的区上沿：整条换底色加一道墨线。
func mine_edge() -> void:
	draw_line(Vector2(-margin.x,L.MINE_Y),Vector2(1920+margin.x,L.MINE_Y),INK,6)

func life(at: Vector2, lost: bool) -> void:
	if UI.has("life-full"):
		# 零件是 64 见方（含留白），杯身约 46 宽：中心对着原来那只杯子的中心
		UI.at(self,"life-lost" if lost else "life-full",at+Vector2(24,26))
		return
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


func paint_front() -> void:
	if keyboard and focus_id != "" and focus_id != _accent:
		var z: Dictionary = zone(focus_id)
		if not z.is_empty():
			var r: Rect2 = z.rect
			draw_rect(r.grow(3),PAPER,false,8)
			draw_rect(r.grow(3),INK,false,4)

## 小图标悬停（强化、缺陷、配件、木板……）：画的时候登记图标的框、名字和效果，指针停上去就在旁边出一块说明。
## 不占热区、不改点哪儿做什么。说明栏（peek）里的图标由 more_tips 交上来。
var tips: Array[Dictionary] = []
var icon_tip := IconTip.new()

func tip(rect: Rect2, title: String, effect: String) -> void:
	if rect.has_area() and (title != "" or effect != ""):
		tips.append({"rect":rect,"title":title,"text":effect,"layer":layer})

func more_tips() -> Array[Dictionary]:
	return []

## 有弹层（清早、对白、名词解释、确认框……）时只认弹层里的图标；下面那页的悬浮说明一律不出，免得浮在弹层正文上。
func tip_at(pos: Vector2) -> Dictionary:
	var all: Array[Dictionary] = tips+more_tips() if overlay == "" else tips.filter(func(t: Dictionary) -> bool: return int(t.get("layer",0)) >= 1)
	for i: int in range(all.size()-1,-1,-1):
		if all[i].rect.has_point(pos):
			return all[i]
	return {}

func update_tip() -> void:
	icon_tip.position = margin
	var t: Dictionary = {} if keyboard or not held.is_empty() or dragged else tip_at(pointer)
	icon_tip.show_tip(t.get("rect",Rect2()),str(t.get("title","")),str(t.get("text","")),large)

func zone(id: String) -> Dictionary:
	for z: Dictionary in zones:
		if z.id == id:
			return z
	return {}

func hit(pos: Vector2) -> Dictionary:
	for i: int in range(zones.size()-1,-1,-1):
		if zones[i].rect.has_point(pos):
			return zones[i]
	return {}

func target(id: String, rect: Rect2, action: Dictionary = {}, why: String = "",
		card: Dictionary = {}, lift: bool = false) -> void:
	zones.append({"id":id,"rect":rect,"action":action,"why":why,"card":card,"lift":lift})

func primary(id: String) -> bool:
	main_id = id
	if (overlay != "" and layer == 0) or not held.is_empty() or guiding():
		return false
	_accent = id
	return true

func option(id: String) -> void:
	_choices.append(id)

## 不能点的按钮统一一个样子（第五轮 4）：浅灰底、灰字，第二行写为什么。不用紫色（跟人名牌、架子底色混）。
const IDLE_FILL := Color("d9d5cb")
const IDLE_INK := Color("5f5b66")

func button(id: String, rect: Rect2, label: String, action: Dictionary = {},
		live: bool = false, why: String = "", point: int = 36) -> void:
	if UI.has("btn-next-normal"):
		_kit_button(id,rect,label,action,live,why,point)
		return
	var active: bool = live and why.is_empty() and primary(id)
	var fill: Color = LIVE if active else INK
	var fg: Color = INK if active else PAPER
	var hot: bool = false
	if why != "":
		fill = IDLE_FILL
		fg = IDLE_INK
	elif focus_id == id and not active:
		fill = GREEN
		hot = true
	slab(rect,fill)
	# 去了颜色也分得开：主按钮一圈粗墨边，悬停里面一道纸色细线，不能点的一圈灰细边，次按钮实心墨底不描边
	if active:
		Cut.outline(self,rect,INK,5)
	elif hot:
		Cut.outline(self,rect.grow(-6),PAPER,3)
	elif why != "":
		Cut.outline(self,rect,IDLE_INK,2)
	var narrow: bool = rect.size.x < 320   # 并排的次按钮：字折两行，不缩到看不清
	if why == "":
		words(rect.grow(-7),label,point,fg,true,1,2 if rect.size.y > 92 or narrow else 1)
	elif rect.size.y >= 80 or narrow:
		words(Rect2(rect.position,Vector2(rect.size.x,rect.size.y*0.5)),label,24 if narrow else 28,fg,true,1)
		words(Rect2(rect.position+Vector2(0,rect.size.y*0.5),Vector2(rect.size.x,rect.size.y*0.5)),why,24,fg,false,1)
	else:
		words(rect.grow(-4),label+" · "+why,24,fg,false,1)
	target(id,rect,action,why)

## 界面零件的按键（统筹 12-28）：主按钮用 btn-next（橙），别的用 btn-action（墨）；四种状态按能不能点、
## 是否按住、指针在不在上面挑。按住时内容整体下移 4，热区不动。字的内容、大小、换行和原来一样。
const IDLE_TEXT := Color("63606a")
const KEY_LIP := 12.0
const BUTTON_ICONS := {"leave":"icon-exit","tonight":"icon-eye","quests":"icon-note","prev":"icon-prev","more":"icon-more","wpage_prev":"icon-prev","wpage_next":"icon-more"}
var return_id: String = ""   # 这一页用返回键样子的那颗（图鉴的「回去」）

## 这一页点不动的系统键：灰掉的键底、图标淡一点，不登记热区。
func sys_key_idle(id: String, r: Rect2, label: String) -> void:
	UI.draw(self,"btn-system-disabled",r)
	var icon: String = str(SYS_ICONS.get(id,""))
	if icon != "" and width(_body,label,30 if large else 24) <= r.size.x-44:
		UI.draw(self,icon,Rect2(r.position.x+6,r.position.y+17,26,26),Color(1,1,1,0.58))
		words(Rect2(r.position.x+32,r.position.y,r.size.x-38,r.size.y),label,24,Color(PAPER,0.58),false,1)
	else:
		words(r.grow(-4),label,24,Color(PAPER,0.58),true,1)

func _kit_button(id: String, rect: Rect2, label: String, action: Dictionary, live: bool, why: String, point: int) -> void:
	var active: bool = live and why.is_empty() and primary(id)
	var group: String = "btn-next-" if active or (live and why != "") else "btn-action-"
	if id == return_id and rect.size.x >= 300:   # 弹层里同名的小「返回」键照旧
		group = "btn-return-"
		active = false
	var down: bool = str(pressed.get("id","")) == id and why == ""
	UI.draw(self,group+UI.state(why == "",down,focus_id == id),rect)
	var fg: Color = INK if active else PAPER
	if why != "":
		fg = IDLE_TEXT
	# 字排在键面上：键图底下有一截厚边（约 12），字不压到厚边上
	var box: Rect2 = rect.grow_individual(0,0,0,-KEY_LIP if rect.size.y >= 60 else 0.0)
	if down:
		box.position.y += 4
	var narrow: bool = rect.size.x < 320
	var icon: String = str(BUTTON_ICONS.get(id,""))
	if icon != "" and group == "btn-action-":
		# 操作键的图标在左边：整行离左边 36，半行、三列离左边 24；字在剩下那截居中
		var inset: float = 36.0 if rect.size.x >= 400 else 24.0
		var size: Vector2 = UI.size(icon)
		UI.at(self,icon,Vector2(box.position.x+inset+size.x*0.5,box.get_center().y),Color(1,1,1,1.0 if why == "" else 0.58))
		box = box.grow_individual(-(inset+size.x),0,0,0) if narrow else box.grow_individual(-(inset+size.x),0,-(inset+size.x),0)
	if group == "btn-return-":
		box = box.grow_individual(-62,0,-62,0)   # 左箭头在底图上
	if group == "btn-next-" and rect.size.x >= 320:
		# 下一步键右边一个图标（中心离右边 39）；不能点时换封签
		UI.at(self,"icon-next" if why == "" else "icon-seal",Vector2(box.end.x-39,box.get_center().y),Color(1,1,1,1.0 if why == "" else 0.58))
		box = box.grow_individual(-60,0,-60,0) if box.size.x > 420 else box
	if why == "":
		words(box.grow_individual(-7,-1,-7,-1),label,point,fg,true,1,2)
	elif rect.size.y >= 80 or narrow:
		var row_h := 34.0 if large else 30.0
		var center := box.get_center().y+2
		words(Rect2(box.position.x,center-row_h,box.size.x,row_h),label,24 if narrow else 28,fg,true,1)
		words(Rect2(box.position.x,center,box.size.x,row_h),why,24,fg,narrow,1)
	else:
		words(box.grow(-4),label+" · "+why,24,fg,false,1)
	target(id,rect,action,why)

func open_panel(id: String) -> void:
	guide_seen_if("panel",id)
	_reset_zones()
	overlay = id
	focus_id = ""
	held = {}
	message = ""
	queue_redraw()

func back() -> void:
	if not held.is_empty() or not pressed.is_empty():
		pressed = {}
		dragged = false
		held = {}
		queue_redraw()
	elif overlay in ["news","morning"]:
		acted.emit({"do":"pause"})
	elif overlay == "terms" and _terms_from != "":
		var back_to: String = _terms_from
		_terms_from = ""
		open_panel(back_to)
	elif overlay != "":
		open_panel("")
	else:
		send({"do":"pause"})

func hover(_z: Dictionary) -> void:
	pass

func activate(z: Dictionary) -> void:
	if z.id == "terms" and overlay != "terms" and view.phase != "pause":
		_terms_from = overlay if overlay in KEEP_OVERLAYS else ""   # 第五轮 11：在看对手那一层里点名词解释，关上回到那一层
		open_terms()
	elif z.id == "morning_try":
		for it: Dictionary in morning.get("items",[]):
			if int(it.get("try_uid",0)) > 0:
				_try_uid = int(it.try_uid)
				_try_text = str(it.get("try_text",""))
				break
		send({"do":"morning_read"})
	elif z.id in ["news_more","news_speech"]:
		if news_index+1 < news.size():
			news_index += 1
		else:
			send({"do":"news_read"})
	elif overlay == "terms" and book.press(z.id):
		focus_id = "word_"+book.current
	elif z.id == "quests":
		open_panel("quests")
	elif z.id in ["quest_prev","quest_next"]:
		quest_index = posmod(quest_index+(-1 if z.id == "quest_prev" else 1),quests.size())
	elif not z.action.is_empty():
		send(z.action)
	elif z.id == "back":
		back()

func trigger(id: String) -> void:
	var z: Dictionary = zone(id)
	if z.is_empty():
		return
	guide_seen_if("zone",id)
	if id == "put_back":
		back()
	elif not held.is_empty():
		drop(z)
	elif z.why != "":
		show_error(z.why)
	elif z.lift:
		take(z)
	else:
		activate(z)
	queue_redraw()

func take(z: Dictionary) -> void:
	held = z
	pulse = 1 if motion > 0 else 0
	set_process(true)
	queue_redraw()

func drop(_z: Dictionary) -> void:
	held = {}

## 鼠标按着（正拖着一件）的时候窗口失去焦点：松手那一下收不到，回来以后东西还粘在指针上，下一次点哪儿就放到哪儿。
## 失焦当场放回去。键盘拿起的不算（那是不按着键的）。
func _notification(what: int) -> void:
	if (what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT) and not pressed.is_empty():
		pressed = {}
		if dragged:
			held = {}
		dragged = false
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if overlay == "terms" and event is InputEventMouseButton and event.pressed \
			and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		focus_id = book.step(-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
		queue_redraw()
		accept_event()
		return
	if event is InputEventMouseMotion:
		point_at(event.position-margin)
	elif event is InputEventMouseButton:
		point_at(event.position-margin)
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed and overlay not in ["news","morning"]:
			back()   # 右键也只关弹窗；清早、台词那一屏不弹暂停（第五轮 12，Esc 照旧能暂停）
		elif event.button_index == MOUSE_BUTTON_LEFT:
			click(event.pressed)
		accept_event()

func point_at(pos: Vector2) -> void:
	pointer = pos
	keyboard = false
	update_tip()
	if not pressed.is_empty() and pressed.lift and pointer.distance_to(origin) >= 9 and not dragged:
		dragged = true
		take(pressed)
	var z: Dictionary = hit(pointer)
	var id: String = z.get("id","")
	if id != focus_id:
		if not held.is_empty():
			message = ""
		if id != "" and Time.get_ticks_msec()-_guide_since > 1200:
			guide_seen_if("zone",id)   # 指针停到它指的东西上也算看了（牌子亮出来一秒多以后才算，免得刚出来就被扫掉）
		focus_id = id
		hover(z)
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if id != "" else CURSOR_ARROW
		queue_redraw()
	if not held.is_empty():
		queue_redraw()

func click(down: bool) -> void:
	if down:
		origin = pointer
		dragged = false
		pressed = hit(pointer)
		if not held.is_empty() and not pressed.is_empty():
			pressed = pressed.duplicate()
			pressed["lift"] = lift_while_held(pressed)
		elif pressed.get("why","") != "":
			show_error(pressed.why)
			pressed = {}
		return
	var start: Dictionary = pressed
	pressed = {}
	var z: Dictionary = hit(pointer)
	if dragged and not held.is_empty():
		dragged = false
		drop(z)
	elif not start.is_empty() and start.id == z.get("id",""):
		if not (_guarded and _is_primary(start.id)):
			trigger(start.id)
	elif z.is_empty() and ((overlay != "" and overlay not in ["terms","news","morning"]) or not held.is_empty()):   # 第五轮 12：点弹窗外面只关弹窗；清早、台词那一屏点外面什么都不做，不弹暂停   # 名词解释整页，点空白不关
		back()
	queue_redraw()

## 手上拿着东西时，按住这一个拖动算不算换成拖它（木板页：换一块木板拖）。默认不算。
func lift_while_held(_z: Dictionary) -> bool:
	return false

func _input(event: InputEvent) -> void:
	if event is InputEventKey and is_visible_in_tree() and event.pressed and not event.echo:
		if key(event.keycode):
			get_viewport().set_input_as_handled()

func key(code: Key) -> bool:
	keyboard = true
	if overlay == "terms" and book.key(code):   # 名词解释：上下换一条、左右翻页，不在这一屏的热区里打转
		focus_id = "word_"+book.current
		queue_redraw()
		return true
	if code == KEY_H and overlay in ["","terms"] and held.is_empty():
		if overlay == "terms":
			open_panel("")
		else:
			open_terms()
		queue_redraw()
		return true
	match code:
		KEY_ESCAPE:
			back()
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			var id: String = focus_id if keyboard and focus_id != "" else main_id
			if code != KEY_SPACE and not _accent.is_empty():
				id = _accent
			if not (_guarded and _is_primary(id)):
				trigger(id)
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9:
			var i: int = code - KEY_1
			if i < _choices.size():
				trigger(_choices[i])
		KEY_Q, KEY_E:
			if not zones.is_empty():
				var index: int = zones.find(zone(focus_id))
				var entry: Dictionary = zones[posmod(index+(-1 if code == KEY_Q else 1),zones.size())]
				focus_id = entry.id
				hover(entry)
		KEY_LEFT, KEY_UP, KEY_RIGHT, KEY_DOWN:
			focus_next(code)
		_:
			return false
	queue_redraw()
	return true

func focus_next(code: Key) -> void:
	if zones.is_empty():
		return
	var current: Dictionary = zone(focus_id)
	var next: Dictionary = zones[0]
	var best: float = INF
	var dir: Vector2 = {KEY_LEFT:Vector2.LEFT,KEY_RIGHT:Vector2.RIGHT,KEY_UP:Vector2.UP,KEY_DOWN:Vector2.DOWN}[code]
	if not current.is_empty():
		for z: Dictionary in zones:
			if z == current:
				continue
			var delta: Vector2 = z.rect.get_center()-current.rect.get_center()
			var forward: float = delta.dot(dir)
			var score: float = (forward if forward > 1 else 4000+forward) + absf(delta.cross(dir))*2.2
			if score < best:
				best = score
				next = z
	focus_id = next.id
	hover(next)
