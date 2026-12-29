extends "res://src/view/screens/workbench.gd"

var selected: int = 0
var inspected: int = -1
# 这一趟进的是哪家店（第几天、第几步、店主）。头一次进来不默认选中货，免得从路口连点「前往」就买下第一件。
var _visit: String = ""
# 购买时没有 uid。等本次买入回传的新视图后，再用它给的 uid 完成指定落点。
var delivery: Dictionary = {}

func show_error(why: String) -> void:
	delivery = {}
	super.show_error(why)

func deliver(request: Dictionary, snapshot: Dictionary) -> void:
	if not is_inside_tree() or not is_same(snapshot,view) or int(request.i) >= body.goods.size():
		return
	var g: Dictionary = body.goods[request.i]
	if not g.sold or g.card.id != request.id:
		return
	var other: Dictionary = {}
	var added: Dictionary = {}
	for c: Dictionary in rack.owners:
		if c.uid == request.get("twin",-1):
			other = c
		if c.id == request.id and int(c.tier) == request.tier and not request.owned.has(c.uid):
			added = c
	if added.is_empty():
		return
	if not other.is_empty():
		compare(added,other)
	elif int(added.cell) != request.cell:
		if request.cell == 0 and can("bag"):
			send({"do":"bag","uid":int(added.uid)})
		elif request.cell > 0 and can("move") and rack.why_at(added,request.cell) == "":
			send({"do":"move","uid":int(added.uid),"cell":request.cell})

func remember_drop(cell: int, twin: int = -1) -> void:
	var owned: Array[int] = []
	for c: Dictionary in rack.owners:
		owned.append(int(c.uid))
	delivery = {"i":int(held.action.i),"id":held.card.id,"tier":int(held.card.tier),"cell":cell,"owned":owned,"twin":twin}

func reset_page() -> void:
	super.reset_page()
	if not delivery.is_empty():
		deliver.call_deferred(delivery,view)
		delivery = {}
	# 审查四 13：任何时候回到商店都不默认选中；只留玩家自己刚点过、还没卖掉的那件。
	# 「哪一趟」带上这一局的种子和货，换一局、刷新过都算新的一趟。
	var kept: int = selected
	selected = -1
	inspected = -1
	var visit: String = "%s/%d/%d/%s/%s" % [str(top.get("seed",top.get("run",""))),int(top.get("day",0)),int(top.get("step",0)),
		str(body.get("who","")),",".join(body.goods.map(func(g: Dictionary) -> String: return str(g.card.get("id",""))))]
	if visit != _visit:
		_visit = visit
		_picked = ""
		return
	if kept >= 0 and kept < body.goods.size() and not body.goods[kept].sold and str(body.goods[kept].card.get("id","")) == _picked:
		selected = kept
		inspected = kept

## 玩家点过的那件（货的 id）：只有它能在回到商店时留着选中。
var _picked: String = ""
func pick_good(i: int) -> void:
	selected = i
	inspected = i
	_picked = str(body.goods[i].card.get("id",""))

func paint() -> void:
	header()
	side_panel()
	# 场景区左边：上面一排五件货（高卡），下面店主和它的话（对话框）；右边说明栏和按钮（16）。
	var pitch: float = 1250.0/maxi(body.goods.size(),1)
	if not selling_drag():   # 拖着自己的物品时货架整片换成卖区，不画货（第六轮试玩二 3）
		bays(pitch)
		for i: int in body.goods.size():
			goods(i,body.goods[i],Rect2(16+i*pitch,100,pitch-14,400))
	actions()
	if not guiding():
		# 店主放大到约两倍（统筹 12-27），站在柜台里、话框左边，名字贴脚下
		UI.put(self,"shop-counter")
		standing(body.who,150,728,230,mood(body))
		words(Rect2(10,730,280,40),with_role(str(body.who)),24,PLUM,true,1)
		if str(body.get("trait","")) != "":   # 这家店的特色，写在店主名字旁边
			words(Rect2(320,694,940,32),str(body.trait),24,GREEN,true,0)
		if held.is_empty() and str(body.line) != "":
			var bubble := Rect2(320,540,940,150)
			UI.put(self,"shop-dialog")   # 话框零件自带朝店主的尖
			words(bubble.grow(-20),str(body.line),30,INK,false,0,3)
	money_hint(L.MONEY)
	sell_zone()
	paint_shelf()

