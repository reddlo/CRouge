extends SceneTree
## 文字版原型 · 给主人玩：在一个终端窗口里连续玩。由 start_text_prototype.bat 调起（headless，不开游戏窗口）。
## 一次只出一段，回车接着往下；到了要选的时候输入编号。
## 存档和跨局记忆放在仓库的 saves/ 文件夹里。

const S := preload("res://scripts/tp/tp_save.gd")
const M := preload("res://scripts/tp/tp_memory.gd")
const Rd := preload("res://scripts/tp/tp_render.gd")

const HELP := "输入编号选择；直接回车接着往下。\n  k 略过这一段，直接到下一个要选的地方（略过的字记录里都有）\n  j 翻看已经见过的事和说过的原话\n  s 存档退出\n  r 从头重开这一局（同一个种子）\n  n 换一个种子重开\n  q 不存档退出\n  h 看这段说明"

var _eof := false
var save_path := ""
var mem_path := ""


func _initialize() -> void:
	var root := ProjectSettings.globalize_path("res://")
	# 存档目录默认是仓库里的 saves/；设了环境变量 TP_SAVES 就用那里（测试用，免得碰到主人自己的存档）。
	var dir := OS.get_environment("TP_SAVES")
	if dir == "":
		dir = root.path_join("saves")
	save_path = dir.path_join("tp_save.json")
	mem_path = dir.path_join("tp_memory.json")
	_main()
	quit()


# ---------- 读一行 ----------
# 一次只读一个字节：Godot 4.8 在真终端里按大块读，会吞掉换行，还会带回没初始化的内容。

const MAX_LINE := 200

func _read_line() -> String:
	if _eof:
		return "\u0004"
	var bytes := PackedByteArray()
	while true:
		var b := OS.read_buffer_from_stdin(1)
		# 正常输入不会这么长；从文件重定向读到尽头时，会一直读到乱字节，这里当作输入结束。
		if b.is_empty() or bytes.size() >= MAX_LINE:
			_eof = true
			if b.is_empty() and not bytes.is_empty():
				return bytes.get_string_from_utf8().strip_edges()
			return "\u0004"
		if b[0] == 10:
			return bytes.get_string_from_utf8().strip_edges()
		bytes.append(b[0])
	return "\u0004"


func _ask(prompt: String) -> String:
	printraw(prompt)
	return _read_line()


# ---------- 菜单 ----------

func _main() -> void:
	print("")
	print("篝火约定 · 文字版原型")
	print("────────────────────")
	while true:
		var mem := M.load_from(mem_path)
		var has_save := FileAccess.file_exists(save_path)
		print("")
		print("  1. 新开一局")
		if has_save:
			print("  2. 接着上次的存档")
		print("  3. 清空跨局记忆（现在记着 %d 件事）" % mem["facts"].size())
		print("  4. 退出")
		if not mem["endings"].is_empty():
			print("  5. 见过的结尾（%d 种）" % mem["endings"].size())
		var c := _ask("\n> ")
		match c:
			"1":
				_play(S.new_save(_new_seed(), mem, mem_path))
			"2":
				if has_save:
					var sv := S.read(save_path)
					var why := S.problem(sv)
					if why != "":
						print(why)
					else:
						_play(sv)
			"3":
				M.clear(mem_path)
				print("记忆清空了。下一局谁也不会起疑。")
			"4", "q", "\u0004":
				return
			"5":
				_endings(mem)


## 见过的结尾：只列见过的，按见到的先后。
func _endings(mem: Dictionary) -> void:
	const T := preload("res://scripts/tp/tp_text.gd")
	print("")
	print("见过的结尾")
	print("──────────")
	var i := 0
	for e in mem["endings"]:
		i += 1
		var key := "ending.title." + str(e)
		print("  %d. %s" % [i, T.one(key) if T.has(key) else str(e)])


func _new_seed() -> int:
	return int(Time.get_unix_time_from_system() * 1000) % 1000000007


# ---------- 一局 ----------

func _play(save: Dictionary) -> void:
	var g = S.replay(save)
	print("\n（%s）" % HELP.split("\n")[0])
	var shown_blocks := 0
	var skipping := false
	var fast := false
	while true:
		var scr: Dictionary = g.current()
		var blocks: Array = scr["blocks"]
		var opts0: Array = scr["options"]
		# 略过停在要选的地方，也停在对岸那一场（结局不该一键带过）。
		var real_choice: bool = opts0.size() > 1 or bool(g.st["over"]) or str(g.st["step"]) == "ending"
		if skipping and real_choice:
			skipping = false
			fast = true
			shown_blocks = 0
		if skipping:
			# 略过的段落里，人物的动作和神情照样印出来（不标明）。
			for bi in range(shown_blocks, blocks.size()):
				for l in blocks[bi]:
					if g.is_glimpse(str(l)):
						print("")
						print(Rd.block([l]))
			var n0: int = g.option_nums()[0]
			g.choose(n0)
			save["choices"].append(n0)
			shown_blocks = 0
			M.save_to(mem_path, M.merge(M.load_from(mem_path), g.memory_out()))
			continue
		if shown_blocks == 0 and str(scr.get("place", "")) != "":
			print("\n【%s】" % scr["place"])
		# 一次一段。
		while shown_blocks < blocks.size():
			print("")
			print(Rd.block(blocks[shown_blocks]))
			shown_blocks += 1
			if shown_blocks < blocks.size() and not fast:
				var k := _ask("\n（回车继续，k 略过）")
				if k == "k":
					skipping = true
					break
				if _command(k, g, save):
					return
		if skipping:
			continue
		fast = false
		var opts: Array = scr["options"]
		if bool(g.st["over"]):
			_finish(g, save)
			return
		print("")
		var only_next: bool = opts.size() == 1
		var pick := 0
		if only_next:
			var k2 := _ask("\n（回车继续，k 略过）")
			if k2 == "k":
				skipping = true
			if _command(k2, g, save):
				return
			if k2 == "\u0004":
				return
			pick = g.option_nums()[0]
		else:
			print(Rd.options(scr))
			var k3 := _ask("\n> ")
			if _command(k3, g, save):
				return
			if k3 == "\u0004":
				return
			if not k3.is_valid_int():
				print("（输入编号，或 h 看说明）")
				shown_blocks = blocks.size()
				continue
			pick = int(k3)
		var err: String = g.choose(pick)
		if err != "":
			print(err)
			shown_blocks = blocks.size()
			continue
		save["choices"].append(pick)
		M.save_to(mem_path, M.merge(M.load_from(mem_path), g.memory_out()))
		shown_blocks = 0


## 返回 true 表示这一局到此为止（存档退出、重开等）。
func _command(k: String, g, save: Dictionary) -> bool:
	match k:
		"h":
			print(HELP)
		"j":
			print("\n────── 记录 ──────")
			print(Rd.block(g.journal()))
			print("────── 记录完 ──────")
		"s":
			S.write(save_path, save)
			print("存好了。下回从菜单里选「接着上次的存档」。")
			return true
		"q", "\u0004":
			return true
		"r":
			var again := save.duplicate(true)
			again["choices"] = []
			print("从头再来。")
			_play(again)
			return true
		"n":
			print("换一个种子。")
			_play(S.new_save(_new_seed(), M.load_from(mem_path), mem_path))
			return true
	return false


func _finish(g, save: Dictionary) -> void:
	var mem := M.merge(M.load_from(mem_path), g.memory_out())
	mem["runs"] = int(mem["runs"]) + 1
	M.save_to(mem_path, mem)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	_ask("\n（回车回到菜单）")
