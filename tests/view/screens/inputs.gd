extends SceneTree
## 直接调用控件的输入分支，不往系统或 Input 单例注入事件。
const Screen := preload("res://src/view/screens/screen.gd")
const Samples := preload("res://tests/view/screens/samples.gd")
var screen: Screen
var actions: Array[Dictionary] = []
var mouse: bool
var failed: int
var cases: int

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	for using_mouse: bool in [true,false]:
		mouse = using_mouse
		await journey()
		await organize()
		await services()
		await previews()
		await hover_comparisons()
		await exchanges()
		await menus()
		print("仅鼠标" if mouse else "仅键盘"," 累计 ",cases," 失败 ",failed)
	await drags()
	await shortcuts()
	await feedback()
	await reentry()
	await read_card()
	await hidden_services()
	await dialogue()
	await first_day()
	await landings()
	await after_drop()
	await partners()
	await reading_notes()
	print("INPUT PASS " if not failed else "INPUT FAIL ",cases)
	quit(1 if failed else 0)

func frame() -> void:
	await process_frame
	await process_frame

func check(ok: bool, why: String) -> void:
	if not ok:
		printerr("FAIL ",why)
		failed += 1

func load_sample(n: String) -> Dictionary:
	var data: Dictionary = Samples.data(n)
	var copy: Dictionary = data.duplicate(true)
	screen = load("res://src/view/screens/"+str(data.phase)+".tscn").instantiate()
	root.add_child(screen)
	actions.clear()
	screen.acted.connect(collect)
	screen.motion = 0
	screen.show_view(data)
	await frame()
	return copy

func collect(action: Dictionary) -> void:
	actions.append(action)

func focus(id: String) -> bool:
	if screen.zone(id).is_empty():
		check(false,"%s 缺少 %s" % [screen.scene_file_path,id])
		return false
	if mouse:
		screen.point_at(screen.zone(id).rect.get_center())
	else:
		for i: int in screen.zones.size()+1:
			if screen.focus_id == id:
				break
			screen.key(KEY_E)
	check(screen.focus_id == id,"焦点 %s → %s" % [id,screen.focus_id])
	return screen.focus_id == id

func press(id: String) -> void:
	if not focus(id):
		return
	if mouse:
		screen.click(true)
		screen.click(false)
	else:
		screen.key(KEY_SPACE)
	await frame()

func finish(n: String, original: Dictionary, expected: Dictionary) -> void:
	cases += 1
	var actual: Array = [expected] if not expected.is_empty() else []
	check(actions == actual,"%s 期望 %s 实际 %s" % [n,actual,actions])
	check(original == screen.view,"%s 界面改写了数据" % n)
	screen.free()

func route(n: String, ids: Array, expected: Dictionary) -> void:
	var original: Dictionary = await load_sample(n)
	for id: String in ids:
		if id == "~wait":
			# 14 第 7 条：选项刚出来半秒内不接点击。
			await create_timer(0.6).timeout
			continue
		await press(id)
	finish(n,original,expected)

