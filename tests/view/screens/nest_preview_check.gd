extends SceneTree
## 第五轮 18：所有大件×所有小件，「放进去」的预览和真放进去以后的卡一字一句比（按每一句比，不按整张）。
## 用法：godot --headless --path . -s res://tests/view/screens/nest_preview_check.gd -- [起点] [件数]
func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var ids: Array = RunData.items().keys()
	ids.sort()
	var bigs: Array = ids.filter(func(i: String) -> bool: return int(RunData.item(i).get("cells",1)) >= 2)
	var smalls: Array = ids.filter(func(i: String) -> bool: return int(RunData.item(i).get("cells",1)) == 1)
	var from: int = int(args[0]) if args.size() > 0 else 0
	var count: int = int(args[1]) if args.size() > 1 else bigs.size()
	var base := RunFlow.new_run(7,"plain",0,{"runs":6})
	while int(base["day"]) < 5:
		RunFlow.start_day(base)
	base["phase"] = "map"   # 路口上能整理架子（第 5 天起铺木板那一步不能挪）
	var pairs := 0
	var bad: Array[String] = []
	var t0 := Time.get_ticks_msec()
	for big: String in bigs.slice(from,from+count):
		for small: String in smalls:
			var s: Dictionary = base.duplicate(true)
			s["shelf"] = []
			s["bag"] = []
			RunShelf.place_new(s,RunShelf.new_item(s,big,0))
			RunShelf.place_new(s,RunShelf.new_item(s,small,0))
			var host: int = int(s["shelf"][0]["uid"])
			var inner: int = int(s["shelf"][1]["uid"])
			var a := {"do":"nest","uid":inner,"into":host}
			var pre: Dictionary = RunFlow.preview(s,a)
			if not pre.get("ok",false):
				if pairs == 0 and bad.is_empty() and OS.get_cmdline_user_args().has("--why"):
					print("不成：",big,"←",small," ",pre.get("error"))
				continue
			pairs += 1
			var done: Dictionary = RunFlow.act(s,a)
			if not done.ok:
				bad.append("%s←%s 预览说成，真做不成：%s" % [big,small,done.error])
				continue
			var want: Array = []
			for c: Dictionary in pre.get("cards",[]):
				if str(c.get("id","")) == big and c.get("after") is Dictionary:
					want = c.after.get("lines",[]).map(func(l: Dictionary) -> String: return str(l.get("on","")))
			var got: Array = []
			for l: Dictionary in RunLive.cards(done.state):
				if str(l.get("id","")) == big:
					got = l.get("lines",[]).map(func(x: Dictionary) -> String: return str(x.get("on","")))
			if want != got:
				bad.append("%s←%s 预览 %s 真的 %s" % [big,small,want,got])
	print("大件 %d 件×小件 %d 件，能放的 %d 对，预览和真的不一样 %d 对，用时 %d 毫秒" % [mini(count,bigs.size()-from),smalls.size(),pairs,bad.size(),Time.get_ticks_msec()-t0])
	for line: String in bad.slice(0,30):
		print("  ",line)
	print("NEST_PREVIEW_PASS" if bad.is_empty() else "NEST_PREVIEW_FAIL %d" % bad.size())
	quit(0 if bad.is_empty() else 1)
