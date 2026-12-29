extends "res://tests/view/screens/smoke.gd"
## 没有运行层时独立分支仍能预览。合入后走真实 RunFlow，局内状态只在测试宿主传递。
const FLOW := "res://src/run/run_flow.gd"
var flow: Script
var seen: Dictionary = {}
var failed: int
var refusals: Dictionary = {}
var page: Screen
var commands: Array[Dictionary] = []
var mouse: bool
var by_day: int
var visits: int
var large: bool
var news_seen: int = 0
var morning_seen: int = 0

func run() -> void:
	if not ResourceLoader.exists(FLOW):
		print("SKIP 运行层尚未合入")
		quit()
		return
	flow = load(FLOW)
	await lineups()
	await early_flaws()
	for use_bag: bool in [true,false]:
		await shop_drop(use_bag)
	await dao()
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var first: int = int(args[0]) if args.size() > 0 else 1
	var count: int = int(args[1]) if args.size() > 1 else 4
	for seed_value: int in range(first,first+count):
		mouse = seed_value%2 == 0
		large = seed_value%4 >= 2
		await play(seed_value)
	print("LIVE ",seen," 可操作项被拒绝 ",refusals," 失败 ",failed," 台词 ",news_seen," 批，清早 ",morning_seen," 屏")
	if not seen.has("night") or not seen.has("shop") or not seen.has("rack"):
		failed += 1
	print("LIVE PASS" if failed == 0 else "LIVE FAIL")
	quit(1 if failed else 0)

func lineups() -> void:
	var rows: Array = Samples.tricks()
	var real: Script = load("res://tests/view/screens/real.gd")
	page = load("res://src/view/screens/rack.tscn").instantiate()
	root.add_child(page)
	page.motion = 0
	page.large = true
	var items: int = 0
	for team: Dictionary in rows:
		var data: Dictionary = real.call("challenge",team)
		page.show_view(data)
		await render()
		var text: String = ""
		for mark: Dictionary in page.audit:
			text += mark.text
		if not text.contains(team.trick):
			printerr("对手缺招法 ",team.id)
			failed += 1
		for item: Dictionary in data.body.foe.shelf:
			if not text.contains(item.name):
				printerr("架子上缺少 ",item.name," ",team.id)
				failed += 1
			items += 1
	print(rows.size()," 套真实对手，",items," 件署名")
	page.free()
	page = null

func early_flaws() -> void:
	for runs: int in [0,1]:
		var state: Dictionary = flow.call("new_run",runs+1,"plain",0,{"runs":runs})
		var entered: Dictionary = flow.call("act",state,{"do":"go","i":0})
		var data: Dictionary = flow.call("view",entered.state)
		if not entered.ok or data.phase != "shop" or data.can.has("unflaw"):
			printerr("前两局的摊子异常 ",runs)
			failed += 1
			continue
		for offer: Dictionary in data.body.goods:
			if offer.card.get("flaw") != null:
				printerr("未放开时商品显示毛病 ",runs," ",offer.card.name)
				failed += 1
		var bought: Dictionary = flow.call("act",entered.state,{"do":"buy","i":0})
		if not bought.ok or flow.call("view",bought.state).shelf.items[1].get("flaw") != null:
			printerr("前两局入手后不应显示毛病 ",runs)
			failed += 1

func shop_drop(use_bag: bool) -> void:
	var state: Dictionary = flow.call("new_run",1,"plain",0,{})
	var map: Dictionary = flow.call("view",state)
	for op: Dictionary in map.body.options:
		if op.kind == "摊子":
			state = flow.call("act",state,{"do":"go","i":op.i}).state
			break
	var data: Dictionary = flow.call("view",state)
	if data.phase != "shop":
		failed += 1
		return
	mouse = not use_bag
	page = load("res://src/view/screens/shop.tscn").instantiate()
	root.add_child(page)
	page.motion = 0
	page.acted.connect(receive)
	commands.clear()
	data.preview = query.bind(state)
	page.show_view(data)
	await render()
	var at: int = 0 if use_bag else int(data.shelf.cells)-int(data.body.goods[0].card.cells)+1
	await drop_at(at,use_bag)
	if commands.is_empty():
		printerr("拿货失败")
		failed += 1
		return
	var bought: Dictionary = flow.call("act",state,commands.pop_front())
	page.show_view(flow.call("view",bought.state))
	await render()
	var result: Dictionary = bought
	if not commands.is_empty():
		result = flow.call("act",bought.state,commands.pop_front())
	var final: Dictionary = flow.call("view",result.state)
	var items: Array = final.bag.items if use_bag else final.shelf.items
	var found: bool = false
	for c: Dictionary in items:
		if c.id == data.body.goods[0].card.id and c.cell == at:
			found = true
	if not result.ok or not found or not commands.is_empty():
		failed += 1
		printerr("买入没落到指定位置 ",at," ",result.error)
	page.free()
	page = null

