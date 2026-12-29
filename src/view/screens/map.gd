extends "res://src/view/screens/workbench.gd"

## 契约四 map 的 options[].kind 是内部编码（摊子、小板、事），不给玩家看；玩家看到的是 KIND_NAMES。
const Scenery := preload("res://src/view/screens/scenery.gd")
const KIND_SHOP := "\u644a\u5b50"
const KIND_WILD := "\u5c0f\u677f"
const KIND_NAMES := {KIND_SHOP:"Shop",KIND_WILD:"Roadside fight","事":"Event"}

var chosen: int = 0
var _last_path: int = -1
var _last_at: int = 0
const DOUBLE_MS := 450

func reset_page() -> void:
	var kept: int = chosen
	super.reset_page()
	# 第五轮 1：同一页刷新（整理了架子）不改选中；换了一页才从第 1 个开始
	chosen = kept if refreshed and kept >= 0 and kept < body.options.size() else 0

func hover(_z: Dictionary) -> void:
	pass   # 16：指到不算选中；点一下选中

## 17：点卡片只选中；去只认「前往」和双击（再点一次就进去会跟同一位置的「购买」连成误买）。
func activate(z: Dictionary) -> void:
	if z.id.begins_with("path"):
		var i: int = int(z.id.trim_prefix("path"))
		var now: int = Time.get_ticks_msec()
		var double: bool = i == _last_path and now-_last_at < DOUBLE_MS
		_last_path = i
		_last_at = now
		chosen = i
		if double and not keyboard:
			super.activate(z)
		queue_redraw()
		return
	super.activate(z)

func default_reading() -> Dictionary:
	return {}

## 卡片标题：摊子写「……的商店」。
static func place_title(place: Dictionary) -> String:
	var name: String = str(place.name)
	if str(place.kind) == KIND_SHOP:
		return shop_name(show_of(str(place.who))) if str(place.get("who","")) != "" else shop_name(name.trim_suffix("'s Stall").trim_suffix("'s Shop"))
	return name

## 店名照剧情线的 names.shop（「包裹的商店」会读成卖包裹的店，统一写「X开的店」）。
static func shop_name(show: String) -> String:
	return shop_title(show)

## 去了能得到什么，按去处写成一句话。
static func gain_line(place: Dictionary) -> String:
	match str(place.kind):
		KIND_SHOP:
			return ""
		KIND_WILD:
			var r: String = str(place.reward)
			return r if r.begins_with("Win") else "Win: "+r
		_:
			# 要你拿出什么（need，骨架已写成「需要：……」）在前，奖励在后；奖励空串不画
			var parts := PackedStringArray()
			if str(place.get("need","")) != "":
				parts.append(str(place.need))
			if str(place.get("reward","")) != "":
				var reward: String = str(place.reward)
				# 骨架有时自己写好了开头（「可能得到：」「送到后得」），再加「奖励：」就重了
				var own_head: bool = reward.begins_with("Chance of ") or reward.begins_with("Deliver ")
				parts.append(reward if own_head or reward.begins_with("Maybe") else "Reward: "+reward)
			return "\n".join(parts)

func paint() -> void:
	if not held.is_empty():
		organize()
		return
	paper()
	# 统筹 12-28：左侧场景（天和前景）整组淡到两成，只当底色
	var c := FrameCost.begin()
	world.paint(self,margin,1.0)
	FrameCost.add("路口·场景", c)
	draw_rect(Rect2(-margin.x,L.STAGE.position.y,L.STAGE.size.x+margin.x,L.STAGE.size.y),Color(BASE,STAGE_VEIL))
	c = FrameCost.begin()
	header()
	side_panel()
	FrameCost.add("路口·顶栏", c)
	c = FrameCost.begin()
	for i: int in body.options.size():
		path(i,body.options[i])
	FrameCost.add("路口·三张牌", c)
	c = FrameCost.begin()
	destination_note()
	FrameCost.add("路口·右栏", c)
	if chosen >= 0 and chosen < body.options.size():
		primary_button("go","Go",{"do":"go","i":int(body.options[chosen].i)})
	var n: int = 2 if not quests.is_empty() else 1
	row_button(0,n,"tonight","Rival",{})
	if not quests.is_empty():
		row_button(1,n,"quests","Deliveries: %d" % quests.size(),{})
	c = FrameCost.begin()
	paint_shelf()
	FrameCost.add("路口·架子", c)