func journey() -> void:
	await route("title-first",[],{})
	await route("title-first",["new"],{"do":"new","tutorial":true})
	await route("title",["new"],{"do":"new"})
	await route("title-save",["continue"],{"do":"continue"})
	await route("title",["continue"],{})
	await route("handle-open",["handle1","start"],{"do":"choose","i":1})
	await route("handle-open",["higher"],{"do":"pick","i":1})
	await route("handle",["higher"],{})
	await route("handle",["handle5"],{})
	# 16 改版后：点卡片是选中，再点一次（或点「前往」）才去。
	await route("map",["tonight","back","path1"],{})
	# 17：再点一次选中的卡不进去，只认「前往」（鼠标双击另测，见 playtest4.gd）
	await route("map",["tonight","back","path1","go"],{"do":"go","i":1})
	await route("map",["path2","go"],{"do":"go","i":2})
	await route("shop",["good0","buy"],{"do":"buy","i":0})
	await route("shop",["good0","leave"],{"do":"leave"})
	await route("shop",["reroll"],{"do":"reroll"})
	await route("shop-dao",["good2"],{})
	await route("spendable",["buy","reroll"],{})
	await route("shop-long",["leave"],{"do":"leave"})
	await route("event",["rack","back","more","more","answer0"],{})
	await route("event",["rack","back","more","more","~wait","answer0"],{"do":"choose","i":0})
	await route("event-long",["all","~wait","answer1"],{"do":"choose","i":1})
	await route("event-reply",["next"],{"do":"next"})
	await route("event-aside",["next"],{"do":"next"})
	await route("event-line",["next"],{"do":"next"})
	await route("pick",["pick1"],{"do":"pick","i":1})
	await route("pick",["skip"],{"do":"leave"})
	await route("plank",["plank2","seg2"],{"do":"lay","i":2,"seg":2})
	await route("lay",["plank0","seg2"],{"do":"lay","i":0,"seg":2})
	await route("lay",["plank1","seg1","seg2"],{"do":"lay","i":1,"seg":2})
	await route("lay",["plank2","seg3","put_back","skip"],{"do":"leave"})
	await route("relocate",["plank0","seg3"],{"do":"lay","spare":0,"seg":3})
	await route("topple",["plank0","seg1","replace1"],{"do":"lay","i":0,"seg":1,"replace":1})
	await route("topple",["plank0","seg1","back","skip"],{"do":"leave"})
	await route("wild",["fight"],{"do":"fight"})
	await route("wild-three",["wild1"],{"do":"pick","i":1})
	await route("wild-full",["leave"],{"do":"leave"})
	await route("rack-full",["fight"],{"do":"fight"})
	await route("rack-eight",["fight"],{"do":"fight"})
	await route("rack-past",["fight"],{"do":"fight"})
	await route("night-long",["next"],{"do":"next"})
	# 16 改版后：点一件是选中，再点主按钮「就吃这一件」。
	await route("end",["swallow1"],{})
	await route("end",["swallow1","eat"],{"do":"pick","i":1})
	await route("end-high",["next"],{"do":"next"})
	await route("end-choose",["ending1"],{"do":"choose","i":1})
	await route("end-swallowed",["next"],{"do":"title"})

func organize() -> void:
	await route("guide",["skip_guide"],{"do":"skip_guide"})
	await route("guide",["own5","cell2"],{"do":"move","uid":5,"cell":2})
	await route("organize",["own1","cell7"],{"do":"move","uid":1,"cell":7})
	await route("organize",["own4","cell6"],{"do":"move","uid":4,"cell":6})
	# 14 第 6 条：放不进第 7 格时按先后插进去，别的让位（原来是拒绝、留在手上）。
	# 第五轮 15：两格的拖到能容下它的那两格里任一格都算，自动靠齐（6–7 空着就直接挪过去，不再插队）
	await route("organize",["own3","cell7"],{"do":"move","uid":3,"cell":6})
	await route("organize",["own5","cell7"],{"do":"move","uid":5,"cell":7})
	await route("organize",["own1","bag1"],{"do":"bag","uid":1})
	await route("blocked",["own4","sell"],{"do":"sell","uid":4})
	# 主人 12-27：带强化的两件合成会丢东西（lose），右侧问一句再合；强化按先后留前三道，不再逐道挑
	await route("dents",["own21","own22","merge"],
		{"do":"merge","a":21,"b":22,"dents":["jian","daiqi","yan"]})
	await route("merge",["own21","own22","merge"],{"do":"merge","a":21,"b":22,"dents":[]})
	await route("nest",["own1","own3","nest"],{"do":"nest","uid":1,"into":3})
	await route("take",["own14","take_out"],{"do":"take_out","uid":14})
	await route("nest",["own1","own3","exchange"],{"do":"move","uid":1,"cell":3})

