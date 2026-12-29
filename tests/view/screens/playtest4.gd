extends "res://tests/view/screens/round3.gd"
## 第四轮陌生玩家（17-playtest4.md）界面那半，派工信八条，号对号。

func run() -> void:
	for name: String in ["p1","p3","p4","p5","p6","p7","p8","r5","r11","r13"]:
		var before := failed
		await call(name)
		done.append(name+("" if failed == before else "✗"))
	print("PT4 ",done)
	print("PT4 PASS" if failed == 0 else "PT4 FAIL %d" % failed)
	quit(1 if failed else 0)

## 1. 名词解释：键盘、「下一页」、滚轮都能翻到全部条目；分类点一下跳过去；点空白不关页。
func p1() -> void:
	var page: Screen = await open("map")
	page.open_terms()
	await redraw(page)
	var book = page.book
	var seen := {}
	for i: int in book.order.size()+2:
		seen[book.current] = true
		page.key(KEY_DOWN)
	check(seen.size() == book.order.size(),"方向键只走到 %d / %d 条" % [seen.size(),book.order.size()])
	seen.clear()
	await redraw(page)
	for i: int in book.pages()+1:
		await redraw(page)
		for e: Dictionary in page.audit:
			if str(e.text) in book.words.values().map(func(w: Dictionary) -> String: return str(w.show)):
				seen[e.text] = true
		page.trigger("wpage_next")
	check(seen.size() == book.order.size(),"点「下一页」只看到 %d / %d 条" % [seen.size(),book.order.size()])
	var last: String = book.order.back()
	page.trigger("wgroup_"+book.group_of(last))
	await redraw(page)
	check(book.group_of(book.current) == book.group_of(last),"点分类没跳过去")
	page.point_at(Vector2(1800,1040))
	page.click(true)
	page.click(false)
	await redraw(page)
	check(page.overlay == "terms","点空白把名词解释关了")
	page.free()

## 3. 看今晚的对手：不弹整屏，照战前页画，右侧看卡，主按钮回到本页。
func p3() -> void:
	var page: Screen = await open("tonight")
	page.trigger("tonight")
	await redraw(page)
	check(page.overlay == "tonight" and page.full_panel(),"今晚的对手不是整页")
	check(not page.zone("foe0").is_empty(),"对手的架子没画出来")
	check(page.zone("back").rect == page.L.PRIMARY,"回去不在主按钮的位置")
	check(not page.audit.any(func(e: Dictionary) -> bool: return str(e.text).contains("住户")),"还写着「住户」")
	page.free()

## 4. 战前页：开始战斗上方写骨架给的「今晚要比对方重 N 才能装水」。
func p4() -> void:
	var page: Screen = await open("rack")
	check(page.audit.any(func(e: Dictionary) -> bool: return str(e.text).contains("to fill")),"战前页没写要比对方重多少")
	page.free()

## 5. 现在／之后只列变了的句子；做不成时按钮只写「合成升级」。
func p5() -> void:
	const Peek := preload("res://src/view/screens/peek.gd")
	var rows: Array[Dictionary] = Peek.diff_rows(["Every 3s: drop a 12 ball.","At the start: Speed up for 1s."] as Array[String],
		["Every 3s: drop a 17 ball.","At the start: Speed up for 1s."] as Array[String],true)
	# 第五轮 18：同一个效果只是数变了，写新的那句，不再写「不再：」
	check(rows.size() == 1 and rows[0].text.contains("17"),"没只列变了的句子 %s" % [rows])

## 6. 路口点已选中的卡不进去；双击才进去；买下后 0.6 秒内同一位置不接第二下；停在别的货上「购买」不变。
func p6() -> void:
	var page: Screen = await open("map")
	page.keyboard = false
	page.trigger("path1")
	page.set("_last_at",0)
	page.trigger("path1")
	check(sent.is_empty(),"点了已选中的卡就进去了")
	page.trigger("path1")
	check(sent == [{"do":"go","i":int(page.body.options[1].i)}],"双击没进去 %s" % [sent])
	page.free()
	page = await open("shop")
	page.trigger("good0")
	await redraw(page)
	page.point_at(page.zone("good2").rect.get_center())
	await redraw(page)
	check(int(page.zone("buy").action.get("i",-1)) == 0,"停在别的货上，购买换成了那件")
	page.trigger("buy")
	page.trigger("buy")
	check(sent.size() == 1,"0.6 秒内买了两次 %s" % [sent])
	page.free()