func hit(pos: Vector2) -> Dictionary:
	var direct: Dictionary = super.hit(pos)
	return direct

## 16：三个去处排在场景区左边三分之二，一张卡一个去处：上面是那里的样子（原画按 0.7 缩），下面是牌子。
const CARD_W := 408.0

## 右边说明栏：选中的去处是什么、去了能得到什么。
func destination_note() -> void:
	if chosen < 0 or chosen >= body.options.size():
		return
	var place: Dictionary = body.options[chosen]
	var kind: String = KIND_NAMES.get(str(place.kind),str(place.kind))
	# 钉扣说明卡（info-frame）：标题左边留 26、右端让出纸夹；地点行前一个地点图标，下面一道分隔线
	UI.draw(self,"info-frame",Rect2(1297,91,606,L.SECOND[0].position.y-91-15))
	var r := Rect2(1316,104,572,L.READ.size.y)
	words(Rect2(r.position.x,r.position.y,r.size.x-104,60),place_title(place),40,INK,true)
	var who := with_role(str(place.who))
	var where := "%s · %s" % [kind,who] if place.kind == KIND_WILD else "%s · %s · %s" % [kind,place_show(str(place.place)),who]
	var pin: float = 42.0
	if width(_body,where,33 if large else 26) > r.size.x-pin:
		pin = 0.0   # 地名长（大字号）放不下图标就只写字
	else:
		UI.at(self,"icon-pin",Vector2(r.position.x+17,r.position.y+79))
	words(Rect2(r.position.x+pin,r.position.y+60,r.size.x-pin,40),where,26,PLUM,false)
	UI.draw(self,"info-rule",Rect2(1324,r.position.y+103,556,8))
	# 商店没有「去了能得到什么」那句，介绍用大一号写满下面
	var gain: String = gain_line(place)
	var card_bottom: float = L.SECOND[0].position.y-15
	var used: float
	if gain == "":
		words(Rect2(r.position.x,r.position.y+108,r.size.x,r.size.y-108),str(place.line),32,INK,false,0,5)
		used = r.position.y+r.size.y
	else:
		words(Rect2(r.position.x,r.position.y+108,r.size.x,120),str(place.line),27,INK,false,0,4)
		# 说明卡比原来的读条高：奖励那句最多三行，写到卡底以上
		var px: int = 35 if large else 28
		var gain_h: float = minf(card_bottom-12-(r.position.y+236),wrap_text(_cut,gain,px,r.size.x).size()*px*1.17+6)
		words(Rect2(r.position.x,r.position.y+236,r.size.x,gain_h),gain,28,INK,true,0,3)
		used = r.position.y+236+gain_h
	# 卡底那截空着就画那地方的小景（场景地面那一条，淡一点）
	var scene_top: float = maxf(used+10,card_bottom-MINI_H-16)
	if card_bottom-16-scene_top >= MINI_MIN:
		mini_scene(str(place.get("place","")),Rect2(1310,scene_top,580,card_bottom-16-scene_top))

## 右栏卡底的小景：这个去处那张场景的地面一条（4K 里 y 700 起），按宽撑满、裁掉下面，留八成四。
const MINI_H := 166.0
const MINI_MIN := 90.0
const MINI_SRC := Rect2(0,700,3840,1100)
var _mini: Scenery = Scenery.new()

func mini_scene(place: String, area: Rect2) -> void:
	if place == "":
		return
	_mini.setup({"phase":"still","top":{"sky":0.0},"body":{"place":place,"late":false}},0)
	var path: String = "res://assets/art/scenes/v3/%s.png" % _mini.key.trim_suffix("-late")
	if _mini.key == "" or not PackedArt.exists(path):
		return
	var tex: Texture2D = Art.scene(path)
	if tex == null:
		return
	var src := Rect2(MINI_SRC.position,Vector2(MINI_SRC.size.x,MINI_SRC.size.x*area.size.y/area.size.x))
	draw_texture_rect_region(tex,area,src,Color(1,1,1,0.84))

