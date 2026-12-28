extends "res://src/view/screens/workbench.gd"

## 契约四 map 的 options[].kind 是内部编码（摊子、小板、事），不给玩家看；玩家看到的是 KIND_NAMES。
const KIND_SHOP := "\u644a\u5b50"
const KIND_WILD := "\u5c0f\u677f"
const KIND_NAMES := {KIND_SHOP:"商店",KIND_WILD:"路边战斗","事":"事件"}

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

## 路口卡片上方只画那地方的样子，不画悬着的居民（缩小以后站不到板上，像挂在半空）。
var _scenery_only: bool = false

func standing(who: String, x: float, y: float, span: float, state: String = "idle") -> void:
	if _scenery_only:
		return
	super.standing(who,x,y,span,state)

## 卡片标题：摊子写「……的商店」。
static func place_title(place: Dictionary) -> String:
	var name: String = str(place.name)
	if str(place.kind) == KIND_SHOP:
		return shop_name(show_of(str(place.who))) if str(place.get("who","")) != "" else shop_name(name.trim_suffix("的摊").trim_suffix("的商店"))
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
			return r if r.begins_with("赢") else "赢了能得到："+r
		_:
			# 要你拿出什么（need，骨架已写成「需要：……」）在前，奖励在后；奖励空串不画
			var parts := PackedStringArray()
			if str(place.get("need","")) != "":
				parts.append(str(place.need))
			if str(place.get("reward","")) != "":
				var reward: String = str(place.reward)
				# 骨架有时自己写好了开头（「可能得到：」「送到后得」），再加「奖励：」就重了
				var own_head: bool = reward.begins_with("可能得到") or reward.begins_with("送到后得")
				parts.append(reward if own_head else "奖励："+reward)
			return "\n".join(parts)

func paint() -> void:
	if not held.is_empty():
		organize()
		return
	paper()
	world.paint_sky(self,margin,1.0)
	header()
	side_panel()
	for i: int in body.options.size():
		path(i,body.options[i])
	destination_note()
	if chosen >= 0 and chosen < body.options.size():
		primary_button("go","前往",{"do":"go","i":int(body.options[chosen].i)})
	var n: int = 2 if not quests.is_empty() else 1
	row_button(0,n,"tonight","看今晚的对手",{})
	if not quests.is_empty():
		row_button(1,n,"quests","委托  %d" % quests.size(),{})
	paint_shelf()

func hit(pos: Vector2) -> Dictionary:
	var direct: Dictionary = super.hit(pos)
	return direct

## 16：三个去处排在场景区左边三分之二，一张卡一个去处：上面是那里的样子（原画按 0.7 缩），下面是牌子。
const CARD_W := 408.0
const ART_K := 0.5

## 右边说明栏：选中的去处是什么、去了能得到什么。
func destination_note() -> void:
	if chosen < 0 or chosen >= body.options.size():
		return
	var place: Dictionary = body.options[chosen]
	var kind: String = KIND_NAMES.get(str(place.kind),str(place.kind))
	var r: Rect2 = L.READ
	words(Rect2(r.position.x,r.position.y,r.size.x,60),place_title(place),40,INK,true)
	words(Rect2(r.position.x,r.position.y+62,r.size.x,40),"%s · 地点：%s · %s" % [kind,place_show(str(place.place)),with_role(str(place.who))],26,PLUM,false)
	# 商店没有「去了能得到什么」那句，介绍用大一号写满下面
	var gain: String = gain_line(place)
	if gain == "":
		words(Rect2(r.position.x,r.position.y+108,r.size.x,r.size.y-108),str(place.line),32,INK,false,0,5)
	else:
		words(Rect2(r.position.x,r.position.y+108,r.size.x,120),str(place.line),27,INK,false,0,4)
		words(Rect2(r.position.x,r.position.y+236,r.size.x,64),gain,28,INK,true,0,2)