func previews() -> void:
	await route("diff-swap",["service","swap","mouth","install","reselect","bottom","install","accept"],
		{"do":"swap_part","uid":12,"slot":"bottom","from":11})
	await route("diff-lining",["spares","spare_prev","accept"],{"do":"swap_part","uid":11,"slot":"lining","loose":2})
	await route("diff-merge",["own21","own22"],{"do":"merge","a":21,"b":22,"dents":["jian","daiqi","yan"]})
	await route("diff-nest",["own1","own3","nest"],{"do":"nest","uid":1,"into":3})
	var original: Dictionary = await load_sample("diff-skip")
	await press("own1")
	await press("own3")
	check(screen.zone("nest").is_empty() or str(screen.zone("nest").get("why","")) != "","预览拒绝后还允许提交")
	# 第五轮 3：放不进去就直接互换，不再停在「放进去」那一步
	check(actions.size() == 1 and str(actions[0].get("do","")) in ["move","arrange"],"放不进去时没直接互换 %s" % [actions])
	finish("预览拒绝",original,actions[0] if actions.size() == 1 else {})
	original = await load_sample("actual")
	check(screen.zone("own%d" % int(original.shelf.items[0].uid)).card.n == 137,"我的物品未取实时数")   # 样例改的是架上第一件
	check(screen.zone("foe0").card.n == 126,"对面物品未取实时数")
	finish("实数卡",original,{})

func hover_comparisons() -> void:
	for id: String in ["diff-good","diff-good-full","diff-aim","diff-mouth","diff-hover","diff-twin","diff-sale"]:
		var original: Dictionary = await load_sample(id)
		for step: String in Samples.actions(id):
			if step.begins_with("@"):
				focus(step.trim_prefix("@"))
				await frame()
			else:
				await press(step)
		var note: Variant = screen.get("peek")
		check(note != null and note.visible,id+" 悬停无变化卡")
		if note != null:
			# 主人 12-27：普通买、挪、卖只显示这一件的卡（不摆现在/之后），买不了的原因写在「购买」上；其余照旧两张对照。
			if id in ["diff-good","diff-good-full","diff-aim","diff-sale"]:
				check(note.columns.size() == 1,id+" 普通买卖还摆了现在/之后")
				if id == "diff-good-full":
					check(str(screen.zone("buy").get("why","")) != "",id+" 购买键没写买不了的原因")
			else:
				check(note.columns.size() == 2 and note.captions.size() == 2,id+" 只显示了一张卡")
				check(note.reason == "",id+" 阻止原因错误")
			var count: int = screen.get("changes").results.size()
			screen.queue_redraw()
			await frame()
			check(screen.get("changes").results.size() == count,id+" 重绘多查了动作")
		finish("悬停 "+id,original,{})

func exchanges() -> void:
	await route("bond",["bond","acquaint"],{"do":"acquaint","i":0})
	await route("bond",["bond","pair_next","acquaint"],{"do":"acquaint","i":1})
	await route("bond",["bond","back","next"],{"do":"next"})
	await route("dent-pick",["pick1"],{"do":"pick","i":1})
	await route("dent-pick",["pick3"],{"do":"pick","i":3})
	await route("quest-more",["quests","quest_next","quest_prev","back","path0","go"],{"do":"go","i":0})
	await route("flaw",["service","unflaw","accept"],{"do":"unflaw","uid":12})

func services() -> void:
	await route("scrap",["own11","scrap","scrap_mouth"],{"do":"scrap","uid":11,"slot":"mouth"})
	await route("spares",["spares","accept"],{"do":"swap_part","uid":1,"slot":"mouth","loose":0})
	await route("spares",["spares","spare_next","accept"],{"do":"swap_part","uid":1,"slot":"bottom","loose":1})
	await route("swap",["service","swap","bottom","install","accept"],
		{"do":"swap_part","uid":12,"slot":"bottom","from":11})
	await route("shop-dao",["service","unflaw"],{})
	await route("shop-dao",["service","swap"],{})
	await route("loose",["service","part2"],{"do":"buy","part":2})
	await route("dao",["service","part2"],{})
	await route("dao",["service","part1"],{"do":"buy","part":1})
	await route("dao",["service","scrap","scrap_next","scrap_bottom"],{"do":"scrap","uid":12,"slot":"bottom"})
	await route("dao",["spares","spare_prev","accept"],{"do":"swap_part","uid":11,"slot":"lining","loose":2})
	await route("dao",["service","unflaw","accept"],{"do":"unflaw","uid":11})
	await route("unflaw",["service","unflaw","accept"],{"do":"unflaw","uid":11,"to":"浅浅"})