func path(i: int, place: Dictionary) -> void:
	var cx: float = 16 + i*(CARD_W+12)
	var id: String = "path%d" % i
	var selected: bool = i == chosen
	var action: Dictionary = {"do":"go","i":int(place.i)}
	option(id)
	target(id,Rect2(cx,96,CARD_W,672),action)
	scene_art(i,place,cx)
	# 牌子（统筹 12-28 界面零件）：map-card-类别，选中换 -selected 并在说明行叠勾签；右上角是类别角标。
	var kind_key: String = card_kind(place)
	UI.draw(self,"map-card-%s%s" % [kind_key,"-selected" if selected else ""],Rect2(cx-5,415,CARD_W+10,358))
	UI.at(self,"map-mark-"+kind_key,Vector2(cx,420)+MARK_AT)
	words(Rect2(cx+16,422,CARD_W-24-MARK_ROOM,65),"%d   %s" % [i+1,place_title(place)],36,PAPER,true,0,2)
	var weight: String = str(place.get("weight",""))
	# 右端留给勾签。难度与限时签各有自己的位置，选中时也不挡字。
	var span: float = CARD_W-32
	if selected:
		var check := "map-chosen" if kind_key == "shop" else "map-wild-chosen"
		var check_w := UI.size(check).x
		UI.at(self,check,Vector2(cx+CARD_W-17-check_w*0.5,518))
		span -= check_w+8
	if weight != "":
		# 右上角已有战斗图标。三个难度的右边缘对齐，左边留给 Roadside fight。
		words(Rect2(cx+216,498,108,38),weight,24,PLUM if weight == "Hard" else INK,true,2)
		span = 194
	elif str(place.get("last","")) != "":
		# 第六轮试玩二 9：最后一步还摆着只开到今天的事，牌上写一句
		var tag := Rect2(cx+99,497,224,40)
		slab(tag,LIVE)
		words(tag.grow(-3),str(place.last),22,INK,true,1)
		span = 80
	var kind: String = KIND_NAMES.get(str(place.kind),str(place.kind))
	# 写了难度那张只写类别（路边战斗都在板缝，地名让给难度）
	var short_kind: bool = weight != "" or str(place.get("last","")) != ""   # 右边写了难度或「今天过了就没了」，只写类别
	var where: String = kind if short_kind else "%s · %s" % [kind,place_show(str(place.place))]
	var caption_h := 68.0 if width(_cut,where,30 if large else 24) > span else 38.0
	words(Rect2(cx+16,498,span,caption_h),where,24,PLUM,true,0,2)
	var gain: String = gain_line(place)
	var tall: bool = gain == ""
	# 下面那句（需要、奖励）占几行就让几行，介绍用剩下的高度
	var px: int = 30 if large else 24
	# 最下一行左边让开斜切角，右边让开折角；路边战斗把奖励物品的小图排在这一行右头
	var loot: Array = place.get("loot",[]) if kind_key == "wild" else []
	# 路边战斗的牌底两角斜切，左右各让 30；事件牌右下折角，右边让一点；店牌圆角，照旧
	var inset: Vector2 = GAIN_INSET.get(kind_key,Vector2(16,16))
	var gain_x: float = cx+inset.x
	var gain_w: float = CARD_W-inset.x-inset.y-loot.size()*PRIZE_STEP
	var gain_h: float = 0.0 if tall else wrap_text(_cut,gain,px,gain_w).size()*px*1.17
	if not tall and held.is_empty() and not delivering(place).is_empty():
		gain_h = 87.0   # 要交委托的牌底换成「交给……」那一格，那句需要／奖励不写，介绍多让出几行
	words(Rect2(cx+16,502+caption_h,CARD_W-32,762-gain_h-502-caption_h),str(place.line),28 if tall else 26,INK,false,0,6)
	if held.is_empty():
		if not delivery(place,cx):
			if not tall:
				words(Rect2(gain_x,764-gain_h,gain_w,gain_h),gain,24,INK,true,0,3)
	for j: int in loot.size():
		var c := Vector2(cx+CARD_W-inset.y-(loot.size()-j-0.5)*PRIZE_STEP,764-maxf(gain_h,PRIZE_STEP)*0.5)
		UI.draw(self,"map-prize",Rect2(c-Vector2(26,26),Vector2(52,52)))
		item(loot[j],Rect2(c-Vector2(21,21),Vector2(42,42)))