## 7. 卖掉的货不挂「能合成升级」；数字和单位不拆开。
func p7() -> void:
	var v: Dictionary = Samples.data("shop")
	var twin: Dictionary = v.body.goods[0].card.duplicate(true)
	twin.uid = 99
	v.shelf.items.append(twin)
	v.can.append("merge")
	v.body.goods[0].sold = true
	var page: Screen = await open(v)
	var sold_rect: Rect2 = page.zone("good0").rect   # 只看卖掉的那件；别的货跟架上一样时照样该标
	check(not page.audit.any(func(e: Dictionary) -> bool: return e.text == "Merge" and sold_rect.intersects(e.rect)),"卖掉的货还挂着能合成升级")
	for n: int in range(6,16):   # 第八轮试玩：「2 金币」整个不拆
		for row: String in page.wrap_text(page._body,"Win a Leaky Ball and 2 coins",24,24.0*n):
			check(not row.begins_with("oins") and not row.begins_with("coins") and not row.ends_with("2"),"「2 金币」被拆开了：" + row)
	for group: String in ["335 weight","+40 weight","-2.5 seconds","58% power"]:
		var phrase := "Add "+group+" to the other side."
		var limit: float = page.width(page._body,group,24)
		var rows: PackedStringArray = page.wrap_text(page._body,phrase,24,limit)
		check(group in rows and " ".join(rows) == phrase,"数字与单位拆开或漏字 %s" % [rows])
	var intact: PackedStringArray = page.wrap_text(page._body,"One Horseshoe",24,30)
	check(intact == PackedStringArray(["One","Horseshoe"]),"单词被拆开 %s" % [intact])
	page.free()

## 8. 店名、地名照剧情线的表。
func p8() -> void:
	const Press := preload("res://src/view/screens/press.gd")
	check(Press.shop_title("Parcel") == "Parcel's Shop","店名不是「包裹开的店」")
	check(Press.place_show("当中") == "Main Street","地名「当中」没换成「中街」")

## 审查四 5：第八晚战前页有当面交、委托、要比对方重多少。
func r5() -> void:
	var page: Screen = await open("rack-eight")
	check(not page.zone("deliver0").is_empty() and not page.zone("quests").is_empty(),"第八晚没有当面交或委托")
	check(page.audit.any(func(e: Dictionary) -> bool: return str(e.text).contains("pop a nail") and str(e.text).contains("pop them all")),"第八晚没写要比对方重多少")   # 第八轮试玩：「比它重 288 崩一根钉子，重 1150 全崩光」
	page.free()

## 审查四 11：在架子里整理一下，新画面回来架子照样开着，关上以后接着刚才那一句。
func r11() -> void:
	var v: Dictionary = Samples.data("event-shelf")
	var page: Screen = await open(v)
	page.spoken = v.body.lines.size()
	page.trigger("rack")
	await redraw(page)
	page.send({"do":"bag","uid":1})
	page.show_view(v.duplicate(true))
	await redraw(page)
	check(page.overlay == "shelf","整理以后架子关上了")
	page.trigger("back")
	await redraw(page)
	check(page.spoken == v.body.lines.size(),"关上架子后对话从头播了 %d" % page.spoken)
	page.free()

## 审查四 13：回到商店（暂停回来、买下以后）都不默认选中，除非是玩家刚点过、还没卖掉的那件。
func r13() -> void:
	var v: Dictionary = Samples.data("shop")
	var page: Screen = await open(v)
	page.show_view(v.duplicate(true))
	await redraw(page)
	check(page.selected == -1,"回到商店默认选中了")
	page.trigger("good1")
	page.show_view(v.duplicate(true))
	await redraw(page)
	check(page.selected == 1,"玩家点过的那件回来没留着")
	var sold: Dictionary = v.duplicate(true)
	sold.body.goods[1].sold = true
	page.show_view(sold)
	await redraw(page)
	check(page.selected == -1,"买下以后又默认选中了 %d" % page.selected)
	page.free()
