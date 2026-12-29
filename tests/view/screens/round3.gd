extends "res://tests/view/screens/smoke.gd"
## 第三轮试玩（14-playtest3.md 第二节）界面那几条。每条一个函数，号对号。
const Shelf := preload("res://src/view/screens/shelf.gd")
const Notes := preload("res://src/view/common/term_notes.gd")
const Copy := preload("res://src/view/common/card_copy.gd")
var sent: Array[Dictionary] = []
var failed := 0
var done: Array[String] = []

func run() -> void:
	for name: String in ["t3","t6","t21","t7","t8","t9","t9_block","t13","t1","t10","t17","t12","t22"]:
		var before := failed
		await call(name)
		done.append(name+("" if failed == before else "✗"))
	print("ROUND3 ",done)
	print("ROUND3 PASS" if failed == 0 and done.size() > 0 else "ROUND3 FAIL %d" % failed)
	quit(1 if failed else 0)

func check(ok: bool, what: String) -> void:
	if not ok:
		failed += 1
		print("  没过：",what)

func open(sample: Variant, big: bool = false) -> Screen:
	var view: Dictionary = Samples.data(sample) if sample is String else sample
	view["settings"] = {"large":big}
	var page: Screen = load("res://src/view/screens/"+view.phase+".tscn").instantiate()
	root.add_child(page)
	page.motion = 0
	sent.clear()
	page.acted.connect(func(a: Dictionary) -> void: sent.append(a))
	page.show_view(view)
	await process_frame
	await process_frame
	return page

func redraw(page: Screen) -> void:
	page.queue_redraw()
	await process_frame
	await process_frame

## 3：傍晚前对面的架子按真格子画、标格号，和我的架子上下对齐；指到一件，正对面那件一起框出来。
func t3() -> void:
	var page := await open("rack")
	var rack: Variant = page.get("rack")
	var foe: Array = page.body.foe.shelf
	for i: int in foe.size():
		var z: Dictionary = page.zone("foe%d" % i)
		var x: float = Shelf.FIRST+(int(foe[i].cell)-1)*rack.pitch
		check(not z.is_empty() and absf(z.rect.position.x-x) < 3 and absf(z.rect.size.x-int(foe[i].cells)*rack.pitch) < 3,
			"对面第 %d 件没落在第 %d 格正上方 %s 应 x=%.0f" % [i,int(foe[i].cell),z.get("rect"),x])
	for c: Dictionary in page.view.shelf.items:
		var z: Dictionary = page.zone("own%d" % int(c.uid))
		var x: float = Shelf.FIRST+(int(c.cell)-1)*rack.pitch
		check(not z.is_empty() and absf(z.rect.position.x-x) < 3,"我的 %s 和对面不在同一套格子上" % c.name)
	var numbers := page.audit.filter(func(e: Dictionary) -> bool: return e.rect.position.y < 760 and str(e.text) in ["1","2","3","4","5","6","7"])
	check(numbers.size() >= 7,"对面的格号没标全")
	check(not page.audit.any(func(e: Dictionary) -> bool: return str(e.text).contains(".0")),"格号写成了小数")
	for e: Dictionary in numbers:
		# 统筹 12-28 界面零件：格号写在对方横杆的格号底上（中心 y≈341），物品从横杆下面挂起；格号不越过横杆下沿
		check(e.rect.end.y <= 298+27+33,"格号压在物品上 %s" % [e.rect])
	# 对面板材条的三段分界和下面架子的格子分界严丝合缝；「我的」那条不再单画
	var split: Array = rack.edges()
	var bars: Array = page.get("plank_rects")
	check(bars.size() == 3,"对面板材条不是三段")
	for i: int in bars.size():
		check(absf(bars[i].position.x-(split[i]+3)) < 1 and absf(bars[i].end.x-(split[i+1]-3)) < 1,"第 %d 段板材条和格子分界对不上 %s %s" % [i+1,bars[i],split])
	check(not page.audit.any(func(e: Dictionary) -> bool: return e.text == "我的" and e.rect.position.y < 760),"「我的」板材条还在")
	# 指到我的第 1 格滚蛋，框出对面第 1 格的大木盆；指到大木盆（三格，开口在中间第 2 格），框出我第 2 格的钟。
	# 按样例里当时的货：指到我第一件，框出对面盖住同一格的那件
	var mine: Dictionary = page.view.shelf.items[0]
	var facing: String = ""
	for i: int in foe.size():
		if int(foe[i].cell) <= int(mine.cell) and int(mine.cell) < int(foe[i].cell)+int(foe[i].cells):
			facing = "foe%d" % i
	page.point_at(page.zone("own%d" % int(mine.uid)).rect.get_center())
	await redraw(page)
	check(page.get("opposed") == ([facing] if facing != "" else []),"指到我第一件没框出正对面的物品 %s 应 %s" % [page.get("opposed"),facing])
	# 按样例里当时的货：找对面一件一格的，正对面就是我这边盖住同一格的那件
	var one: int = -1
	for i: int in foe.size():
		if int(foe[i].cells) == 1:
			one = i
			break
	var across: int = 0
	for c: Dictionary in page.view.shelf.items:
		if one >= 0 and int(c.cell) <= int(foe[one].cell) and int(foe[one].cell) < int(c.cell)+int(c.cells):
			across = int(c.uid)
	page.point_at(page.zone("foe%d" % one).rect.get_center())
	await redraw(page)
	check(page.get("opposed") == ["own%d" % across],"指到对面那件没框出正对面的物品 %s" % [page.get("opposed")])
	page.free()