func path(i: int, place: Dictionary) -> void:
	var cx: float = 16 + i*(CARD_W+12)
	var id: String = "path%d" % i
	var selected: bool = i == chosen
	var action: Dictionary = {"do":"go","i":int(place.i)}
	option(id)
	target(id,Rect2(cx,96,CARD_W,672),action)
	# 那里的样子：原来按 582 宽画的一套，整体缩到这张卡里。
	var x0: float = 45 + i*619
	var y: float = [378,404,391][i]
	var tilt: float = [31,-36,22][i]
	# 图和卡片同宽、底边对齐：原画的 x0..x0+582 正好落进这张卡，底边（板下沿）对到卡片上沿。
	# 第二个摊的店主挂在摊棚右边，原画往右伸得多，往左挪一点，不伸进隔壁那栏。
	var shift: float = [0.0,-46.0,0.0][i]
	var origin := Vector2(cx+(CARD_W-700*ART_K)*0.5+60*ART_K+shift,412)-Vector2(x0,y+56)*ART_K
	draw_set_transform(margin+origin,0,Vector2(ART_K,ART_K))
	_scenery_only = true
	# 店的牌用店主本人、事件的牌用当事居民的平常态立绘，站在牌顶那块小板上；没有居民的才用场景地标（统筹 12-27）
	var who: String = str(place.get("who",""))
	var has_who: bool = who != "" and who != "<null>" and str(place.kind) != KIND_WILD
	var landmark: bool = not has_who and i == 0 and world.landmark(self,Vector2(x0+2,y+16))
	var wild_drawn: bool = false
	if str(place.kind) == KIND_WILD and not landmark:
		_scenery_only = false
		wild_drawn = wild_standing(str(place.get("name","")),Vector2(x0+292,y+tilt*0.5+4),230)
		_scenery_only = true
		if not wild_drawn:
			weeds(Vector2(x0+66,y-144))
	elif not has_who and not landmark and str(place.kind) == KIND_SHOP:
		stall(Vector2(x0+45,y-233),place,i)
	shape([210,80,279,17,320,15,389,84],INK,Vector2(x0,y))
	beam(Rect2(x0,y,581,49),tilt)
	_scenery_only = false
	if has_who:
		standing(who,x0+292,y+tilt*0.5+4,300,"idle")
	draw_set_transform(margin)
	if str(place.kind) == KIND_WILD:
		for j: int in place.get("loot",[]).size():
			var drop_card: Dictionary = place.loot[j]
			item(drop_card,Rect2(origin+Vector2(x0+258+j*127,y-111)*ART_K,Vector2(126,124)*ART_K))
	# 牌子：只有名字那一条是能点的样子，其余直接写字。
	var ticket := Rect2(cx,420,CARD_W,348)
	# 选中：底色加粗描边，不用橙色（橙色只给主按钮）。
	draw_rect(ticket,PAPER.lerp(GREEN,0.18) if selected else PAPER)
	draw_rect(ticket,INK,false,8 if selected else 3)
	draw_rect(Rect2(cx,420,CARD_W,64),INK)
	words(Rect2(cx+16,422,CARD_W-24,60),"%d   %s" % [i+1,place_title(place)],36,PAPER,true)
	var weight: String = str(place.get("weight",""))
	var span: float = CARD_W-32
	if weight != "":
		# 路边战斗写难度（骨架给 简单 / 普通 / 困难）
		words(Rect2(cx+CARD_W-196,492,180,38),"难度："+weight,24,PLUM if weight == "困难" else INK,true,2)
		span = CARD_W-226
	elif str(place.get("last","")) != "":
		# 第六轮试玩二 9：最后一步还摆着只开到今天的事，牌上写一句
		var tag := Rect2(cx+CARD_W-232,490,216,40)
		slab(tag,LIVE)
		words(tag.grow(-3),str(place.last),22,INK,true,1)
		span = CARD_W-262
	var kind: String = KIND_NAMES.get(str(place.kind),str(place.kind))
	# 写了难度那张只写类别（路边战斗都在板缝，地名让给难度）
	var short_kind: bool = weight != "" or str(place.get("last","")) != ""   # 右边写了难度或「今天过了就没了」，只写类别
	words(Rect2(cx+16,492,span,38),kind if short_kind else "%s  ·  %s" % [kind,place_show(str(place.place))],24,PLUM,true)
	var gain: String = gain_line(place)
	var tall: bool = gain == ""
	# 下面那句（需要、奖励）占几行就让几行，介绍用剩下的高度
	var px: int = 30 if large else 24
	var gain_h: float = 0.0 if tall else wrap_text(_cut,gain,px,CARD_W-32).size()*px*1.17+6
	if not tall and held.is_empty() and bool(place.get("deliver",false)):
		gain_h = maxf(gain_h,70)
	words(Rect2(cx+16,532,CARD_W-32,762-gain_h-532),str(place.line),28 if tall else 26,INK,false,0,6)
	if held.is_empty():
		if not delivery(place,cx):
			if not tall:
				words(Rect2(cx+16,764-gain_h,CARD_W-32,gain_h),gain,24,INK,true,0,3)