func menus() -> void:
	await route("pause",["terms","word_桶","back","resume"],{"do":"resume"})
	await route("seen",["tab3","word_重量","back","back"],{"do":"back"})
	await route("pause",["resume"],{"do":"resume"})
	await route("seen-more",["tab1","later","earlier","back"],{"do":"back"})
	await route("pick-later",["more","pick4"],{"do":"pick","i":4})
	await route("end-later",["flip","swallow10","eat"],{"do":"pick","i":10})
	await route("seen",["tab1","tab2","back"],{"do":"back"})
	await route("seen",["family1","family0","back"],{"do":"back"})
	for i: int in 2:
		await route("settings",["auto_fast%d" % i],{"do":"setting","key":"auto_fast","value":bool(i)})
	await route("settings",["patterns1"],{"do":"setting","key":"patterns","value":true})
	await route("settings",["vsync0"],{"do":"setting","key":"vsync","value":false})
	await route("settings",["dialogue2"],{"do":"setting","key":"dialogue","value":2})
	await route("settings",["motion0"],{"do":"setting","key":"motion","value":0})
	for volume: String in ["master","music","sfx","ambient"]:
		var initial: Dictionary = await load_sample("settings")
		focus(volume)
		if mouse:
			screen.click(true)
			screen.point_at(screen.pointer+Vector2(130,0))
			screen.click(false)
		else:
			screen.key(KEY_RIGHT)
		# 滑块拖过去的值按滑块的实际位置算（16 改版后滑块挪进了左边场景区）。
		var dragged_to: int = clampi(roundi((screen.zone(volume).rect.get_center().x+130-screen.SLIDER_X)*100.0/screen.SLIDER_W),0,100)
		finish(volume,initial,{"do":"setting","key":volume,"value":dragged_to if mouse else 85})
	await route("settings",["large1"],{"do":"setting","key":"large","value":true})
	await route("settings",["window2"],{"do":"setting","key":"window","value":2})
	await route("settings",["tutorial"],{"do":"tutorial"})
	for completed: bool in [false,true]:
		var original: Dictionary = await load_sample("settings")
		focus("clear")
		if mouse:
			screen.click(true)
		else:
			screen.key(KEY_SPACE)
		screen._process(2.97)
		check(actions.is_empty(),"三秒前触发清档")
		if completed:
			screen._process(0.04)
		elif mouse:
			screen.click(false)
		else:
			screen.key(KEY_ESCAPE)
		screen._process(0.2)
		finish("settings",original,{"do":"clear_save"} if completed else {})

func drag(n: String, start: String, dest: String, expected: Dictionary, before: Array = []) -> void:
	var original: Dictionary = await load_sample(n)
	for id: String in before:
		await press(id)
	focus(start)
	screen.click(true)
	screen.point_at(screen.pointer+Vector2(0,-17))
	await frame()
	focus(dest)
	screen.click(false)
	await frame()
	if n == "swap":
		await press("accept")
	finish(n,original,expected)

func drags() -> void:
	mouse = true
	await drag("lay","plank0","seg3",{"do":"lay","i":0,"seg":3})
	await drag("organize","own1","cell7",{"do":"move","uid":1,"cell":7})
	await drag("shop","own1","sell",{"do":"sell","uid":1})
	# 按样例里当时的货挑一件两格的（样例按引擎重出后货会变，不写死第几件）
	var two: int = shop_good("shop",2)
	await drag("shop","good%d" % two,"cell4",{"do":"buy","i":two})
	await drag("shop","good%d" % two,"cell5",{"do":"buy","i":two})   # 拖到第 5 格：自动靠齐到 4–5（第五轮 15）
	await drag("swap","mouth","install",{"do":"swap_part","uid":12,"slot":"mouth","from":11},["service","swap"])

