extends SceneTree
## 文字版入口：一条命令走一步，进度存文件，印出来的就是画面上看得见的东西。
##
## 用法（在仓库根目录）：
##   godot --headless --path . -s src/cli/play_text.gd -- [--dir 存档目录] <命令> [参数…]
## 命令：
##   new [seed] [提法] [难度]   开一局；不给提法就先停在选提法
##   look                        再看一眼现在的画面
##   help                        列命令
##   其余都是动作：go 1 / buy 2 / reroll / sell 7 / move 7 4 / bag 7 / merge 7 9 / nest 7 9 / take_out 9
##                 choose 0 / pick 1 / leave / fight / next
## 存档默认在 RunSave.home()（正式包 user://heavyend/，编辑器引擎 user://dev/），--dir 可以换成任意目录，方便几个人各玩各的。

const POS := {
	"go": ["i"], "buy": ["i"], "choose": ["i"], "pick": ["i"], "sell": ["uid"], "bag": ["uid"], "take_out": ["uid"],
	"move": ["uid", "cell"], "merge": ["a", "b"], "nest": ["uid", "into"], "scrap": ["uid"], "unflaw": ["uid"],
}


func _init() -> void:
	var args := Array(OS.get_cmdline_user_args())
	var dir := RunSave.home()
	if args.size() >= 2 and args[0] == "--dir":
		dir = str(args[1])
		args = args.slice(2)
	if args.is_empty() or args[0] == "help":
		print(_help())
		quit(0)
		return
	var code := run_cmd(dir, args)
	quit(code)


## 命令行参数 → 动作。特别的几种：
##   buy part 1            买倒倒摊上第 1 个散件
##   swap_part 7 口 2      把背囊里第 2 个散件装到 #7 的口上（口/底/衬）
##   swap_part 7 底 #9     拿 #9 整件的底换到 #7 上（倒倒的换件服务）
##   scrap 9 口            拆 #9，留下它的口（不写就是底）
##   unflaw 7 浅浅         把 #7 的毛病卸给浅浅（不写人就挑一位）
func _parse(cmd: String, rest: Array) -> Dictionary:
	var slot_of := {"口": "mouth", "底": "bottom", "衬": "lining", "mouth": "mouth", "bottom": "bottom", "lining": "lining"}
	var action := {"do": cmd}
	if cmd == "lay":
		# lay 0 2 [换第几块]：三选一的第 0 块铺中段；lay spare 0 1：换下来的第 0 块挪到近段
		if rest.size() >= 3 and str(rest[0]) == "spare":
			return {"do": "lay", "spare": int(rest[1]), "seg": int(rest[2])}
		var la := {"do": "lay", "i": int(rest[0]) if rest.size() > 0 else 0, "seg": int(rest[1]) if rest.size() > 1 else 0}
		if rest.size() > 2:
			la["replace"] = int(rest[2])
		return la
	if cmd == "buy" and rest.size() >= 2 and str(rest[0]) == "part":
		return {"do": "buy", "part": int(rest[1])}
	if cmd == "swap_part" and rest.size() >= 3:
		action["uid"] = int(str(rest[0]).trim_prefix("#"))
		action["slot"] = slot_of.get(str(rest[1]), "bottom")
		if str(rest[2]).begins_with("#"):
			action["from"] = int(str(rest[2]).trim_prefix("#"))
		else:
			action["loose"] = int(rest[2])
		return action
	var keys: Array = POS.get(cmd, [])
	for k in mini(keys.size(), rest.size()):
		action[keys[k]] = int(str(rest[k]).trim_prefix("#"))
	if cmd == "scrap" and rest.size() > 1:
		action["slot"] = slot_of.get(str(rest[1]), "bottom")
	if cmd == "unflaw" and rest.size() > 1:
		action["to"] = str(rest[1])
	return action


func _help() -> String:
	return "\n".join([
		"文字版《沉的那头》。一条命令一步。",
		"  new [seed] [提法 plain|gou|dou|jia|tao|ding] [难度 0-7]",
		"  look",
		"  动作：" + "、".join(PlayBody.HOW.values()),
		"编号前的 # 可写可不写。"])


func run_cmd(dir: String, args: Array) -> int:
	if not RunData.errors.is_empty() or RunData.items().is_empty():
		print("数据有错：\n" + "\n".join(RunData.errors))
		return 2
	var meta_r := RunSave.load_meta(dir)
	if not meta_r["ok"]:
		print(meta_r["error"])
	var meta: Dictionary = meta_r["data"]
	var cmd := str(args[0])
	if cmd == "new":
		var seed := int(args[1]) if args.size() > 1 else int(Time.get_unix_time_from_system()) % 100000
		var handle := str(args[2]) if args.size() > 2 else ""
		var rank := int(args[3]) if args.size() > 3 else 0
		if handle != "" and not meta["unlocked"].has(handle):
			print("提法 %s 还没解锁。" % handle)
			return 1
		var s := RunFlow.new_run(seed, handle, rank, meta)
		var err := RunSave.save_run(dir, s)
		if err != "":
			print(err)
			return 1
		print("新开一局，种子 %d。" % seed)
		print(PlaySay.view_text(RunFlow.view(s)))
		return 0
	var r := RunSave.load_run(dir)
	if not r["ok"]:
		print(r["error"])
		return 1
	if (r["data"] as Dictionary).is_empty():
		print("没有进行中的一局。先 new。")
		return 1
	var state: Dictionary = r["data"]
	if cmd == "look":
		print(PlaySay.view_text(RunFlow.view(state)))
		return 0
	return _do(dir, state, meta, cmd, args.slice(1))


func _do(dir: String, state: Dictionary, meta: Dictionary, cmd: String, rest: Array) -> int:
	var action := _parse(cmd, rest)
	if cmd == "merge" and rest.size() > 2:
		action["dents"] = rest.slice(2)
	var res := RunFlow.act(state, action)
	if not res["ok"]:
		print("不行：%s" % res["error"])
		return 1
	var s: Dictionary = res["state"]
	for e in res["events"]:
		print("· " + str(e))
	var err := RunSave.save_run(dir, s)
	if err != "":
		print(err)
		return 1
	print(PlaySay.view_text(RunFlow.view(s)))
	if str(s["phase"]) == "end" and bool(s["now"].get("done", false)):
		var m2 := RunSave.merge_meta(meta, s)
		var e2 := RunSave.write_json(RunSave.meta_path(dir), m2)
		if e2 != "":
			print(e2)
		if s["meta_delta"].get("past") is Dictionary:
			var past: Dictionary = s["meta_delta"]["past"]
			RunSave.write_json(dir.path_join("past/%s.json" % past["id"]), {"v": RunSave.V, "content": RunFlow.content_version(), "past": past})
		RunSave.clear_run(dir)
		print("（这一局记下了。new 再开一局。）")
	return 0