func carry(page: Screen, from: String, to: String) -> void:
	page.trigger(from)
	await redraw(page)
	page.trigger(to)
	await redraw(page)

## 6：拖到一格上，按先后插进去，别的让位；一次 arrange 交给骨架，预览给的是同一个动作。
## 按样例里当时的货算（17 之后样例按引擎重出）：架子是满的，背包里有一格的小件。
func order_of(page: Screen) -> Array:
	var items: Array = page.view.shelf.items.duplicate()
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.cell) < int(b.cell))
	return items.map(func(c: Dictionary) -> int: return int(c.uid))

## 把 uid 那件挪到第 cell 格起头：先拿掉它，排在原来盖住 cell 那件的前面（从里往外数格数）。
func expected(page: Screen, uid: int, cell: int) -> Array:
	var order: Array = order_of(page).filter(func(u: int) -> bool: return u != uid)
	var sizes := {}
	for c: Dictionary in page.view.shelf.items:
		sizes[int(c.uid)] = int(c.cells)
	var at: int = 1
	var k: int = 0
	while k < order.size() and at+sizes[order[k]] <= cell:
		at += sizes[order[k]]
		k += 1
	order.insert(k,uid)
	return order

func t6() -> void:
	var page := await open("rack")
	var first: Dictionary = page.view.shelf.items[0]
	var last: Dictionary = page.view.shelf.items.back()
	var want: Array = expected(page,int(first.uid),4)
	await carry(page,"own%d" % int(first.uid),"cell4")   # 第一件往外拖到第 4 格：中间的往里让
	check(sent == [{"do":"arrange","order":want,"start":1}],"第一件拖到第 4 格 %s 应 %s" % [sent,want])
	page.free()
	page = await open("rack")
	want = expected(page,int(last.uid),2)
	await carry(page,"own%d" % int(last.uid),"cell2")   # 最后一件往里拖到第 2 格：后面的都往外让
	check(sent == [{"do":"arrange","order":want,"start":1}],"最后一件拖到第 2 格 %s 应 %s" % [sent,want])
	page.free()
	page = await open("rack")
	var wide: Dictionary = {}
	for c: Dictionary in page.view.shelf.items:
		if int(c.cells) == 2:
			wide = c
			break
	page.trigger("own%d" % int(wide.uid))   # 两格的拖到第 6 格：放得下就照预览排
	await redraw(page)
	var z: Dictionary = page.zone("cell6")
	var preview: Dictionary = page.hover_action(z,page.held.card)
	page.trigger("cell6")
	await redraw(page)
	check(sent.size() == 1 and sent[0] == preview and sent[0].do == "arrange","两格的拖到第 6 格 %s 预览 %s" % [sent,preview])
	page.free()
	page = await open("rack")
	var spare: int = int(page.view.bag.items[0].uid)
	await carry(page,"own%d" % spare,"cell3")   # 背包里的拖进满的架子：放不下才说
	check(sent.is_empty() and page.message != "","满架拖进背包里的物品没说放不下 %s「%s」" % [sent,page.message])
	page.free()
	# 空格照旧是一步 move，不让别人挪
	var v: Dictionary = Samples.data("rack")
	var gone: Dictionary = v.shelf.items[3]
	v.shelf.items = v.shelf.items.filter(func(c: Dictionary) -> bool: return int(c.uid) != int(gone.uid))
	page = await open(v)
	await carry(page,"own%d" % int(first.uid),"cell%d" % int(gone.cell))
	check(sent == [{"do":"move","uid":int(first.uid),"cell":int(gone.cell)}],"拖到空格应是 move %s" % [sent])
	page.free()