func shortcuts() -> void:
	mouse = false
	var picked: Dictionary = await load_sample("map")
	screen.key(KEY_3)
	await frame()
	screen.key(KEY_ENTER)
	finish("数字键选去处、回车前往",picked,{"do":"go","i":2})
	for data: Array in [["shop",KEY_R,{"do":"reroll"}],
			["rack",KEY_ENTER,{"do":"fight"}],["pause",KEY_ESCAPE,{"do":"resume"}],
			["map",KEY_ESCAPE,{"do":"pause"}],["shop",KEY_ENTER,{}]]:   # 头一次进店不默认选中，回车不买
		var original: Dictionary = await load_sample(data[0])
		screen.key(data[1])
		finish(data[0],original,data[2])
	var board: Dictionary = await load_sample("lay")
	screen.key(KEY_1)
	await frame()
	screen.key(KEY_2)
	finish("数字键铺段",board,{"do":"lay","i":0,"seg":2})
	var m: Dictionary = await load_sample("tonight")
	screen.key(KEY_TAB)
	await frame()
	check(not screen.zone("foe0").is_empty(),"Tab 没展开对手")
	screen.key(KEY_ESCAPE)
	await frame()
	check(screen.overlay.is_empty(),"Esc 没收起")
	finish("tonight",m,{})

func feedback() -> void:
	mouse = false
	var original: Dictionary = await load_sample("swap")
	await press("service")
	await press("swap")
	for i: int in 3:
		screen.key(KEY_ENTER)
		await frame()
	finish("换件回车",original,{"do":"swap_part","uid":12,"slot":"mouth","from":11})
	original = await load_sample("rejected")
	screen.show_error("Delivery missing.")
	await frame()
	check(screen.front.visible and screen.front.message == "Delivery missing.","拒绝原因未显示")
	screen._process(2.3)
	await frame()
	check(not screen.front.visible,"拒绝原因未收起")
	finish("回执",original,{})
	original = await load_sample("end")
	screen.motion = 2
	await press("swallow1")
	check(actions.is_empty(),"点一件只是选中，不该结算")
	screen.key(KEY_ENTER)
	check(actions.is_empty(),"吃掉的动画没放完就结算了")
	await create_timer(1.2).timeout
	finish("结局落板",original,{"do":"pick","i":1})

func reentry() -> void:
	mouse = false
	var original: Dictionary = await load_sample("map")
	var broken: Dictionary = original.duplicate(true)
	broken.shelf.items[0].erase("uid")
	check(screen.invalid(broken).contains("shelf.items[0]"),"缺物品序号")
	broken = original.duplicate(true)
	broken.body.erase("options")
	check(screen.invalid(broken).contains("body.options"),"未指明 body.options")
	screen.motion = 2
	screen.show_view(original.duplicate(true))
	check(screen.turn == 0,"同页刷新不应翻板")
	screen.hide()
	screen.show()
	screen.show_view(original.duplicate(true))
	check(screen.turn == 1,"重用场景缺少掀板")
	# 按真时间等（无头跑时一帧不到 1/60 秒，按帧数等会等不够）。
	await create_timer(0.5).timeout
	check(screen.turn == 0 and not screen.front.visible,"掀板未收束")
	finish("掀板",original,{})
	original = await load_sample("settings")
	focus("sfx")
	screen.show_view(original.duplicate(true))
	await frame()
	check(screen.focus_id == "sfx","同页调音失焦")
	finish("设置重用",original,{})

func read_card() -> void:
	mouse = true
	var original: Dictionary = await load_sample("examine")
	focus("own13")
	await frame()
	var fixed: Variant = screen.get("peek")
	check(fixed.visible and fixed.mouse_filter == Control.MOUSE_FILTER_IGNORE,"说明栏拦鼠标")
	var rect: Rect2 = fixed.panel
	focus("foe0")
	await frame()
	check(fixed.visible and fixed.panel == rect,"读对手时说明栏移动")
	for zone: Dictionary in screen.zones:
		check(not rect.intersects(zone.rect),"说明栏挡住按钮 "+zone.id)
	screen.point_at(screen.zone("fight").rect.get_center())
	await frame()
	check(screen.focus_id == "fight" and not fixed.visible,"说明栏挡住压一晚")
	await press("fight")
	finish("读说明卡",original,{"do":"fight"})