func delivery(place: Dictionary, x: float) -> bool:
	if not bool(place.get("deliver",false)):
		return false
	for q: Dictionary in quests:
		if q.get("want","") != place.who:
			continue
		if str(place.name).begins_with("送") and place.name != "送"+str(q.name):
			continue
		var r := Rect2(x+12,700,CARD_W-24,56)
		draw_rect(r,PLUM,false,3)
		var label: String = "交给%s · %s" % [with_role(str(place.who)),q.name]
		if width(_body,label,30 if large else 26) > r.size.x-10:
			label = "交给%s" % with_role(str(place.who))   # 放不下就只写交给谁，交什么在委托页
		words(r.grow(-3),label,26,PLUM,false,1)
		return true
	return false

func stall(p: Vector2, place: Dictionary, i: int) -> void:
	var who: String = place.who
	if who == "倒倒":
		hanging(p,true,mood(place))
	elif who == "漏网" or who == "浅浅":
		fishing(p)
		standing(who,p.x+258,p.y+240,170,mood(place))
	elif who == "一堆":
		standing(who,p.x+239,p.y+228,258,mood(place))
	elif i == 1:
		hanging(p,false)
		standing(who,p.x+247,p.y+227,174,mood(place))
	elif i == 2:
		fishing(p)
		standing(who,p.x+258,p.y+242,164,mood(place))
	else:
		awning(p)
		standing(who,p.x+240,p.y+251,161,mood(place))

func hanging(p: Vector2, keeper: bool = true, state: String = "idle") -> void:
	shape([60,227,40,-26,72,-28,106,235],INK,p)
	shape([416,221,436,22,465,16,452,226],INK,p)
	beam(Rect2(p+Vector2(13,-12),Vector2(458,29)),36)
	draw_line(p+Vector2(89,39),p+Vector2(39,61),GREEN,12)
	draw_line(p+Vector2(435,62),p+Vector2(482,54),GREEN,11)
	if keeper:
		person("倒倒",Rect2(p+Vector2(146,6),Vector2(226,226)),state)

	# 路口卡片上不挂货：榔头、齿轮是商店里卖的，不挂在架子上，缩小后像飘在半空（主人 12-27）。
	if _scenery_only:
		return
	for j: int in 2:
		var x: int = 143+202*j
		draw_line(p+Vector2(x,18),p+Vector2(x,123-j*52),INK,8)
		item({"id":["langtou","qizi"][j],"name":["榔头","齿轮"][j]},
			Rect2(p+Vector2(x-57,112-j*52),Vector2(121,110)))

func fishing(p: Vector2) -> void:
	shape([29,267,119,6,150,15,72,263],INK,p)
	shape([399,270,318,-16,356,-28,450,275],INK,p)
	shape([91,79,108,43,149,55,131,89],GREEN,p)
	shape([331,60,314,20,362,19,371,52],PLUM,p)
	var rope := PackedVector2Array([p+Vector2(114,44),p+Vector2(198,90),p+Vector2(277,74),p+Vector2(343,23)])
	draw_polyline(rope,INK,10)
	for j: int in 6:
		var u: float = j/5.0
		var x: float = 125+u*214
		var y: float = 41+sin(u*PI)*55-u*11
		draw_polyline(PackedVector2Array([p+Vector2(x,y),p+Vector2(x-35,151),p+Vector2(x+8,203)]),GREEN,6)
		draw_line(p+Vector2(x,152),p+Vector2(x+39,200),INK,6)


func awning(p: Vector2) -> void:
	shape([43,251,49,69,84,72,85,257,44,258],INK,p)
	shape([389,262,390,72,424,64,434,269],INK,p)
	shape([0,75,117,0,342,9,490,93,455,137,355,96,279,132,155,90,42,121],INK,p)
	shape([41,124,117,0,163,2,154,91],GREEN,p)
	shape([236,6,301,6,356,95,279,132],GREEN,p)
	shape([73,52,147,23,108,44],PAPER,p)


func weeds(p: Vector2) -> void:
	shape([124,158,79,90,33,80,74,75,98,89,62,21,108,76,127,132,159,65,147,146,211,96,156,159],GREEN,p)
	shape([130,153,101,44,79,12,52,6,75,-10,107,5,112,25,105,39,138,135,165,42,153,24,184,-23,205,-19,204,7,175,40,143,159],INK,p)
	shape([87,0,101,12,91,10],PAPER,p)