## 21：拖到不成的地方，自动放回原处并说为什么，手上不留东西。
func t21() -> void:
	var page := await open("rack")
	await carry(page,"own%d" % int(page.view.bag.items[0].uid),"cell3")
	check(page.held.is_empty(),"放不下以后东西还粘在手上")
	check(page.message != "","放不下没说为什么")
	page.free()
	var v: Dictionary = Samples.data("map")
	v.can = ["go"]
	page = await open(v)
	page.take(page.zone("own1"))
	await redraw(page)
	page.trigger("cell3")
	await redraw(page)
	check(page.held.is_empty() and page.message != "" and sent.is_empty(),"不能挪时没放回原处 held=%s「%s」" % [page.held.get("id"),page.message])
	page.free()

## 7：连点两下误选对话。选项不出现在「再听一句」的位置；刚出来半秒内不接点击；
## 「一口气听完」把几句全摆出来，不是跳过。
func t7() -> void:
	var more := Rect2(1360,942,480,98)
	var page := await open("event")
	page.trigger("all")
	await redraw(page)
	# 第七轮试玩：点了「跳过对话」直接到选项（原来先摆整段对白、再点「去选择」）；选项不压「再听一句」那块
	check(not page.zone("answer0").is_empty() and page.zone("heard").is_empty(),"跳过对话后没直接到选项")
	for i: int in page.body.choices.size():
		var z: Dictionary = page.zone("answer%d" % i)
		check(not z.is_empty() and not z.rect.intersects(more),"第 %d 个选项压在「再听一句」的位置 %s" % [i+1,z.get("rect")])
	# 选项刚出来，连点一下不算
	page.trigger("answer0")
	await process_frame
	check(sent.is_empty(),"选项刚出来就接了点击 %s" % [sent])
	await create_timer(0.6).timeout
	page.trigger("answer0")
	await process_frame
	check(sent.size() == 1 and sent[0].do == "choose","过了半秒还点不动选项 %s" % [sent])
	page.free()
	# 一句一句听到最后，再点「再听一句」的位置也不会落到选项上
	page = await open("event")
	for i: int in page.body.lines.size():
		page.trigger("more")
		await redraw(page)
	page.point_at(more.get_center())
	page.click(true)
	page.click(false)
	await process_frame
	check(sent.is_empty(),"在「再听一句」那里多点一下选中了对话 %s" % [sent])
	page.free()

## 8（主人 12-27 改）：名词解释一栏大字，30 个词全列，不再分「碰到过的」和「全部」；卡底的词点一下直接到那条；按 H 打开。
func t8() -> void:
	Notes.reset()
	var page := await open("pause")
	page.trigger("terms")
	await redraw(page)
	check(page.overlay == "terms","暂停单进不了名词解释")
	check(not page.zone("word_桶").is_empty(),"第一个词没列出来")
	var sizes: Array = page.audit.filter(func(e: Dictionary) -> bool: return e.box.position.y > 110).map(func(e: Dictionary) -> int: return int(e.size))
	check(sizes.filter(func(n: int) -> bool: return n >= 30).size() >= 4,"字没放大 %s" % [sizes])
	page.free()
	# H 在白天的页面上直接打开，Esc 关回原页
	page = await open("map")
	page.key(KEY_H)
	await redraw(page)
	check(page.overlay == "terms","按 H 没打开词表")
	page.key(KEY_ESCAPE)
	await redraw(page)
	check(page.overlay == "" and sent.is_empty(),"Esc 没回到路口 %s %s" % [page.overlay,sent])
	page.free()
	# 卡底的词点一下直接到那条
	Notes.reset()
	var v: Dictionary = Samples.data("rack")
	for c: Dictionary in v.shelf.items:
		c.terms = ["快进","泥巴","固定"]
	v.shelf.live = []
	page = await open(v)
	page.point_at(page.zone("own1").rect.get_center())
	await redraw(page)
	var peek: Variant = page.get("peek")
	check(peek != null and not peek.note_boxes.is_empty(),"指到物品没出词脚注")
	if peek != null and not peek.note_boxes.is_empty():
		var note: Dictionary = peek.note_boxes[0]
		page.point_at(note.rect.get_center())
		page.click(true)
		page.click(false)
		await redraw(page)
		check(page.overlay == "terms" and page.book.current == note.key,"点卡底的词没跳到那一条 %s %s" % [page.overlay,note.key])
	page.free()