func hidden_services() -> void:
	var original: Dictionary = await load_sample("shop-first")
	check(screen.zone("service").is_empty(),"第一局不该有服务栏")
	finish("摊子未开",original,{})
	original = await load_sample("lining-only")
	await press("service")
	for id: String in ["swap","scrap","unflaw"]:
		check(screen.zone(id).is_empty(),"只开衬时露出 "+id)
	finish("只露衬",original,{})
	original = await load_sample("handle-no-rank")
	check(screen.zone("higher").is_empty() and screen.zone("lower").is_empty(),"没给难度仍能调阶")
	finish("难度未开",original,{})

func landings() -> void:
	var original: Dictionary = await load_sample("leverage")
	mouse = true
	await with_three_cell()
	original = screen.view.duplicate(true)
	var two: int = shop_good("leverage",2)
	var three: int = 0
	for i: int in screen.body.goods.size():
		if int(screen.body.goods[i].card.cells) == 3:
			three = i
	await lift_goods("good%d" % two)
	for sample: Array in [["cell2",[1]],["cell3",[1,2]],["cell4",[2]],["cell5",[2]]]:
		focus(sample[0])
		await frame()
		check(screen.get("rack").lit == sample[1],"两格物品落段错误 "+str(sample))
	focus("cell1")   # 在挂了东西的第 1 格松手：不买（第 5 格现在靠齐得下了）
	screen.click(false)
	await frame()
	await lift_goods("good%d" % three)
	focus("cell3")
	await frame()
	check(screen.get("rack").lit == [2],"三格物品应当按挂点所在段亮")
	finish("架子落段",original,{})

## 样例商店里第一件 cells 格的货（没卖、按当时的货挑）。
static func shop_good(n: String, cells: int) -> int:
	var goods: Array = Samples.data(n).body.goods
	for i: int in goods.size():
		if not goods[i].sold and int(goods[i].card.cells) == cells:
			return i
	return -1

## 样例里没有三格的货时，换一件现在引擎的三格物品进去（滚桶），段的亮法要靠它测。
func with_three_cell() -> void:
	if shop_good("leverage",3) >= 0:
		return
	var v: Dictionary = screen.view.duplicate(true)
	var card: Dictionary = RunCards.card({"uid":0,"id":"guntong","tier":0,"cell":0,"mouth":null,"bottom":null,"lining":"",
		"inner":null,"quest":"","dents":[],"nights":0,"beside":{},"flaw_off":false})
	v.body.goods[0].card = card
	v.body.goods[0].price = 3
	screen.show_view(v)
	await frame()

func lift_goods(id: String) -> void:
	focus(id)
	screen.click(true)
	screen.point_at(screen.pointer+Vector2(12,0))
	await frame()

func after_drop() -> void:
	mouse = true
	for mode: String in ["inspect","drag","held","miss","still"]:
		var initial: Dictionary = await load_sample("shop")
		if mode == "inspect":
			await press("good0")
			check(screen.held.is_empty() and actions.is_empty(),"点一下货时拿起或抢先付款")
			focus("good1")
			check(screen.get("selected") == 0,"路过其他货时改掉了准备买的件")
		elif mode == "held":
			await press("own1")
		elif mode == "drag":
			await lift_goods("good%d" % shop_good("shop",2))
			focus("cell1")   # 拖到挂了东西、靠齐也放不下的格子：不买
			screen.click(false)
			await frame()
			check(screen.held.is_empty(),"松手后货还在指针上")
		elif mode == "miss":
			await lift_goods("good%d" % shop_good("shop",2))
			screen.point_at(Vector2(1416,462))
			screen.click(false)
			await frame()
		else:
			focus("own1")
			await frame()
		screen.point_at(Vector2(1160,410)*1.5)
		# 主人 12-27：拿着物品时右侧只剩「放回去」（店里还有「出售」），离开那格这时是放回去
		var want: String = "put_back" if mode == "held" else "leave"
		check(screen.focus_id == want,"试玩 0276 的首击没有命中"+want)
		screen.click(true)
		screen.click(false)
		await frame()
		finish("首击离店 "+mode,initial,{} if mode == "held" else {"do":"leave"})