## 第六轮试玩二 3：拿着自己的物品时，整片货架变成「放这里卖掉，得 N 金币」，松手就卖（三四级、里面装着东西的再问一下）。
## 点物品再点「出售」的老办法照旧。
const SELL_AREA := Rect2(16,100,1236,400)
## 只在真拖着自己的物品时：点一下拿起来再去点货看说明，不能误卖
func selling_drag() -> bool:
	return not held.is_empty() and dragged and not held.id.begins_with("good") and can("sell") and overlay == ""

func sell_zone() -> void:
	if not selling_drag():
		return
	var hot: bool = SELL_AREA.has_point(pointer) and not keyboard
	slab(SELL_AREA,LIVE.lerp(PAPER,0.55) if hot else BASE)
	draw_rect(SELL_AREA.grow(-4),LIVE if hot else PLUM,false,8 if hot else 5)
	# 手里那件跟着指针走：字挪到框的上沿或下沿，挑离指针远的那边，不被盖住
	var top_edge: bool = pointer.y > SELL_AREA.get_center().y or keyboard
	var line := Rect2(SELL_AREA.position.x+40,SELL_AREA.position.y+16 if top_edge else SELL_AREA.end.y-96,SELL_AREA.size.x-80,80)
	words(line,"Drop to sell for "+Cut.coin_text(int(held.card.get("sell",0))),56 if hot else 46,INK,true,1)
	target("sell_zone",SELL_AREA,{},"",{})

## 卖之前要再问一下的：三级、四级，或者里面装着东西。
static func sell_asks(card: Dictionary) -> String:
	var belly: Variant = card.get("belly")
	if belly is Dictionary and str(belly.get("name","")) != "":
		return " holds %s" % belly.name
	if int(card.get("tier",0)) >= 2:
		return " is level %d" % (int(card.tier)+1)
	return ""

func default_reading() -> Dictionary:
	if overlay == "" and not body.goods.is_empty() and selected >= 0:
		return body.goods[selected].card
	return super.default_reading()

func buy_reason(g: Dictionary, index: int) -> String:
	var why: String = _buy_reason(g,index)
	if why.contains("Not enough coins.") and short_of(g) > 0:
		return "Need %d more." % short_of(g)   # 第五轮 4：写明差几个
	return why

func _buy_reason(g: Dictionary, index: int) -> String:
	if g.sold:
		return "Sold"
	if g.get("lock",false):
		return "Locked"
	# 同时缺钱、缺空位时，价签、悬停和提交都采用流程层选出的原因。
	if can("buy") and (not rack.has_room(g.card) or g.price > spendable() or not g.get("ok",true)):
		var preview: Dictionary = changes.request({"do":"buy","i":index})
		if not preview.is_empty():
			return "" if preview.ok else str(preview.error)
	if g.get("why","") != "":
		return str(g.why)
	if not can("buy") or not g.get("ok",true):
		return "Can't buy."
	if g.price > spendable():
		return "Not enough coins."
	if not rack.has_room(g.card):
		return "No room."
	return ""

## 一件货一张高卡：上面是图（左上类型图标，右上缺陷），下面依次写名字、类型和等级、价钱。
## 还差几个金币（买不起时写在价钱旁边、「购买」上）；够了是 0。
func short_of(g: Dictionary) -> int:
	return maxi(0,int(g.price)-spendable())

## 货架（统筹 12-28 界面零件）：五件货用整架 shop-shelf，别的件数每件一格 shop-bay（九宫格拉到这一格宽）。
const BAY_TOP := 91.0
const BAY_H := 239.0
const PRICE_Y := 461.0                         # 价签锚点（中心）的高
const PRICE_TILT := [-2.0,2.0,-2.0,1.5,-2.0]   # 一排价签各歪一点（度）

func bays(pitch: float) -> void:
	var n: int = body.goods.size()
	if n == 5:
		UI.put(self,"shop-shelf")
		return
	for i: int in n:
		var cx: float = 16+i*pitch+(pitch-14)*0.5
		UI.draw(self,"shop-bay",Rect2(cx-(pitch+13)*0.5,BAY_TOP,pitch+13,BAY_H))

