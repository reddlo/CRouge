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
	view.free()
	for line: String in bad:
		printerr(line)
	print("OUTCOME_PASS" if bad.is_empty() else "OUTCOME_FAIL")
	quit(0 if bad.is_empty() else 1)
