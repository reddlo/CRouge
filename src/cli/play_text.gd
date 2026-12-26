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
##                 choose 0 / pick 1 / leave / fight / next / retry
## 存档默认在 user://heavyend/（项目设置里的自定义目录），--dir 可以换成任意目录，方便几个人各玩各的。

const POS := {
	"go": ["i"], "buy": ["i"], "choose": ["i"], "pick": ["i"], "sell": ["uid"], "bag": ["uid"], "take_out": ["uid"],
	"move": ["uid", "cell"], "merge": ["a", "b"], "nest": ["uid", "into"],
}


func _init() -> void:
	var args := Array(OS.get_cmdline_user_args())
	var dir := RunSave.DEFAULT_DIR
	if args.size() >= 2 and args[0] == "--dir":
		dir = str(args[1])
		args = args.slice(2)
	if args.is_empty() or args[0] == "help":
		print(_help())
		quit(0)
		return
	var code := run_cmd(dir, args)
	quit(code)


func _help() -> String:
	return "\n".join([
		"文字版《沉的那头》。一条命令一步。",
		"  new [seed] [提法 plain|hook|loop|bent|twist|none] [难度 0-7]",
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
	var action := {"do": cmd}
	var keys: Array = POS.get(cmd, [])
	for k in mini(keys.size(), rest.size()):
		action[keys[k]] = int(str(rest[k]).trim_prefix("#"))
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
		RunSave.clear_run(dir)
		print("（这一局记下了。new 再开一局。）")
	return 0