func goods(i: int, g: Dictionary, r: Rect2) -> void:
	var id: String = "good%d" % i
	var reason: String = buy_reason(g,i)
	var card: Dictionary = g.card
	var cx: float = r.get_center().x
	if g.sold:
		# 第五轮 4：买走的挂「已买走」牌（零件自带字），下面名字价签那块换成空位虚线
		draw_line(Vector2(cx,116),Vector2(cx,192),INK,5)
		var sign := Rect2(cx-90,188,180,67)
		slab(sign,INK)
		slab(sign.grow(-5),BASE)
		words(sign,"Sold",38,PLUM,true,1)
		UI.at(self,"shop-empty",Vector2(cx,417))
		target(id,r,{"do":"buy","i":i},"Sold",card,false)
		return
	if selected == i:
		draw_rect(Rect2(r.position.x+10,112,r.size.x-20,184),Color(GREEN,0.22))
	# 货的图落在格子里，底对齐搁板（y 294）
	var art := Rect2(r.position.x+14,116,r.size.x-28,178)
	var top_tags: bool = card.get("flaw") is Dictionary or bool(g.get("half",false))
	var twin: bool = can_merge_with_owned(card)
	var shown: Dictionary = card.duplicate()
	shown["hide_tier"] = true
	shown["hide_flaw"] = true
	# 图撑满自己的图框（留一成边），左上「半价」、右上「缺陷」、下面「能合成升级」各让一条，不压图
	item(shown,art.grow_individual(0,-44 if top_tags else 0,0,-46 if twin else 0),false,-1,true)
	goods_tags(g,card,art,r,twin)
	words(Rect2(r.position.x+10,r.position.y+226,r.size.x-20,56),str(card.get("name","")),32,INK,true,1)
	kind_line(card,Rect2(r.position.x+4,r.position.y+282,r.size.x-8,40))
	price_tag(i,g,Vector2(cx,PRICE_Y))
	option(id)
	target(id,r,{"do":"buy","i":i},reason,card,true)

## 价签：常价 price-normal；买不起 price-short（价钱在上、差几个在下）；折价 price-sale（左边划掉的标价、右边实付）。
## 价签图绕锚点歪一点，字不歪。
func price_tag(i: int, g: Dictionary, c: Vector2) -> void:
	var listed: int = int(g.get("list_price",g.price))
	if bool(g.get("half",false)) and listed == int(g.price):
		listed = int(g.price)*2   # 半价：没给标价就按两倍写原价
	var short: int = short_of(g)
	var shorting: bool = short > 0 and can("buy")
	var sale: bool = listed != int(g.price)
	var kind: String = "price-short" if shorting else ("price-sale" if sale else "price-normal")   # 又折价又买不起：用高一点的差价签放三样
	UI.turned(self,kind,c,deg_to_rad(float(PRICE_TILT[i % PRICE_TILT.size()])),Transform2D(0.0,margin))
	# 折价：划掉的标价缩小放左边、划一道；现价和差价挪到右边那栏（统筹 12-28）
	var col: Rect2 = Rect2(c.x+35-62,0,124,0) if sale else Rect2(c.x+9-80,0,160,0)
	var paid := Rect2(col.position.x,c.y-30,col.size.x,60)
	if shorting:
		paid = Rect2(col.position.x,c.y-18-20,col.size.x,40)
		words(Rect2(col.position.x,c.y+18-17,col.size.x,34),"Need %d" % short,24,PLUM,true,1)
	if sale:
		var old := Rect2(c.x-74,c.y-(34 if shorting else 16),52,32)
		words(old,str(listed),24,PLUM,false,1)
		var w: float = width(_body,str(listed),30 if large else 24)
		draw_line(Vector2(old.get_center().x-w*0.5-4,old.get_center().y+1),Vector2(old.get_center().x+w*0.5+4,old.get_center().y-1),PLUM,2)
	words(paid,Cut.coin_text(int(g.price)),34,INK,true,1)

## 跟我架上、背包里某件一样（同名同级）：标「能合成升级」。合成还没开（第 1 天，can 里没有 merge）就不标。
func can_merge_with_owned(card: Dictionary) -> bool:
	if not can("merge"):
		return false
	var owned: Array = view.get("shelf",{}).get("items",[])+view.get("bag",{}).get("items",[])
	return owned.any(func(c: Dictionary) -> bool: return c.get("id") == card.get("id") and int(c.get("tier",0)) == int(card.get("tier",0)))