## 9：新开的东西第二天清早用一屏讲：一句话加一张小图，教完就能马上试；看完发 morning_read。
func t9() -> void:
	var v: Dictionary = Samples.data("map")
	v.top["morning"] = {"title":"Morning 3","items":[
		{"what":"nest","name":"Put inside","who":"隔代","line":"Put a small item inside a big one. Both trigger together.","try_uid":1,"try_text":"Drag a 1-slot item onto a big one."},
		{"what":"fam5","name":"Fishing","who":"","line":"Shops now sell Fishing items.","try_uid":0,"try_text":""}]}
	v.top["news"] = [{"who":"倒倒","text":"Here are the six coins I owe you.","kind":"later"}]
	var page := await open(v,true)
	check(page.overlay == "morning","清早没先出那一屏 overlay=%s" % page.overlay)
	var drawn := ""
	for e: Dictionary in page.audit:
		drawn += str(e.text)
	for want: String in ["Morning 3","Put inside","Put a small item","Shops now sell Fishing items.","Drag a 1-slot item onto a big one."]:
		check(drawn.replace(" ","").contains(want.replace(" ","")),"清早那一屏没写：%s" % want)
	for e: Dictionary in page.audit:
		if e.layer >= 1 and (e.rect.end.x > e.box.end.x+2 or e.rect.end.y > 1082):
			check(false,"清早那一屏出框 %s" % e.text)
	check(not page.zone("morning_try").is_empty(),"没有「去试」")
	page.trigger("morning_try")
	await redraw(page)
	check(sent == [{"do":"morning_read"}],"去试没发 morning_read %s" % [sent])
	# 流程清掉清早那一屏以后：先看台词，台词看完手上停在要试的那件，提示条写怎么试
	v.top.morning = null
	page.show_view(v)
	await redraw(page)
	check(page.overlay == "news","清早看完没轮到台词 %s" % page.overlay)
	v.top.news = []
	page.show_view(v)
	await redraw(page)
	check(page.focus_id == "own1" and page.message.contains("onto a big one."),"看完没停在要试的那件 %s「%s」" % [page.focus_id,page.message])
	page.free()