## 牌子零件的类别名：店、事件、路边战斗。
static func card_kind(place: Dictionary) -> String:
	match str(place.kind):
		KIND_SHOP: return "shop"
		KIND_WILD: return "wild"
	return "event"

const GAIN_INSET := {"wild":Vector2(30,30)}   # 牌底那行左右各让多少：路边战斗两角斜切；事件牌折角只占最底下一小角，跟店牌一样留 16
const PRIZE_STEP := 58.0            # 奖励小图一格
const STAGE_VEIL := 0.79
const KEEPER_SPAN := {"倒倒":180.0}  # 倒倒的提手高，缩一号才全在店棚里            # 场景上盖一层纸色，剩两成
const MARK_AT := Vector2(368,32)     # 角标中心，相对牌子内容原点
const MARK_ROOM := 56.0              # 名字给角标让出的宽
const PLANK_Y := 381.0               # 小摊板（含透明边）上沿；人和东西的脚落在 FEET_Y
const FEET_Y := 390.0

## 牌顶那块地方：小摊板在脚下；店是店棚＋店主＋店前两枚币，事件是当事居民＋话框，路边战斗是野物＋草丛＋奖励。
## 零件按第一列的参考位置给，整组平移到本列（列中心 = 牌子中线）。
func scene_art(i: int, place: Dictionary, cx: float) -> void:
	var ax: float = cx+CARD_W*0.5
	var dx: float = ax-220.5
	var who: String = str(place.get("who",""))
	var has_who: bool = who != "" and who != "<null>" and str(place.kind) != KIND_WILD
	match card_kind(place):
		"shop":
			UI.draw(self,"map-stall",Rect2(UI.rect("map-stall").position+Vector2(dx,0),UI.size("map-stall")))
			if has_who:
				standing(who,ax,FEET_Y,KEEPER_SPAN.get(who,250.0),mood(place))
			UI.at(self,"map-change",Vector2(ax+129.5,368))
		"wild":
			UI.at(self,"map-grass",Vector2(ax+123.5,385))
			draw_set_transform(margin+Vector2(ax-137.5,FEET_Y-6),0,Vector2(0.6,0.6))
			UI.at(self,"map-grass",Vector2.ZERO)
			draw_set_transform(margin)
			if not wild_standing(str(place.get("name","")),Vector2(ax,FEET_Y),230):
				weeds(Vector2(ax-160,FEET_Y-150))
		_:
			if has_who:
				standing(who,ax,FEET_Y,260,"idle")
				UI.at(self,"map-speech",Vector2(ax+74,165))
			else:
				world.landmark(self,Vector2(ax-188,FEET_Y-12))
	UI.draw(self,"map-plank",Rect2(ax-190.5,PLANK_Y,381,42))

## 这张牌上要交的那份委托（没有返回空）。
func delivering(place: Dictionary) -> Dictionary:
	if not bool(place.get("deliver",false)):
		return {}
	for q: Dictionary in quests:
		if q.get("want","") != place.who and not (q.get("want") == "任选" and place.who == ""):
			continue
		if str(place.name).begins_with("Deliver: ") and place.name != "Deliver: "+str(q.name):
			continue
		return q
	return {}

func delivery(place: Dictionary, x: float) -> bool:
	var q: Dictionary = delivering(place)
	if q.is_empty():
		return false
	var r := Rect2(x+16,682,CARD_W-16-28,74)   # 送委托只在事件牌上：右边让开折角
	draw_rect(r,PLUM,false,3)
	var label: String = "For %s · %s" % [with_role(str(q.want)),q.name]
	words(r.grow(-3),label,26,PLUM,false,1,2)
	return true

func weeds(p: Vector2) -> void:
	shape([124,158,79,90,33,80,74,75,98,89,62,21,108,76,127,132,159,65,147,146,211,96,156,159],GREEN,p)
	shape([130,153,101,44,79,12,52,6,75,-10,107,5,112,25,105,39,138,135,165,42,153,24,184,-23,205,-19,204,7,175,40,143,159],INK,p)
	shape([87,0,101,12,91,10],PAPER,p)
