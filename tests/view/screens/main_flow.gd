extends "res://tests/view/screens/smoke.gd"
## 用工程主场景与外壳原装 Store、Stage、Worker 走完点按、预览、存档再读。
## 私有桌面实拍和 headless 数值比对共用一条路径。禁止没有隔离路径时启动。
const Main := preload("res://src/shell/main.gd")
const Records := preload("res://tests/view/screens/records.gd")
var game: Main
var viewport: Viewport
var folder: String
var failures: int
var report: Dictionary = {}
var sent: Array[Dictionary] = []

func run() -> void:
	Screen.guard_seconds = 0.0   # 有窗口跑，点得比人快；换屏防连点另有 day3 检查
	var args: Dictionary = Main.Args.parse(OS.get_cmdline_user_args())
	folder = str(args.get("proof","")).replace("\\","/")
	if not folder.contains("/.visual-check/") or args.get("data","") != folder.path_join("saves") or not args.has("windowed"):
		printerr("验收只在 .visual-check 隔离目录里运行")
		quit(1)
		return
	var store := Main.Store.new(args.data)
	store.save_settings({"large":folder.ends_with("-large"),"motion":0})
	viewport = render_target("" if DisplayServer.get_name() == "headless" else folder)
	var path: String = ProjectSettings.get_setting("application/run/main_scene")
	verify(path == "res://src/shell/main.tscn","主场景路径 "+path)
	game = load(path).instantiate()
	viewport.add_child(game)
	game.args["no-first"] = true   # 这里核对的是主场景和骨架算的一样：不带开场小课和逐步提示（接上的旧档会补引导状态，就和档里的不逐项相等了）
	await frame()
	game.stage.acted.connect(on_action)
	var ids: Array = Records.NAMES
	if args.has("cases"):
		ids = Array(str(args.cases).split(","))
	for id: String in ids:
		await exercise(id)
		verify(not game.crash.visible,id+" 触发崩溃提示")
		if failures > 0:
			break
	var why: String = RunSave.write_json(folder.path_join("verified.json"),report)
	verify(why.is_empty(),why)
	game.queue_free()
	await frame()
	# 给外壳的音频线程一轮混音时间，避免关机时仍有解码器在释放。
	await create_timer(0.16).timeout
	print("MAIN PASS" if not failures else "MAIN FAIL %d" % failures)
	quit(1 if failures else 0)

func frame() -> void:
	await process_frame
	await process_frame
	await process_frame

func on_action(action: Dictionary) -> void:
	sent.append(action.duplicate(true))

func verify(ok: bool, why: String) -> void:
	if not ok:
		printerr("核对失败 ",why)
		failures += 1

func click_zone(command: String, news_only: bool = false) -> void:
	var screen: Screen = game.stage.page() as Screen
	var id: String = command.trim_prefix("@")
	# 剧情后续台词（top.news）先摆在新画面上，点完才露出底下的按钮。
	var guard := 0
	while screen != null and screen.overlay in ["news","morning"] and screen.zone(id).is_empty() and guard < 20:
		guard += 1
		var more: Dictionary = screen.zone("news_more")
		if more.is_empty():
			more = screen.zone("news_read")
		if more.is_empty():
			more = screen.zone("morning_read")
		screen.point_at(more.rect.get_center())
		screen.click(true)
		screen.click(false)
		await frame()
		while game.busy():   # 算完以后还要分几帧读下一页的图，等到真的换好页
			await process_frame
		await frame()
		screen = game.stage.page() as Screen
	if news_only:
		return
	var z: Dictionary = screen.zone(id)
	verify(not z.is_empty(),game.stage.phase+" 缺少 "+id)
	if z.is_empty():
		return
	screen.point_at(z.rect.get_center())
	if not command.begins_with("@"):
		var before := sent.size()
		screen.click(true)
		screen.click(false)
		if id.begins_with("path") and sent.size() == before:
			screen.click(true)    # 16：路口点一下是选中，再点一下才去
			screen.click(false)
	await frame()
	while game.busy():   # 算完以后还要分几帧读下一页的图，等到真的换好页
		await process_frame
	await frame()

func restore(r: Dictionary) -> void:
	if not game.state.is_empty():
		game.to_title()
	game.store.save_run(r.state)
	game.refresh()
	await frame()
	verify(game.stage.phase == "title","没有经过标题页")
	await click_zone("continue")
	verify(game.stage.phase == r.state.phase and game.state.seed == r.state.seed,"读档进错场景")
	verify(game.state == game.store.load_run(),"初始状态没读到档里的数据")
	sent.clear()
	for command: String in r.steps:
		await click_zone(command)
	# 复原好的画面上若还摆着台词，先点完再记「之前」，免得 news_read 混进被测动作。
	await click_zone("@__news_only__",true)
	sent.clear()