func drop_at(at: int, use_bag: bool) -> void:
	if mouse:
		page.point_at(page.zone("good0").rect.get_center())
		page.click(true)
		page.point_at(page.pointer+Vector2(16,0))
	else:
		await operate("good0")
		page.key(KEY_G)
	await render()
	var to: String = "bag0" if use_bag else "cell%d" % at
	await preview_drop(to,use_bag)
	if mouse:
		page.click(false)
		await render()
	else:
		await operate(to)

func query(action: Dictionary, state: Dictionary) -> Dictionary:
	return flow.call("preview",state,action)

func preview_drop(to: String, use_bag: bool) -> void:
	if mouse:
		page.point_at(page.zone(to).rect.get_center())
	else:
		for step: int in page.zones.size()+1:
			if page.focus_id == to:
				break
			page.key(KEY_E)
	await render()
	var note: Variant = page.get("peek")
	var text: String = ""
	for row: Dictionary in page.audit:
		text += row.text
	if note == null or not note.visible or not str(note.captions[1]).contains("Start in slot"):
		printerr("没说清自动买入的位置 ",to)
		failed += 1
	if not text.contains("Buy for bag" if use_bag else "Buy · Slot"):
		printerr("没说清最后的放置位置 ",to)
		failed += 1

func play(seed_value: int) -> void:
	var state: Dictionary = flow.call("new_run",seed_value,"",0,{"runs":seed_value%6})
	by_day = 0
	var previous: String = ""
	for step: int in 190:
		var data: Dictionary = flow.call("view",state)
		var phase: String = data.phase
		seen[phase] = seen.get(phase,0)+1
		if previous != phase:
			visits = 0
		previous = phase
		var action := {"do":"next"}
		if phase != "battle" and phase != "result":
			data.preview = query.bind(state)
			action = await interact(data,seed_value)
		if action.is_empty():
			break
		if action["do"] == "title":
			break
		var result: Dictionary = flow.call("act",state,action)
		if phase == "pick" and not result.ok:
			result = await try_another(state,action,result)
		if not result.ok:
			printerr("拒绝 ",seed_value," ",phase," ",action," ",result.error)
			failed += 1
			break
		state = result.state
		visits += 1
		if step == 189:
			failed += 1
	if page != null:
		page.free()
		page = null

func try_another(state: Dictionary, action: Dictionary, result: Dictionary) -> Dictionary:
	var rejected: Array = [action]
	while not result.ok:
		if result.error == "" or result.state != state:
			return result
		refusals[result.error] = refusals.get(result.error,0)+1
		page.show_error(result.error)
		await render()
		if page.message != result.error:
			return result
		var alternative: String = ""
		for z: Dictionary in page.zones:
			if z.id.begins_with("pick") and not z.action in rejected and z.why == "":
				alternative = z.id
				break
		if alternative == "" and page.zone("more") != {}:
			await operate("more")
			continue
		if alternative == "" and page.zone("skip") != {} and not page.zone("skip").action in rejected:
			alternative = "skip"
		commands.clear()
		if alternative == "" or not await operate(alternative) or commands.size() != 1:
			return result
		rejected.append(commands[0])
		result = flow.call("act",state,commands[0])
	return result

func dao() -> void:
	for seed_value: int in range(1,101):
		var state: Dictionary = flow.call("new_run",seed_value,"plain",0,{"runs":5})
		var map: Dictionary = flow.call("view",state)
		for op: Dictionary in map.body.options:
			if op.kind != "摊子" or op.who != "倒倒":
				continue
			state = flow.call("act",state,{"do":"go","i":op.i}).state
			var data: Dictionary = flow.call("view",state)
			for i: int in data.body.parts.size():
				var part: Dictionary = data.body.parts[i]
				if part.slot == "lining" or part.price > data.top.money:
					continue
				mouse = true
				page = load("res://src/view/screens/shop.tscn").instantiate()
				root.add_child(page)
				page.motion = 0
				page.large = true
				page.acted.connect(receive)
				if not await fit_part(state,data,i):
					failed += 1
				page.free()
				page = null
				return
	printerr("没有遇见倒倒")
	failed += 1

func fit_part(state: Dictionary, data: Dictionary, i: int) -> bool:
	commands.clear()
	page.show_view(data)
	await render()
	if not await operate("service") or not await operate("part%d" % i) or commands.size() != 1:
		return false
	var bought: Dictionary = flow.call("act",state,commands.pop_front())
	var now: Dictionary = flow.call("view",bought.state)
	if not bought.ok or now.bag.loose.size() != 1 or now.bag.loose[0].id != data.body.parts[i].id:
		printerr("买件失败 ",bought.error)
		return false
	mouse = false
	page.show_view(now)
	await render()
	if not await operate("spares") or not await operate("accept") or commands.size() != 1:
		printerr("缺少装件按钮 ",page.zone("accept"))
		return false
	var fitted: Dictionary = flow.call("act",bought.state,commands.pop_front())
	var end: Dictionary = flow.call("view",fitted.state)
	if not fitted.ok:
		printerr("装件失败 ",fitted.error)
		return false
	print("倒倒买入并装好 ",now.bag.loose[0].name)
	return end.shelf.items[0] != now.shelf.items[0]

