extends SceneTree
## 胜负页对手那句（统筹 12-27 写作线第 2 条）：barks.json 里二十位的 you_win、you_lose 全部，普通和大字号各画一遍。
## 每句：至多两行、字不小于 24 像素、不出收场框、不压「继续」和「重看战斗」、不跟胜负字样和下面两行字重叠。
## 没有话（路边野物）时那一块不画。要全局类表，只在 check.py --live 导入过的副本里跑。
const HUD := preload("res://src/view/battle/battle_hud.gd")
const Cut := preload("res://src/view/common/cut_theme.gd")
const Frame := preload("res://src/view/battle/battle_frame.gd")

var bad: Array[String] = []
var drawn := 0

class Canvas extends Control:
	var body: Dictionary = {}
	func _draw() -> void:
		Cut.track(self)
		HUD.draw_outcome(self,load("res://src/view/battle/battle_frame.gd").new(),body)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(1280,720)
	root.content_scale_size = Vector2i(1920,1080)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	var c := Canvas.new()
	c.size = Vector2(1920,1080)
	root.add_child(c)
	var people: Dictionary = RunData.cached_json("res://data/story/barks.json",{}).get("people",{})
	for large: bool in [false,true]:
		Cut.text_scale = 1.25 if large else 1.0
		for who: String in people:
			for key: String in ["you_win","you_lose"]:
				for b: Variant in people[who].get(key,[]):
					var t := str(b.get("text","")).replace("{seen}","Clay Pot").replace("{foe}","Big Bag")
					t = RegEx.create_from_string("\\{[a-z_:.0-9]+\\}").sub(t,"2007",true)
					await _check(c,{"winner":0 if key == "you_win" else 1,"kind":"night","gain":{"money":3},"lives":2,
						"foe_say":{"who":who,"show":RunWords.who_show(who),"text":t}},large)
		await _check(c,{"winner":0,"kind":"wild","gain":{"money":2,"items":[{"name":"Mouse Trap"}]},"lives":2,"foe_say":{}},large,false)
	print("画了 %d 次" % drawn)
	if drawn < 400:
		bad.append("画得太少：%d" % drawn)
	if bad.is_empty():
		print("OUTCOME_SAY_PASS")
	else:
		for l: String in bad.slice(0,40):
			printerr(l)
		print("OUTCOME_SAY_FAIL")
	quit(0 if bad.is_empty() else 1)

func _check(c: Canvas, body: Dictionary, large: bool, has_say: bool = true) -> void:
	c.body = body
	c.queue_redraw()
	await process_frame
	await process_frame
	drawn += 1
	var tag := "%s%s %s" % [body.foe_say.get("who","野物"),"（大）" if large else "",str(body.foe_say.get("text",""))]
	var texts: Array = Cut.tracked(c)
	var say_rows := texts.filter(func(x: Dictionary) -> bool: return HUD.OUTCOME_SAY.intersects(x.rect) and not ["You win!","You lost","Tie"].has(str(x.text)))
	if has_say and (say_rows.is_empty() or say_rows.size() > 2):
		bad.append("%s：对手那句 %d 行" % [tag,say_rows.size()])
	if not has_say and not say_rows.is_empty():
		bad.append("%s：没有话也画了一块" % tag)
	for x: Dictionary in texts:
		var r: Rect2 = x.rect
		if not HUD.OUTCOME.grow(1).encloses(r):
			bad.append("%s：「%s」出了收场框" % [tag,x.text])
		if r.size.y < 23.5:
			bad.append("%s：「%s」字小于 24 像素" % [tag,x.text])
		if str(x.text) != "Continue" and str(x.text) != "Replay" and (HUD.OUTCOME_GO.intersects(r) or HUD.OUTCOME_AGAIN.intersects(r)):
			bad.append("%s：「%s」压到了按钮" % [tag,x.text])
	for i in texts.size():
		for j in range(i+1,texts.size()):
			var a: Rect2 = texts[i].rect
			var b: Rect2 = texts[j].rect
			if a.intersection(b).get_area() > 4.0 and not (HUD.OUTCOME_GO.encloses(a) or HUD.OUTCOME_AGAIN.encloses(a)):
				bad.append("%s：「%s」和「%s」重叠" % [tag,texts[i].text,texts[j].text])