func capture(id: String) -> void:
	var screen: Screen = game.stage.page() as Screen
	failures += inspect_layout(id,screen)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		verify(viewport.get_texture().get_image().save_png(folder.path_join(id+".png")) == OK,id+" 没能截图")

func exercise(id: String) -> void:
	var r: Dictionary = Records.example(id)
	verify(not r.is_empty(),"没走到 "+id)
	if r.is_empty():
		return
	await restore(r)
	var page: Screen = game.stage.page() as Screen
	var before: Dictionary = game.state.duplicate(true)
	var action: Dictionary = r.action if not r.action.is_empty() else page.zone(r.commit).get("action",{})
	var snapshot: Dictionary = {"seed":before.seed,"day":before.day,"step":before.step,"phase":before.phase,
		"action":action,"before":facts(game.shown),"history":r.history}
	report[id] = snapshot
	if action.is_empty():
		check_opponent(id,page,snapshot)
		await capture(id)
		return
	var callback: Callable = game.shown.preview
	var preview: Dictionary = callback.call(action)
	var expected: Dictionary = RunFlow.act(before.duplicate(true),action)
	var after: Dictionary = RunFlow.view(expected.state)
	snapshot.preview = preview
	snapshot.after = facts(after)
	snapshot.ok = expected.ok
	verify(game.state == before and sent.is_empty(),id+" 预览时已改状态或提交")
	verify(preview.ok == expected.ok and preview.error == expected.error,id+" 合法性或原因不一致")
	verify(int(preview.money) == int(expected.state.money),id+" 预览的钱不对")
	check_cards(id,game.shown.shelf.live,after.shelf.live,preview.cards)
	if id != "parcel":
		verify(page.get("changes").results.values().has(preview),id+" 画面没有拿到同一份预览")
		if action["do"] in ["merge","nest","swap_part"]:
			check_recipient(page,action,after)
		await capture(id)
	await click_zone(r.commit)
	await verify_result(id,action,expected,snapshot)
	print("MAIN ",id," ",action," ",before.money," → ",expected.state.money," ",expected.error)

func check_recipient(page: Screen, action: Dictionary, after: Dictionary) -> void:
	var uid: int = int(action.get("a",action.get("into",action.get("uid",0))))
	var host: Dictionary = RunShelf.get_item(game.state,uid)
	var choices: Array = page.get("changes").shown
	if action["do"] == "merge":
		host = after.shelf.items[0] if not after.shelf.items.is_empty() else after.bag.items[0]
		# 骨架 a79314cd 起合成件放进背包时，预览 cards 里没有这件的 after（只列了被合掉的两件）。
		# 这是骨架预览的缺口，已报统筹；界面没东西可显示，这里只记一笔不算界面失败。
		if not page.get("changes").results.values().any(func(r: Dictionary) -> bool: return r.get("cards",[]).any(func(c: Dictionary) -> bool: return c.get("after") != null)):
			print("已知（骨架）：合成件进背包时预览没给 after ",action)
			return
		verify(not choices.is_empty() and choices[0].get("after") != null,"只显示了被取下的件")
		if not choices.is_empty() and choices[0].get("where") == "bag":
			verify(choices[0].after.lines == host.lines,"背囊合档数与实际卡片不符")
	verify(not choices.is_empty() and choices[0].id == host.id and choices[0].cell == host.cell,
		"没有先显示接收件 "+str(action))

func check_opponent(id: String, page: Screen, snapshot: Dictionary) -> void:
	var foe: Dictionary = game.shown.body.foe
	verify(id in ["first","trick","ding","learner"] and foe.trick != "","缺少真动作或招法 "+id)
	snapshot.trick = foe.trick
	snapshot.opponent = foe.name
	snapshot.goods = []
	var copy := rendered_copy(page)
	verify(copy.contains(foe.trick),id+" 没在对手名下显示招数")
	for item: Dictionary in foe.shelf:
		verify(copy.contains(item.name),id+" 没写出对手的物品名 "+item.name)
		snapshot.goods.append(item.name)
	if id == "learner":
		for item: Dictionary in game.shown.shelf.items+foe.shelf:
			verify(item.get("flaw") == null,"没有教毛病时仍然给了图标 "+item.name)
	if id == "ding":
		# 架子没长到第 7 格时外侧那段写「第 7 at 7 slots」（第七轮试玩），倍数在说明里
		verify(page.get("rack").arms == [2,2,2] and copy.contains("Inner ×2") and (copy.contains("Outer ×2") or copy.contains("at 7 slots")),"一身坑段签不对")
	snapshot.passed = failures == 0
	print("MAIN ",id," ",foe.name," ",foe.trick," ",snapshot.goods," ",page.get("rack").arms)