## 9 补：清早那一屏开着时，底下的牌和按钮点不到、拖不起来；键盘除了这一屏自己的两个按钮（回车、空格）和 Esc 暂停，别的键都不动。
## （验收自动打整局时清早那一屏一直没人点，底下照样在买卖；那是机器人直接交动作，真玩家这里得确实挡住。）
func t9_block() -> void:
	for base: String in ["shop","map","rack"]:
		var plain := await open(base)
		var below: Array = plain.zones.duplicate(true)
		plain.free()
		var v: Dictionary = Samples.data(base)
		v.top["morning"] = {"title":"Morning 3","items":[
			{"what":"nest","name":"Put inside","who":"隔代","line":"Put a small item inside.","try_uid":1,"try_text":"Drag a 1-slot item onto a big one."}]}
		var page := await open(v)
		check(page.overlay == "morning","%s 清早那一屏没出来" % base)
		var ids: Array = page.zones.map(func(z: Dictionary) -> String: return z.id)
		check(ids.all(func(id: String) -> bool: return id in ["morning_read","morning_try"]),"%s 清早那一屏开着还能点 %s" % [base,ids])
		var hit := 0
		for z: Dictionary in below:
			if not page.hit((z.rect as Rect2).get_center()).is_empty():
				continue   # 正好落在这一屏自己的按钮上
			page.point_at((z.rect as Rect2).get_center())
			page.click(true)
			page.point_at((z.rect as Rect2).get_center()+Vector2(40,30))   # 按住拖一下
			page.click(false)
			hit += 1
		await redraw(page)
		check(hit > 3,"%s 底下没几样可试 %d" % [base,hit])
		check(sent.is_empty() and page.held.is_empty() and page.overlay == "morning","%s 点底下的东西有反应 %s held=%s overlay=%s" % [base,sent,page.held,page.overlay])
		for k: Key in [KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7,KEY_8,KEY_9,KEY_H,KEY_Q,KEY_E,KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]:
			page.key(k)
		await redraw(page)
		check(sent.is_empty() and page.overlay == "morning","%s 按键动了底下 %s overlay=%s" % [base,sent,page.overlay])
		check(page.focus_id in ["","morning_read","morning_try"],"%s 键盘焦点跑到底下 %s" % [base,page.focus_id])
		page.key(KEY_ESCAPE)
		check(sent == [{"do":"pause"}],"%s Esc 没暂停 %s" % [base,sent])
		page.free()

## 13：挑一件塞托付，指到就写「放进去：……」（按预览里变了的那一行）；不能选写原因。
func t13() -> void:
	var v: Dictionary = Samples.data("pick")
	var preview := func(action: Dictionary) -> Dictionary:
		if int(action.get("i",-1)) == 1:
			return {"ok":false,"error":"Already full.","cards":[],"drops":[],"money":0}
		return {"ok":true,"error":"","money":0,"drops":[],"cards":[{"cell":1,"id":"gundan","where":"shelf",
			"now":{"lines":[{"on":"Every 3s: drop a 9 ball.","do":"","to":"","limit":""}],"n":9},
			"after":{"lines":[{"on":"Every 3s: drop a 12 ball.","do":"","to":"","limit":""}],"n":12}}]}
	v["preview"] = preview
	var page := await open(v)
	var drawn := ""
	for e: Dictionary in page.audit:
		drawn += str(e.text)
	drawn = drawn.replace(" ","")
	check(drawn.contains("Inside:") and drawn.contains("12ball"),"指到能塞的那件没写放进去会怎样")
	var z: Dictionary = page.zone("pick1")
	check(not z.is_empty() and z.why == "Already full." and drawn.contains("Alreadyfull."),"不能塞的那件没写原因 %s" % [z.get("why")])
	page.trigger("pick1")
	await redraw(page)
	check(sent.is_empty() and page.message.contains("Already full."),"点不能塞的那件没说原因 %s「%s」" % [sent,page.message])
	page.free()

## 1：肚子没开时卡上那一格写「第三天开」，拖过去也说这句，不装也不挪。
func t1() -> void:
	var slots := Copy.slots({"belly":null,"belly_lock":"Opens Day 3","cells":2},0)   # 只有大件有肚子（主人 12-27）
	check(slots[2] == "Opens Day 3","卡上肚那一格没写第几天开 %s" % [slots])
	check(Copy.slots({"belly":{"kind":"空","name":""},"belly_lock":null},0)[2] == "","肚子开了还写着")
	var v: Dictionary = Samples.data("rack")
	v.top["opens"] = {"nest":"Opens Day 3"}
	v.can = v.can.filter(func(a: String) -> bool: return a != "nest")
	for c: Dictionary in v.shelf.items:
		c.belly_lock = "Opens Day 3"
	var page := await open(v)
	var big: int = 0
	for c: Dictionary in v.shelf.items:
		if int(c.cells) > 1 and big == 0:
			big = int(c.uid)
	await carry(page,"own1","own%d" % big)   # 一格的拖到两格的身上：想放进去
	check(sent.is_empty(),"肚子没开还把动作交出去了 %s" % [sent])
	check(page.message.contains("Opens Day 3") and page.held.is_empty(),"拖过去没说第几天开「%s」" % page.message)
	page.free()
	# 合档同理：同名同档拖到一起，没开时说第几天开
	v = Samples.data("rack")
	v.top["opens"] = {"merge":"Opens Day 2"}
	v.can = v.can.filter(func(a: String) -> bool: return a != "merge")
	var twin: Dictionary = v.shelf.items[2].duplicate(true)
	twin.uid = 99
	v.bag.items.append(twin)
	page = await open(v)
	await carry(page,"own99","own%d" % int(v.shelf.items[2].uid))
	check(sent.is_empty() and page.message.contains("Opens Day 2"),"同名同档拖到一起没说合档第几天开 %s「%s」" % [sent,page.message])
	page.free()

