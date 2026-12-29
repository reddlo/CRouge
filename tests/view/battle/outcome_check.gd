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
	view.show_outcome({"winner":0,"gain":{"money":5,"items":[{"name":"Magnifier"}]},"high":1})
	view._redraw()
	await process_frame
	await process_frame
	var texts := ""
	for e: Dictionary in Cut.tracked(view._overlay):
		texts += str(e.text)+"|"
	for want: String in ["You win!|","Got: 5 coins, Magnifier|","Lives left: 2|","Continue|","Replay|"]:
		if not texts.contains(want):
			bad.append("收场没写「%s」" % want.trim_suffix("|"))
	view._click(HUD.OUTCOME_AGAIN.get_center())
	if not view.playing or view.clock > 0.5:
		bad.append("重看战斗没从头放")
	if went[0] != 0:
		bad.append("重看战斗就走了")
	view.seek_seconds(view.replay.score.duration)
	view._click(HUD.OUTCOME_GO.get_center())
	if went[0] != 0:
		bad.append("收场刚亮出来就被点走了")
	view._outcome_since -= 1000
	view._click(HUD.OUTCOME_GO.get_center())
	if went[0] != 1:
		bad.append("点「继续」没走 %d" % went[0])
	# 试玩五 0468：路边战斗赢、输都停在收场，玩家点了才走
	view.seek_seconds(view.replay.score.duration)
	view.show_outcome({"winner":0,"kind":"wild","gain":{"money":2,"items":[{"name":"Round Tray"}]},"lives":3})
	view._redraw()
	await process_frame
	texts = ""
	for e: Dictionary in Cut.tracked(view._overlay):
		texts += str(e.text)+"|"
	for want: String in ["You win!|","Got: 2 coins, Round Tray|","You won the roadside fight"]:
		if not texts.contains(want):
			bad.append("路边战斗收场没写「%s」" % want.trim_suffix("|"))
	view._process(3.0)
	if went[0] != 1:
		bad.append("路边战斗收场自己走了 %d" % went[0])
	view.show_outcome({"winner":1,"kind":"wild","gain":{},"lives":3})
	view._redraw()
	await process_frame
	texts = ""
	for e: Dictionary in Cut.tracked(view._overlay):
		texts += str(e.text)+"|"
	for want: String in ["You lost|","You lost the roadside fight"]:
		if not texts.contains(want):
			bad.append("路边战斗输了没写「%s」" % want.trim_suffix("|"))
	view._outcome_since -= 1000
	view._click(HUD.OUTCOME_GO.get_center())
	if went[0] != 2:
		bad.append("路边战斗输了点「继续」没走 %d" % went[0])
	_playtest4(view,bad)
	_tip(bad)
	# 第七轮试玩：「放了 552」读不出算没算倍数——写原重，再说落在哪段、再算几倍；赢输都这样
	for side: int in [0,1]:
		var line: String = HUD.push_line(view.frame,side)
		if line != "" and not (line.contains(" weight,") and (line.contains("(x") or line.contains("(only x"))):
			bad.append("出力那句没写清原重和倍数：" + line)
	_banners(bad)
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
	var raw := "When you're heavier: drop a 9 block in their outer zone."
	var card := Replay.foe_voice({"says":[{"text":raw,"marks":Replay.Phrase.marks_of(raw)}]})
	var said: Dictionary = card.says[0]
	if said.text != "When your rival is heavier: drop a 9 block in your outer zone.":   # 写作线 12-27：对手一边叫「对手」不叫「它」
		bad.append("对方的卡没换口气：" + str(said.text))
	if not said.marks.any(func(m: Dictionary) -> bool: return m.kind == "num" and int(m.at) == said.text.find("9")):
		bad.append("换口气后上色位置没重算")
	# 试玩五：两行写开，写真倍数和哪一段
	var note := {"head":"Inner weight x2","short":"Inner x2","left":"Left: 0.5s"}
	var full := Board.lever_lines(note,false)
	if full[0] != "Inner weight x2" or full[1] != "Left: 0.5s" or Board.lever_lines(note,true)[0] != "Inner x2":
		bad.append("压牌写成「%s」" % "／".join(full))


## 第七轮试玩：输了失败框多一句「可以试试：……」，最长的几种写法大字号下两行放得下；赢了不画。
func _tip(bad: PackedStringArray) -> void:
	const HUD := preload("res://src/view/battle/battle_hud.gd")
	const Cut := preload("res://src/view/common/cut_theme.gd")
	if not "OUTCOME_TIP" in HUD.new().get_script().get_script_constant_map():
		bad.append("失败框没有「可以试试」那一行")
		return
	var keep := Cut.text_scale
	for scale: float in [1.0,1.25]:
		Cut.text_scale = scale
		for tip: String in ["Try slot 8 for the iron ball (Outer x3).\nIt always landed in Middle x2.",
				"Find a second level 3 helmet to merge.\nTheir helmet dropped 12120. Your cart dropped 4410.",
				"6 nails left. Be 12150 heavier to pop one.\nYour best lead was 11918 at 22s.",
				"Try adding a part.\nClick Parts above the bag, then pick an item.",
				"Put the helmet in your cart.\nThere's room inside."]:
			for i: int in 2:
				var box: Rect2 = [HUD.OUTCOME_TIP,HUD.OUTCOME_TIP_WHY][i]
				var font: Font = Cut.title() if i == 0 else Cut.body()
				var wide := font.get_string_size(tip.get_slice("\n",i),HORIZONTAL_ALIGNMENT_LEFT,-1,24).x   # Cut.text 最小缩到 24
				if wide > box.size.x:
					bad.append("「%s」最小字也放不下一行（字号 %.2f）" % [tip.get_slice("\n",i),scale])
				for ch: String in tip.get_slice("\n",i):
					if not font.has_char(ch.unicode_at(0)):
						bad.append("建议句缺字「%s」" % ch)
	Cut.text_scale = keep


## 统筹（第五轮）：横条一秒最多一条；快进不到 0.5 秒、加减不到总重 2% 的不出。
func _banners(bad: PackedStringArray) -> void:
	const View2 := preload("res://src/view/battle/battle_view.gd")
	var checked := 0
	for name: String in ["day3-1","day5-0","day8-1"]:
		var b := F.battle(name)
		b.opts.autoplay = false
		var v := View2.new()
		root.add_child(v)
		assert(v.setup(b.me,b.foe,b.log,F.items(),b.opts))
		var game = v.replay
		var at: Array[float] = []
		for i: int in game.banner_ok:
			checked += 1
			var e: Dictionary = b.log[i]
			var t: float = game.score.starts[i]
			if at.any(func(x: float) -> bool: return absf(x-t) < 1.0):
				bad.append("%s 一秒内出了两条横条（第 %d 条）" % [name,i])
			at.append(t)
			var change := absi(game.diff_changes[i])
			if change > 0 and change < 0.02*maxi(1,game.totals[i]) and not game.score.decisive.has(i):
				bad.append("%s 第 %d 条只加减 %d 也出了横条" % [name,i,change])
		v.free()
	if checked == 0:
		bad.append("样本里一条横条都没出")
