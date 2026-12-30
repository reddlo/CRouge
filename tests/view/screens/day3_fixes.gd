extends "res://tests/view/screens/round3.gd"
## day3 包后统筹转来的六条小改（物品卡前缀、第 1 天不标合成、路口奖励前缀、战斗引导、店主招呼话、进店不默认选中）。
const MapPage := preload("res://src/view/screens/map.gd")
const Hud := preload("res://src/view/battle/battle_hud.gd")

func run() -> void:
	for name: String in ["f1","f2","f3","f4","f5","f6"]:
		var before := failed
		await call(name)
		done.append(name+("" if failed == before else "✗"))
	print("DAY3FIX ",done)
	print("DAY3FIX PASS" if failed == 0 else "DAY3FIX FAIL %d" % failed)
	quit(1 if failed else 0)

func f1() -> void:
	check(Copy.star_line("Level 3","At level 3, every 8s: drop a 30 block.") == "At level 3, every 8s: drop a 30 block.","句子自带「3 级时」还加了前缀")
	check(Copy.star_line("Level 3","Every 8s: drop a block.") == "At level 3: Every 8s: drop a block.","普通句子没加「3 级解锁」")

func f2() -> void:
	var v: Dictionary = Samples.data("shop")
	var twin: Dictionary = v.body.goods[0].card.duplicate(true)
	twin.uid = 99
	v.shelf.items.append(twin)
	v.can.erase("merge")
	var page: Screen = await open(v)
	check(not page.audit.any(func(e: Dictionary) -> bool: return e.text == "Merge"),"合成没开也标了「能合成升级」")
	page.free()
	v.can.append("merge")
	page = await open(v)
	check(page.audit.any(func(e: Dictionary) -> bool: return e.text == "Merge"),"合成开了没标「能合成升级」")
	page.free()

func f3() -> void:
	check(MapPage.gain_line({"kind":"event","reward":"Chance of an item"}) == "Chance of an item","「可能得到」前面还加了奖励")
	check(MapPage.gain_line({"kind":"event","reward":"Deliver for 5 coins"}) == "Deliver for 5 coins","「送到后得」前面还加了奖励")
	check(MapPage.gain_line({"kind":"event","reward":"5 coins"}) == "Reward: 5 coins","普通奖励没写「奖励：」")

func f4() -> void:
	var src: String = FileAccess.get_file_as_string("res://src/view/battle/battle_hud.gd")
	check(not src.contains("触发就响"),"第一场引导还是「触发就响」")
	check(src.contains("Items trigger on time. Get heavier to fill your buckets."),"第一场引导没换成新句")

func f5() -> void:
	var s: Dictionary = RunFlow.new_run(1,"plain",0,{})
	s["day"] = 1
	var heard: Array[String] = []
	var stalls: Dictionary = RunData.cached_json("res://data/story/stalls.json",{})
	var offers: Array = stalls.people["隔代"].open.filter(func(o: Dictionary) -> bool: return bool(o.get("trait",false)))
	var lines: Array = offers.map(func(o: Dictionary) -> String: return str(o.text))
	check(not lines.is_empty(),"找不到店铺特色的招呼话")
	for i: int in 16:
		heard.append(RunWords.stall_open(s,"隔代"))
	check(not heard.any(func(t: String) -> bool: return t in lines),"隔代第 1 天说了特色：%s" % [heard])
	s["day"] = 3
	s["read_lines"] = []
	heard.clear()
	for i: int in 16:
		heard.append(RunWords.stall_open(s,"隔代"))
	check(heard.any(func(t: String) -> bool: return t in lines),"隔代特色生效那天不说特色了")

func f6() -> void:
	var page: Screen = await open("shop")
	check(page.selected == -1,"头一次进店默认选中了第 %d 件" % page.selected)
	check(page.zone("buy").why != "","头一次进店「购买」就能点")
	check(page.audit.any(func(e: Dictionary) -> bool: return e.text == "Pick an item for details."),"右侧没写「点一件物品看说明」")
	page.trigger("good1")
	await redraw(page)
	check(page.selected == 1 and page.zone("buy").action.get("i",-1) == 1,"点了一件没换成买这一件")
	page.free()
