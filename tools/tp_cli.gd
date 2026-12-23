extends SceneTree
## 文字版原型 · 给 agent 试玩：一次一条命令，进度存在存档文件里，可以同时开多局。
##   godot --headless --no-header --path . -s res://tools/tp_cli.gd -- new <存档> [种子] [--memory <记忆文件>]
##   godot ... -- look <存档>
##   godot ... -- choose <存档> <编号>
##   godot ... -- skip <存档>             一路按「继续」，直到下一个要选的地方（路过的正文照样印出来）
##   godot ... -- journal <存档>          翻看已经见过的事和说过的原话
##   godot ... -- export <存档> <输出.md>
##   godot ... -- forget [--memory <记忆文件>]  清空跨局记忆
## 记忆文件默认放在存档同一个文件夹里的 tp_memory.json。

const S := preload("res://scripts/tp/tp_save.gd")
const M := preload("res://scripts/tp/tp_memory.gd")
const Rd := preload("res://scripts/tp/tp_render.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	quit(_run(args))


func _abs(p: String) -> String:
	return p if p.is_absolute_path() else OS.get_environment("TP_CWD").path_join(p) if OS.get_environment("TP_CWD") != "" else ProjectSettings.globalize_path("res://").path_join(p)


func _opt(args: PackedStringArray, name: String) -> String:
	var i := args.find(name)
	return args[i + 1] if i >= 0 and i + 1 < args.size() else ""


func _run(args: PackedStringArray) -> int:
	if args.is_empty():
		printerr("用法：new | look | choose | skip | journal | export | forget")
		return 2
	var cmd := args[0]
	if cmd == "forget":
		var mf := _opt(args, "--memory")
		M.clear(_abs(mf) if mf != "" else _abs("tp_memory.json"))
		print("跨局记忆已清空。")
		return 0
	if args.size() < 2:
		printerr("缺少存档路径")
		return 2
	var path := _abs(args[1])
	match cmd:
		"new":
			if FileAccess.file_exists(path):
				printerr("存档已存在：%s（换个名字，或先删掉它）" % path)
				return 1
			var seed := int(args[2]) if args.size() > 2 and args[2].is_valid_int() else int(Time.get_unix_time_from_system() * 1000) % 1000000007
			var mf := _opt(args, "--memory")
			var mem_path := _abs(mf) if mf != "" else path.get_base_dir().path_join("tp_memory.json")
			var save := S.new_save(seed, M.load_from(mem_path), mem_path)
			S.write(path, save)
			var g = S.replay(save)
			print(Rd.whole(g.current()))
			return 0
		"look":
			var g = _load(path)
			if g == null:
				return 1
			print(Rd.whole(g.current()))
			return 0
		"choose":
			var save := S.read(path)
			if S.problem(save) != "":
				printerr(S.problem(save))
				return 1
			if args.size() < 3 or not args[2].is_valid_int():
				printerr("请给出选项编号")
				return 1
			var g = S.replay(save)
			var err: String = g.choose(int(args[2]))
			if err != "":
				printerr(err)
				return 1
			save["choices"].append(int(args[2]))
			S.write(path, save)
			var mem_path: String = save.get("memory_file", "")
			if mem_path != "":
				var merged := M.merge(M.load_from(mem_path), g.memory_out())
				if bool(g.st["over"]) and not bool(save.get("counted", false)):
					merged["runs"] = int(merged["runs"]) + 1
					save["counted"] = true
					S.write(path, save)
				M.save_to(mem_path, merged)
			print(Rd.whole(g.current()))
			return 0
		"skip":
			var save2 := S.read(path)
			if S.problem(save2) != "":
				printerr(S.problem(save2))
				return 1
			var g2 = S.replay(save2)
			# 跳过的正文照样印出来（口信、表现都在里面），只是不停下来等。
			var place := ""
			while not bool(g2.st["over"]) and g2.current()["options"].size() == 1:
				var scr: Dictionary = g2.current()
				if str(scr.get("place", "")) != "" and str(scr["place"]) != place:
					place = str(scr["place"])
					print("【%s】\n" % place)
				for b in scr["blocks"]:
					print(Rd.block(b))
					print("")
				var n0: int = g2.option_nums()[0]
				g2.choose(n0)
				save2["choices"].append(n0)
			S.write(path, save2)
			var mp: String = save2.get("memory_file", "")
			if mp != "":
				M.save_to(mp, M.merge(M.load_from(mp), g2.memory_out()))
			print(Rd.whole(g2.current()))
			return 0
		"journal":
			var g = _load(path)
			if g == null:
				return 1
			print(Rd.block(g.journal()))
			return 0
		"export":
			var g = _load(path)
			if g == null:
				return 1
			if args.size() < 3:
				printerr("缺少输出文件")
				return 1
			var f := FileAccess.open(_abs(args[2]), FileAccess.WRITE)
			f.store_string("# 篝火约定 · 文字版记录\n\n```\n" + Rd.block(g.journal()) + "\n```\n")
			print("已导出：%s" % _abs(args[2]))
			return 0
	printerr("不认识的命令：%s" % cmd)
	return 2


func _load(path: String):
	var save := S.read(path)
	if S.problem(save) != "":
		printerr(S.problem(save))
		return null
	return S.replay(save)