func verify_result(id: String, action: Dictionary, expected: Dictionary, snapshot: Dictionary) -> void:
	if expected.ok:
		verify(sent == [action],id+" 界面发的动作不是预览动作 "+str(sent))
	else:
		verify(sent.is_empty() and game.stage.page().get("message") == expected.error,id+" 没在界面阻止错误动作")
	verify(game.state == expected.state,id+" 主场景结果和单独调用 RunFlow.act 不同")
	verify(facts(game.shown) == snapshot.after,id+" 返回的画面状态不同")
	var restored: Dictionary = game.store.load_run()
	verify(facts(RunFlow.view(restored)) == snapshot.after,id+" 落盘再读的实数不符")
	verify(game.store.take_errors().is_empty(),id+" 存档报错")
	if id == "flaw":
		var uid: int = int(action.uid)
		var hands: Dictionary = RunShelf.get_item(game.state,uid)
		verify(hands.flaw_off and RunCards.card(hands).flaw == null,"卸下后毛病仍然存在")
	if id == "jia":
		var old: Array = snapshot.before.shelf
		verify(old[0].id != old[1].id and game.shown.shelf.items.size() == 1,"并脚异名合并失败")
		verify(old[0].id == game.shown.shelf.items[0].id,"并脚没有留下先拿起的物品")
	# 骨架 a79314cd：合成留在放下的位置（b 的格子或背包）。
	if id in ["merge-shelf","jia-shelf"]:
		verify(game.shown.shelf.items.size() == 1 and game.shown.bag.items.is_empty(),"放到架上那件上，合成件却放进背囊")
		verify(game.shown.shelf.items[0].cell == snapshot.before.shelf[0].cell,"合成件没留在放下的格子")
	if id == "merge-reverse":
		verify(game.shown.bag.items.size() == 1 and game.shown.shelf.items.is_empty(),"放到背包那件上，合成件却挂上了架")
	if id == "merge-bag":
		verify(game.shown.bag.items.size() == 1 and game.shown.shelf.items.is_empty(),"背囊合档放错地方")
	if id in ["star","jia"]:
		# 14 第 5 条：★已生效就不单列（star 给 null）；还在就得是亮的、档对得上。
		var star: Variant = game.shown.shelf.items[0].star
		verify(star == null or (star.on and int(star.tier) == int(game.shown.shelf.items[0].tier)),"没有真正升到★档")
	if id == "parcel":
		verify(not game.shown.quests.is_empty() and game.shown.shelf.items[0].belly is Dictionary and game.shown.shelf.items[0].belly.kind == "托付","没接到托付")
		await click_zone("quests")
		await capture(id)
	snapshot.passed = failures == 0
	for key: String in ["run.json","run.json.bak"]:
		var src: String = game.store.dir.path_join(key)
		if FileAccess.file_exists(src):
			var dst: String = folder.path_join("saves").path_join(id+"-"+key)
			verify(DirAccess.copy_absolute(src,dst) == OK,"不能保存复核档 "+src)

func facts(v: Dictionary) -> Dictionary:
	return {"phase":v.phase,"money":v.top.money,"pressure":v.top.money_pressure,"arms":v.top.arms,
		"shelf":v.shelf.items,"bag":v.bag.items,"planks":v.shelf.planks,"live":v.shelf.live,"quests":v.quests}

func indexed(cards: Array) -> Dictionary:
	var result: Dictionary = {}
	for c: Dictionary in cards:
		var key: String = str([c.cell,c.id,c.plank])
		verify(not result.has(key),"预览索引重复 "+key)
		result[key] = {"n":c.n,"lines":c.lines}
	return result

func check_cards(id: String, before: Array, after: Array, changes: Array) -> void:
	var old: Dictionary = indexed(before)
	var fresh: Dictionary = indexed(after)
	var seen: Dictionary = {}
	for row: Dictionary in changes:
		if row.get("where") == "bag":
			continue
		var key: String = str([row.cell,row.id,row.plank])
		verify(row.now == old.get(key) and row.after == fresh.get(key),id+" 变化数值与卡面不一致 "+key)
		verify(row.now != row.after and not seen.has(key),id+" 多报变化 "+key)
		seen[key] = true
	for key: String in old.keys()+fresh.keys():
		verify((old.get(key) != fresh.get(key)) == seen.has(key),id+" 漏掉变化 "+key)
