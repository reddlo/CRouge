extends SceneTree
## 15 第五节：战后页拿掉，收场在战斗画面上写胜负、拿到什么、还能输几次，「继续」和小的「重看战斗」。
const View := preload("res://src/view/battle/battle_view.gd")
const HUD := preload("res://src/view/battle/battle_hud.gd")
const F := preload("res://tests/view/battle/fixtures.gd")
const Cut := preload("res://src/view/common/cut_theme.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var bad := PackedStringArray()
	var view := View.new()
	root.add_child(view)
	var b := F.battle("day1-0")
	b.opts.autoplay = false
	assert(view.setup(b.me,b.foe,b.log,F.items(),b.opts))
	var went := [0]
	view.continue_requested.connect(func() -> void: went[0] += 1)
	view.seek_seconds(view.replay.score.duration)
	view.show_outcome({"winner":0,"gain":{"money":5,"items":[{"name":"秤杆"}]},"high":1})
	view._redraw()
	await process_frame
	await process_frame
	var texts := ""
	for e: Dictionary in Cut.tracked(view._overlay):
		texts += str(e.text)+"|"
	for want: String in ["胜利|","拿到：5 金币、秤杆|","还能输 2 次|","继续|","重看战斗|"]:
		if not texts.contains(want):
			bad.append("收场没写「%s」" % want.trim_suffix("|"))
	view._click(HUD.OUTCOME_AGAIN.get_center())
	if not view.playing or view.clock > 0.5:
		bad.append("重看战斗没从头放")
	if went[0] != 0:
		bad.append("重看战斗就走了")
	view.seek_seconds(view.replay.score.duration)
	view._click(HUD.OUTCOME_GO.get_center())
	if went[0] != 1:
		bad.append("点「继续」没走 %d" % went[0])
	# 试玩四（甲 0099）：路边战斗写一句结果，两秒后自己往下走
	view.seek_seconds(view.replay.score.duration)
	view.show_outcome({"winner":0,"kind":"wild","gain":{"money":2,"items":[{"name":"竹匾"}]},"lives":3})
	view._redraw()
	await process_frame
	texts = ""
	for e: Dictionary in Cut.tracked(view._overlay):
		texts += str(e.text)+"|"
	for want: String in ["胜利|","拿到：2 金币、竹匾|","路边战斗赢了"]:
		if not texts.contains(want):
			bad.append("路边战斗收场没写「%s」" % want.trim_suffix("|"))
	view._process(2.1)
	if went[0] != 2:
		bad.append("路边战斗结果没在两秒后往下走 %d" % went[0])
	_playtest4(view,bad)
	view.free()
	for line: String in bad:
		printerr(line)
	print("OUTCOME_PASS" if bad.is_empty() else "OUTCOME_FAIL")
	quit(0 if bad.is_empty() else 1)


## 试玩四其余几条：内部原因不画、对方卡换口气、压牌缩签、顶上那句。
func _playtest4(view: Node, bad: PackedStringArray) -> void:
	const Score := preload("res://src/view/battle/battle_score.gd")
	const Replay := preload("res://src/view/battle/battle_replay.gd")
	const Board := preload("res://src/view/battle/battle_board.gd")
	for why: String in ["两秒","同链"]:
		if not Score.quiet_miss({"k":"没成","x":{"why":why}}):
			bad.append("「%s」还会画出来" % why)
	if Score.quiet_miss({"k":"没成","x":{"why":"没有能吃的块"}}):
		bad.append("对玩家有用的原因被藏了")
	var card := Replay.foe_voice({"says":[{"text":"我方变得更重时：在对方外侧放一个 9 重的方块","marks":[]}]})
	var said: Dictionary = card.says[0]
	if said.text != "它那边变得更重时：在你这边外侧放一个 9 重的方块":
		bad.append("对方的卡没换口气：" + str(said.text))
	if not said.marks.any(func(m: Dictionary) -> bool: return m.kind == "num" and int(m.at) == said.text.find("9")):
		bad.append("换口气后上色位置没重算")
	var chip := Board.lever_chip({"time":"3.8 秒"},"外侧倍数 -1")
	if chip != "×-1 3.8 秒" or Board.lever_chip({"time":"整场"},"内侧不算总重") != "×0 整场":
		bad.append("压牌小签写成「%s」" % chip)