## 10：小板野物进场前写难度，选中勾签不挡字。
func t10() -> void:
	for big: bool in [false,true]:
		for w: String in ["Easy","Normal","Hard"]:
			var v := Samples.data("fork-roadside")
			v.body.options[2]["weight"] = w
			var page := await open(v,big)
			page.trigger("path2")
			await redraw(page)
			check(rendered_copy(page).contains("Roadside fight · Moving Ants"),"右栏没写路边战斗对象")
			var labels := page.audit.filter(func(e: Dictionary) -> bool: return e.text == w)
			check(labels.size() == 1,"小板没写「%s」" % w)
			for e: Dictionary in labels:
				check(e.rect.end.x < page.zone("path2").rect.end.x-71,"「%s」压住勾签" % w)
				check(e.size >= (30 if big else 24),"「%s」字号太小" % w)
			failed += inspect_layout("roadside "+w,page)
			page.free()

## 17：今晚的对手就是收托付的人，傍晚前那页能直接交给它（rack 的 deliver），它先收，再压。
func t17() -> void:
	var v: Dictionary = Samples.data("rack")
	v.body["deliver"] = [{"uid":2,"quest":"yi_bao_chang_ding","name":"Bag of Long Nails","to":"过堂"}]
	var page := await open(v)
	var z: Dictionary = page.zone("deliver0")
	check(not z.is_empty() and z.action == {"do":"deliver","uid":2},"傍晚前没有当面交的按钮 %s" % [z.get("action")])
	var drawn := ""
	for e: Dictionary in page.audit:
		drawn += str(e.text)
	check(drawn.replace(" ","").contains("BagofLongNails") and drawn.contains("Pipe") and not drawn.contains("过堂"),"按钮没写交什么、交给谁（外号不上画面）")
	check(not page.zone("fight").is_empty() and not page.zone("fight").rect.intersects(z.rect),"「压」被挤掉了或和交货按钮重叠")
	page.trigger("deliver0")
	await redraw(page)
	check(sent == [{"do":"deliver","uid":2}],"点了没交 %s" % [sent])
	page.free()
	v.body.deliver = []
	page = await open(v)
	check(page.zone("deliver0").is_empty(),"没有能当面交的还出了按钮")
	page.free()

## 12：托付牌写实给的总数（quests[].gain），照骨架原样写，不自己算。
func t12() -> void:
	var v: Dictionary = Samples.data("map")
	v["quests"] = [{"id":"q","uid":1,"name":"Bag of Long Nails","from":"封口","want":"撑着","gain":"23 coins","text":"Pin its pieces where they land.","nights_left":2,"ready":false}]
	var page := await open(v)
	page.trigger("quests")
	await redraw(page)
	var drawn := ""
	for e: Dictionary in page.audit:
		drawn += str(e.text)
	check(page.overlay == "quests" and drawn.contains("23 coins"),"托付牌没写实给的 23 coins")
	page.free()
	v.quests[0].want = "任选"
	page = await open(v)
	page.trigger("quests")
	await redraw(page)
	drawn = ""
	for e: Dictionary in page.audit:
		drawn += str(e.text)
	check(drawn.contains("to anyone") and not drawn.contains("任选"),"任选收件人漏出内部编号")
	page.free()

## 22：第一屏「我」在右，和战斗里一样；沉下去的是右边我的斗。
func t22() -> void:
	var page := await open("title-fill")
	page.set("elapsed",3.75)
	await redraw(page)
	var at: Dictionary = page.get("scoop_at")
	check(at.has("You") and at.has("Rival") and at["You"].x > at["Rival"].x,"第一屏「我」不在右边 %s" % [at])
	check(at.has("You") and at["You"].y > at["Rival"].y,"第一屏沉下去的不是我这头 %s" % [at])
	page.free()
