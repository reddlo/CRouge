extends "res://tests/view/screens/round3.gd"
## day3 前那批（统筹 12-27 第二封）界面这半。每条一个函数，号对号。

func run() -> void:
	for name: String in ["d2","d5","d7","d8","d8b","d10","d11","d12"]:
		var before := failed
		await call(name)
		done.append(name+("" if failed == before else "✗"))
	print("DAY3 ",done)
	print("DAY3 PASS" if failed == 0 and done.size() > 0 else "DAY3 FAIL %d" % failed)
	quit(1 if failed else 0)

## 2：换屏后 0.4 秒内主按钮不接点击和回车；过了就接。
func d2() -> void:
	Screen.guard_seconds = 0.4
	var page := await open("map")
	page.chosen = 0
	page.queue_redraw()
	await process_frame
	var go: Dictionary = page.zone("go")
	check(not go.is_empty(),"路口没有前往")
	page.point_at(go.rect.get_center())
	page.click(true)
	page.click(false)
	page.key(KEY_ENTER)
	await process_frame
	check(sent.is_empty(),"换屏 0.4 秒内主按钮还接了 %s" % [sent])
	await create_timer(0.5).timeout
	page.point_at(go.rect.get_center())
	page.click(true)
	page.click(false)
	await process_frame
	check(sent.size() == 1 and sent[0].get("do") == "go","过了 0.4 秒主按钮不接 %s" % [sent])
	Screen.guard_seconds = -1.0
	page.free()

## 5：对方架子画成镜像，悬停对方的卡把左右对调着写。
func d5() -> void:
	var Replay := preload("res://src/view/battle/battle_replay.gd")
	var m: Dictionary = Replay._mirrored({"lines":[{"on":"When the item on the right drops a piece: ","do":"the item on the left skips ahead 2s.","to":"","limit":""}],"says":[{"text":"When the item on the right drops a piece: the item on the left skips ahead 2s.","marks":[]}]})
	check(str(m.lines[0].on).contains("on the left") and str(m.lines[0].do).contains("on the right"),"对方卡的 lines 没对调 %s" % [m.lines])
	check(str(m.says[0].text).contains("on the left") and str(m.says[0].text).contains("on the right skips ahead"),"对方卡的 says 没对调 %s" % [m.says])

## 7：1 格的物品不写「里面装着：第三天开」，大件才写。
func d7() -> void:
	var small: Array[String] = Copy.slots({"cells":1,"belly_lock":"Opens Day 3"},0)
	var big: Array[String] = Copy.slots({"cells":2,"belly_lock":"Opens Day 3"},0)
	check(small[2] == "","1 格的物品也写了第三天开")
	check(big[2] == "Opens Day 3","大件没写第三天开")

## 8：路口卡写难度、「需要：……」，奖励空串不画；「交给」牌子只认 deliver。
func d8() -> void:
	var Map := preload("res://src/view/screens/map.gd")
	var line: String = Map.gain_line({"kind":"事","need":"Need: Bag of Long Nails","reward":""})
	check(line == "Need: Bag of Long Nails","需要那行不对：%s" % line)
	check(not Map.gain_line({"kind":"事","need":"","reward":""}).contains("Reward"),"奖励空串还画了「奖励」")
	var v: Dictionary = Samples.data("map")
	v.body.options[0]["weight"] = "Hard"
	var page := await open(v)
	var text := ""
	for e: Dictionary in page.audit:
		text += str(e.text)
	check(text.contains("Difficulty: Hard"),"路口卡没写难度")
	page.free()

## 10：半价写「半价」并划掉原价；店主名字旁写这家店的特色。
func d10() -> void:
	var v: Dictionary = Samples.data("shop")
	v.body.goods[0]["half"] = true
	v.body["trait"] = "1-slot items cost half."
	var page := await open(v)
	var text := ""
	for e: Dictionary in page.audit:
		text += str(e.text)
	check(text.contains("Half"),"半价货没写半价")
	check(text.contains(str(int(v.body.goods[0].price)*2)),"半价没写原价")
	check(text.contains("1-slot items cost half."),"店的特色没写")
	page.free()

## 11：小结胜负读 body.won，明天的预告一行一行画。
func d11() -> void:
	var v: Dictionary = Samples.data("night")
	v.body["won"] = "draw"
	v.body["tomorrow_lines"] = ["Day 2:","+1 slot","Merge matching items."]
	var page := await open(v)
	var rows: Array = page.audit.map(func(e: Dictionary) -> String: return str(e.text))
	check(rows.any(func(t: String) -> bool: return t.contains("Tie")),"平局没写平局")
	for want: String in ["Day 2:","+1 slot"]:
		check(rows.has(want),"明天的预告没一行一行画：%s" % want)
	page.free()

## 12：右侧卡出现「委托」时带上它的名词解释。
func d12() -> void:
	Notes.reset()
	var keys: Array[String] = Notes.keys({"id":"x","terms":[],"belly":{"kind":"托付","name":"Bag of Long Nails"}})
	check(keys.has("委托"),"装着委托的卡没带委托的解释 %s" % [keys])
	Notes.reset()

## 8 续：路口给的难度，进了路边战斗页也写（骨架那页 body 里没有 weight，界面按名字从路口带过来）。
func d8b() -> void:
	var w: Dictionary = Samples.data("wild")
	var name: String = str(w.body.options[0].name)
	var m: Dictionary = Samples.data("map")
	m.body.options[0]["kind"] = "小板"
	m.body.options[0]["name"] = name
	m.body.options[0]["weight"] = "Hard"
	var page := await open(m)
	page.free()
	for o: Dictionary in w.body.options:
		o.erase("weight")
	page = await open(w)
	var text := ""
	for e: Dictionary in page.audit:
		text += str(e.text)
	check(text.contains("Difficulty: Hard"),"路边战斗页没把路口的难度带过来")
	page.free()