## 图框上的小签：右上缺陷、左上半价、下沿能合成升级。都画在图让出来的条里。
func goods_tags(g: Dictionary, card: Dictionary, art: Rect2, r: Rect2, twin: bool) -> void:
	if card.get("flaw") is Dictionary:
		var label := Rect2(r.end.x-120,r.position.y+8,112,40)
		draw_rect(label,PLUM)
		mark("flaws",card.flaw,Rect2(label.position+Vector2(4,3),Vector2(34,34)),true)
		tip(label,"Flaw · "+str(card.flaw.get("name","")),str(card.flaw.get("clause","")))
		words(Rect2(label.position+Vector2(40,0),Vector2(70,40)),"Flaw",22,PAPER,false,1)
	if bool(g.get("half",false)):
		var half_tag := Rect2(r.position.x+8,r.position.y+8,84,40)
		draw_rect(half_tag,LIVE)
		words(half_tag,"Half",24,INK,true,1)
	if twin:
		# 升级签底（自带向上的图标），字排在图标右边
		var tag_twin := Rect2(art.get_center().x-102,art.end.y-44,204,46)
		UI.draw(self,"shop-twin-base",tag_twin)
		words(tag_twin.grow_individual(-44,0,-8,0),"Merge",24,PAPER,true,1)

## 第二行：类型图标 + 「滚球 · 1 格 · 1 级」。占几格用字说，图都一样大（图鉴同一句）。
func kind_line(card: Dictionary, box: Rect2) -> void:
	var family: String = str(card.get("fam",""))
	var px: int = 30 if large else 24
	var icon: float = 30.0
	var kind: String = fit_line(Copy.kind_text(card),24,box.size.x-icon)
	if width(_body,kind,px) > box.size.x-icon:
		icon = 0.0   # 大字号连图标放不下：只留字
		kind = fit_line(Copy.kind_text(card),24,box.size.x)
	if width(_body,kind,px) > box.size.x:
		kind = "%s · %d · L%d" % [Copy.family_name(family),int(card.cells),int(card.tier)+1]
	var kw: float = minf(box.size.x-4,width(_body,kind,px))
	var kx: float = maxf(box.position.x,box.get_center().x-(kw+icon)*0.5)
	if icon > 0:
		mark("families",family,Rect2(kx,box.position.y+6,26,26),false)
	words(Rect2(kx+icon,box.position.y,kw+4,box.size.y),kind,24,PLUM,false,0)

func actions() -> void:
	var buyable: bool = false
	var buy_label: String = ""
	var reason: String = ""
	if selected < 0:
		buy_label = "Buy"
		reason = "Pick an item."
		if peek == null or not peek.visible:
			# 还没点货：钉扣说明卡里一句「点一件物品看说明」、一道分隔线、一只放大镜
			UI.draw(self,"info-frame",Rect2(1297,91,606,L.SECOND[0].position.y-91-15))
			words(Rect2(L.READ.position.x,L.READ.position.y+20,L.READ.size.x,60),"Pick an item for details.",32,PLUM,false,1)
			UI.draw(self,"info-rule",Rect2(1324,198,556,8))
			UI.put(self,"shop-lens-egg")
	elif not body.goods.is_empty():
		var g: Dictionary = body.goods[selected]
		if changes.query.is_valid() and not g.sold:
			changes.request({"do":"buy","i":selected})   # 点选了一件就先算好买下会怎样，右侧卡和主按钮用同一份
		reason = buy_reason(g,selected)
		buyable = reason == ""
		buy_label = "Buy %s  %s" % [g.card.name,Cut.coin_text(g.price)]
	# 重看能不能点只听骨架的 reroll_ok / reroll_why；白送的重看价是 0。
	var reroll: String = ""
	if not can("reroll"):
		reroll = "Can't reroll."
	elif not bool(body.get("reroll_ok",spendable() >= int(body.reroll))):
		reroll = str(body.get("reroll_why","")) if str(body.get("reroll_why","")) != "" else "Not enough coins."
	var cost: String = "Free" if int(body.reroll) == 0 else Cut.coin_text(int(body.reroll))
	var short: String = reroll.get_slice(" (",0).strip_edges() if reroll != "" else ""
	var services: PackedStringArray = []
	if not body.get("parts",[]).is_empty():
		services.append("Part")
	if not service("swap").is_empty() or not service("scrap").is_empty():
		services.append("Swap parts")
	if not service("unflaw").is_empty():
		services.append("Fix flaw")
	# 主人 12-27：按钮位置固定，买不起也不让「离开」挪到「购买」的位置上（连点会误走）。
	# 主按钮永远是「购买」，买不了就灰掉写原因；副按钮依次是刷新、离开、服务。
	if buy_label == "":
		buy_label = "Buy"
		reason = "Sold out"
	primary_button("buy",buy_label,{"do":"buy","i":selected},reason)
	# 第六轮试玩一 7：各家店「离开」都在同一处（这一排最右那格），有没有服务都不挪；服务放中间那格
	row_button(0,3,"reroll","Reroll  "+cost,{"do":"reroll"},short)
	if short != reroll:
		zones[zones.size()-1].why = reroll
	if not services.is_empty():
		# 并排的窄按钮放不下三样的名字：一样就写那一样，多样写「改装和修理」，点开再分
		row_button(1,3,"service",services[0] if services.size() == 1 else "Workshop",{})
	row_button(2,3,"leave","Leave",{"do":"leave"})

