extends SceneTree
## 对手卡的口气全游戏一个入口（统筹 第五轮）：白天各页走 Copy.says / Copy.rows（foe_view），
## 战斗里走 battle_replay.foe_voice。324 件 × 4 级，两边换出来的每一句、★ 那行必须一字不差，标色位置也一样。
const Copy := preload("res://src/view/common/card_copy.gd")
const Replay := preload("res://src/view/battle/battle_replay.gd")
var bad := PackedStringArray()

func _initialize() -> void:
	var cards := 0
	var lines := 0
	for id: String in RunData.items().keys():
		for tier: int in 4:
			var c: Dictionary = RunCards.card({"uid":1,"id":id,"tier":tier,"cell":1})
			cards += 1
			var day := c.duplicate(true)
			day["foe_view"] = true
			var fight: Dictionary = Replay.foe_voice(c)
			var a: Array = Copy.says(day)
			var b: Array = Copy.says(fight)
			if a.size() != b.size():
				bad.append("%s %d 级 句数不同 %d / %d" % [id,tier+1,a.size(),b.size()])
				continue
			for i: int in a.size():
				lines += 1
				if str(a[i].text) != str(b[i].text):
					bad.append("%s %d 级：白天「%s」｜战斗「%s」" % [id,tier+1,a[i].text,b[i].text])
				elif str(a[i].get("marks",[])) != str(b[i].get("marks",[])):
					bad.append("%s %d 级 标色不同：%s" % [id,tier+1,a[i].text])
			var ra: Array = Copy.rows(day)
			var rb: Array = Copy.rows(fight)
			if ra != rb:
				bad.append("%s %d 级 旧行不同" % [id,tier+1])
			if c.get("star") is Dictionary:
				lines += 1
				var sa := Copy.pov_text(str(c.star.text))
				var sb := str(fight.star.text)
				if sa != sb:
					bad.append("%s %d 级 解锁行：白天「%s」｜战斗「%s」" % [id,tier+1,sa,sb])
	for line: String in bad.slice(0,15):
		printerr(line)
	if bad.is_empty() and cards == RunData.items().size()*4 and lines > cards:
		print("POV_PASS %d 张卡 %d 句，白天和战斗的对手卡一字不差" % [cards,lines])
	else:
		print("POV_FAIL ",bad.size()," 处")
	quit(0 if bad.is_empty() else 1)