func interact(data: Dictionary, seed_value: int) -> Dictionary:
	var phase: String = data.phase
	var copy: Dictionary = data.duplicate(true)
	if page == null or page.view.phase != phase:
		if page != null:
			page.free()
		page = load("res://src/view/screens/"+phase+".tscn").instantiate()
		root.add_child(page)
		page.motion = 0
		page.large = large
		page.acted.connect(receive)
	commands.clear()
	page.show_view(data)
	await render()
	# 剧情后续台词：逐条点过去，最后一条发 news_read，由流程清掉再出这一页。
	if page.overlay == "morning":
		morning_seen += 1
		if not await operate("morning_read") or commands.size() != 1 or commands[0].do != "morning_read":
			printerr("清早那一屏点不掉 ",seed_value," ",phase," ",commands)
			failed += 1
			return {}
		return commands[0]
	if page.overlay == "news":
		news_seen += 1
		for i: int in 20:
			if not page.zone("news_read").is_empty():
				break
			await operate("news_more")
		if not await operate("news_read") or commands.size() != 1 or commands[0].do != "news_read":
			printerr("台词点不完 ",seed_value," ",phase," ",commands)
			failed += 1
			return {}
		return commands[0]
	if phase == "event" and page.zone("all") != {}:
		await operate("all")
		if page.zone("heard") != {}:
			await operate("heard")
	# 交托付以后收的人还有几句、最后说拿到什么，一条条点完才「走了」。
	for i: int in 10:
		if phase != "event" or page.main_id != "more":
			break
		await operate("more")
	var id: String = destination(data,seed_value)
	if id.begins_with("answer"):
		await create_timer(0.6).timeout   # 14 第 7 条：选项刚出来半秒内不接点击
		await render()
	if phase == "shop" and id == "buy":
		await create_timer(0.65).timeout   # 17：买下以后同一位置 0.6 秒内不接第二下
		await render()
	if id.is_empty() or not await operate(id):
		printerr("缺少操作 ",seed_value," ",phase," ",id," ",page.zones.map(func(z: Dictionary) -> String: return z.id))
		failed += 1
		return {}
	if phase == "map" and commands.is_empty():
		await operate("go")   # 16：点卡片只是选中，「前往」才去
	if phase == "shop" and commands.is_empty() and id.begins_with("good"):
		await create_timer(0.65).timeout   # 换屏后 0.4 秒内主按钮不接点击
		await operate("buy")   # 17：头一次进店先点一件，再点「购买」
	if phase == "plank" and commands.is_empty():
		# 第七轮试玩：拿起木板以后主按钮灰着，要点某一段才铺；挑第一个能铺的段
		var open: int = int(page.call("first_open")) if page.has_method("first_open") else 0
		var seg := "seg%d" % open if open > 0 else ""   # 跟原来主按钮一样挑第一个还有空位的段，不去顶掉铺好的
		if not await operate(seg if seg != "" else page.main_id):
			failed += 1
			return {}
		if commands.is_empty() and page.overlay == "replace":
			await operate(page.main_id)
	if copy != data or commands.size() != 1:
		printerr("数据被改变或动作数错误 ",seed_value," ",phase," ",id," ",commands)
		failed += 1
		return {}
	return commands[0]

func receive(action: Dictionary) -> void:
	commands.append(action)

func render() -> void:
	await process_frame
	await process_frame
	failed += inspect_layout(str(page.view.phase),page)

func operate(id: String) -> bool:
	var z: Dictionary = page.zone(id)
	if z.is_empty() or z.why != "":
		return false
	if mouse:
		page.point_at(z.rect.get_center())
		page.click(true)
		page.click(false)
	else:
		for i: int in page.zones.size()+1:
			if page.focus_id == id:
				break
			page.key(KEY_E)
		page.key(KEY_SPACE)
	await render()
	return true

func destination(data: Dictionary, seed_value: int) -> String:
	match str(data.phase):
		"handle":
			return "start"
		"map":
			var wanted: String = ["摊子","事","小板"][(seed_value+int(data.top.step)-1)%3]
			if by_day != int(data.top.day):
				by_day = int(data.top.day)
				wanted = "摊子"
			for i: int in data.body.options.size():
				if data.body.options[i].kind == wanted:
					return "path%d" % i
			return "path%d" % ((seed_value+int(data.top.day))%data.body.options.size())
		"shop":
			if visits <= 2 and int(page.get("selected")) < 0:
				for i: int in data.body.goods.size():   # 17：头一次进店不默认选中，先点一件买得起的
					if not data.body.goods[i].sold and page.zone("good%d" % i).get("why","") == "":
						return "good%d" % i
				return "leave"
			if visits <= 2 and page.zone("buy").get("why","") == "":
				return "buy"
			return "leave"
		"event","pick","wild","plank","end":
			return page.main_id
		"rack":
			return "fight"
		"night":
			return "next"
	return ""