func hover_action(z: Dictionary, card: Dictionary) -> Dictionary:
	if str(z.get("id","")) == "sell_zone" and not card.is_empty():
		return {"do":"sell","uid":int(card.uid)}
	if held.is_empty() and z.get("id","") == "good%d" % inspected:
		return {}
	return super.hover_action(z,card)

var _buy_locked: bool = false
var _buy_token: int = 0
const BUY_LOCK := 0.6

func trigger(id: String) -> void:
	# 17：买下以后同一位置 0.6 秒内不接第二下（连点会把下一件也买了）。按场景树的计时，跟换屏那 0.4 秒一样。
	if id == "buy" and overlay == "" and held.is_empty():
		if _buy_locked:
			return
		if zone("buy").get("why","") == "" and is_inside_tree():
			_buy_locked = true
			_buy_token += 1
			var token: int = _buy_token
			get_tree().create_timer(BUY_LOCK).timeout.connect(func() -> void:
				if token == _buy_token:
					_buy_locked = false)
	# 货架点一次只看，真正买入只认价签旁的买键，或从货架拖到落点。
	if overlay == "" and held.is_empty() and id.begins_with("good"):
		var z: Dictionary = zone(id)
		if not z.is_empty():
			pick_good(int(z.action.i))
			queue_redraw()
		return
	if overlay == "" and id in ["leave","pause","reroll","service","tonight","quests","buy"]:
		held = {}
		pressed = {}
		dragged = false
		message = ""
	super.trigger(id)

func click(down: bool) -> void:
	# 买不了的货（钱不够、没空格）点一下也算选中：右侧看它的卡，「购买」灰着写原因
	if down and overlay == "" and held.is_empty():
		var z: Dictionary = hit(pointer)
		if z.get("id","").begins_with("good") and z.get("why","") != "":
			pick_good(int(z.action.i))
	var finish_drag: bool = not down and dragged and overlay == ""
	super.click(down)
	# 拖到无效格也要收手，下一次点击直接作用于按钮。
	if finish_drag and not held.is_empty():
		held = {}
		queue_redraw()

func key(code: Key) -> bool:
	if code == KEY_G and overlay == "" and held.is_empty() and focus_id.begins_with("good"):
		var z: Dictionary = zone(focus_id)
		if not z.is_empty() and z.why == "":
			take(z)
		elif not z.is_empty():
			show_error(z.why)
		return true
	if code == KEY_R and overlay == "" and held.is_empty():
		trigger("reroll")
		return true
	return super.key(code)

## 17：鼠标停在别的货上只临时看它的卡，「购买」还是点选的那件。
func hover(_z: Dictionary) -> void:
	pass

func take(z: Dictionary) -> void:
	if z.id.begins_with("good"):
		pick_good(int(z.action.i))
		inspected = -1
	super.take(z)