func partners() -> void:
	var initial: Dictionary = await load_sample("diff-merge")
	var rack: Variant = screen.get("rack")
	var left: Dictionary = screen.zone("own21").card.duplicate()
	var right: Dictionary = screen.zone("own22").card
	left.partners = []
	check(not rack.twin(left,right),"擅自允许同名件合档")
	left.id = "other"
	left.partners = [22]
	check(rack.twin(left,right),"没认并脚的异名合档")
	await press("own21")
	focus("own22")   # 拿着悬停：右侧先看「现在／之后」，放下就直接合（不会丢东西时不问）
	await frame()
	var shown: Array = screen.get("changes").shown
	check(not shown.is_empty() and shown[0].where == "bag" and shown[0].after.n == 182,"合成件必须在取下的件之前")
	await press("own22")
	finish("背囊升档",initial,{"do":"merge","a":21,"b":22,"dents":["jian","daiqi","yan"]})

func reading_notes() -> void:
	mouse = true
	preload("res://src/view/common/term_notes.gd").reset()   # 前面的样例卡也带这几个词，先清掉计数
	var sample: Dictionary = await load_sample("rack")
	for c: Dictionary in sample.shelf.items:
		c.terms = ["快进","泥巴","固定"]
		c.says = []   # 脚注照 terms 走；肚里的委托另会带「委托」一条，这里只测「不同物品才记」
		c.belly = null
		c.quest = ""
	sample.shelf.live = []
	screen.show_view(sample.duplicate(true))
	await frame()
	var terms: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/terms.json")).terms
	for i: int in [0,1,0,2,3]:
		focus("own%d" % sample.shelf.items[i].uid)
		await frame()
		var note: Variant = screen.get("peek")
		if i == 3:
			check(note.footnotes == [terms["固定"].show+"  "+terms["固定"].text],"第三张不同的卡后没收起脚注")
		else:
			check(note.footnotes == [terms["快进"].show+"  "+terms["快进"].text,terms["泥巴"].show+"  "+terms["泥巴"].text],"没按词表原文显示前两词 %s %s" % [i,note.footnotes])
		screen.queue_redraw()
		await frame()
		check(note.footnotes.size() == (1 if i == 3 else 2),"说明栏重绘改变计数")
	finish("只记不同物品",sample,{})
	sample = await load_sample("parts-note")
	focus("own%d" % int(sample.shelf.items[0].uid))   # 样例改的是架上第一件（按当时的货，不写死 uid）
	await frame()
	var peek: Variant = screen.get("peek")
	var copy: String = ""
	for i: int in peek.pages:
		for line: Dictionary in peek.audit:
			copy += line.text
		screen.key(KEY_I)
		await frame()
	check("Startthetimeragain." in copy.replace(" ","") and "oneextraperk" in copy.replace(" ","") and "skipsahead0.5s" in copy.replace(" ",""),"非空部件没有效果")
	check("Effect part  ·" not in copy and "Perk  ·" not in copy,"空部件还在显示")
	finish("改件读条",sample,{})

func first_day() -> void:
	var data: Dictionary = await load_sample("title-first")
	screen.motion = 2
	screen.show_view(data)
	await frame()
	var start: float = float(screen.get("elapsed"))
	await create_timer(5.2).timeout
	check(start < 0.5 and float(screen.get("elapsed")) > 4.8,"开局演示没有走到舀满")
	check(actions.is_empty(),"代替玩家点了开局")
	screen.key(KEY_ENTER)
	finish("开局演示",data,{"do":"new","tutorial":true})

func dialogue() -> void:
	for pace: int in [0,1,2]:
		var original: Dictionary = await load_sample("event")
		original.settings = {"dialogue":pace,"motion":2}
		screen.show_view(original.duplicate(true))
		await frame()
		check((screen.get("revealed") < screen.get("length")) == (pace < 2),"对白速度未生效")
		await press("all")
		# 第七轮试玩：点了「跳过对话」直接到选项，不再多点一次「去选择」
		check(screen.get("length") == 0 and not screen.get("transcript"),"跳过对话后没出字或还停在整段回看")
		check(screen.zone("answer0") != {} and screen.zone("heard") == {},"跳过对话后没直接到选项")
		finish("对白速度",original,{})