func drop(z: Dictionary) -> void:
	if str(z.get("id","")) == "sell_zone" and not held.is_empty() and not held.id.begins_with("good"):
		var ask: String = sell_asks(held.card)
		if ask == "":
			send({"do":"sell","uid":int(held.card.uid)})
		else:
			# 手上留着这件，右边主按钮就是「出售，得 N 金币」，点它才卖
			show_error("%s%s. Click Sell to confirm." % [held.card.name,ask])
		return
	if overlay == "swap" or not held.id.begins_with("good"):
		super.drop(z)
		return
	var action: Dictionary = held.action.duplicate()
	var dest: Dictionary = z.get("action",{})
	if dest.has("cell"):
		var at: int = rack.fit_at(held.card,int(dest.cell))   # 拖到能容下它的几格里任何一格都算（第五轮 15）
		var why: String = rack.why_at(held.card,at)
		if why != "":
			put_back(why)
			return
		remember_drop(at)
	elif dest.has("bag"):
		remember_drop(0)
	elif z.get("id","").begins_with("own") and can("merge") and rack.twin(held.card,z.card):
		remember_drop(-1,int(z.card.uid))
	elif z.get("id","") != "buy":
		held = {}
		if not z.is_empty() and z.id != "leave":
			show_error("Pick an empty slot.")
		return
	send(action)

func activate(z: Dictionary) -> void:
	if z.id == "service":
		open_panel("service")
	else:
		super.activate(z)

func paint_overlay() -> void:
	if overlay == "service":
		service_menu()
	else:
		super.paint_overlay()

func service_menu() -> void:
	popup(Rect2(125,56,1670,929),"Flip's parts",44)
	for i: int in body.get("parts",[]).size():
		var part: Dictionary = body.parts[i]
		var y: float = 267+i*121
		var why: String = str(part.get("why",""))
		if part.get("sold",false):
			why = "Sold"
		elif view.bag.get("loose",[]).size() >= view.bag.get("loose_max",6):
			why = "No room for parts."
		elif why == "" and spendable() < part.price:
			why = "Not enough coins."
		slab(Rect2(191,y,1220,99),INK)   # 原来绿紫隔行没有含义，统一墨底
		# 每个配件：图标加名字（悬停看名字和效果）
		var icon := Rect2(205,y+10,79,79)
		if mark("parts",part.get("id",part.name),icon,true):
			tip(icon,"Part · "+str(part.name),str(part.text))
		words(Rect2(296,y,224,99),part.name,36,PAPER,true)
		# 第六轮试玩二 4：装上去另要钱，买之前写清楚「买 N，装上再付 M」（写成「买 3 ＋ 安装 3」会以为一下付 6，第八轮试玩）；钱只够买不够装，按钮下写明
		var fit: int = install_price(part)
		words(Rect2(528,y,841,99),part.text,28,PAPER,false,0,2)
		var label: String = "Buy %d, fit later for %d" % [int(part.price),fit] if fit > 0 else "Buy · "+Cut.coin_text(int(part.price))
		if why == "" and fit > 0 and spendable() < int(part.price)+fit:
			why = "Need %d more to fit it today." % (int(part.price)+fit-spendable())
			button("part%d" % i,Rect2(1432,y,292,101),label,{"do":"buy","part":int(part.get("i",i))},false,"",26)
			words(Rect2(1432,y+101,292,22),why,20,LIVE,true,1)
		else:
			button("part%d" % i,Rect2(1432,y,292,101),label,{"do":"buy","part":int(part.get("i",i))},false,why,26)
	if body.get("service") != null:
		service_buttons()
	button("back",Rect2(698,844,506,88),"Back",{},true)

## 这个配件装上去要多少：衬（lining）走「加成配件」那一项，其余口、底走「改装」。没有这项服务给 0。
func install_price(part: Dictionary) -> int:
	var svc: Dictionary = service("lining" if str(part.get("slot","")) == "lining" else "swap")
	return int(svc.get("price",0)) if not svc.is_empty() else 0

func service_buttons() -> void:
	var labels := {"swap":"Swap parts","scrap":"Remove","unflaw":"Fix flaw"}
	var ids: Array[String] = []
	for key: String in labels:
		if not service(key).is_empty():
			ids.append(key)
	if ids.is_empty():
		return
	var pitch: float = 1557.0/ids.size()
	for i: int in ids.size():
		var id: String = ids[i]
		var svc: Dictionary = service(id)
		if svc.is_empty():
			continue
		var why: String = "" if svc.ok else str(svc.why)
		if why == "" and spendable() < svc.price:
			why = "Not enough coins."
		if why == "" and rack.owners.size() < (2 if id == "swap" else 1):
			why = "No items fit."
		var label: String = "%s  %s" % [labels[id],Cut.coin_text(svc.price)]
		button(id,Rect2(195+pitch*i,677,pitch-31,114),label,{},false,why)
