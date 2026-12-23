extends SceneTree
## 文字版原型 · 给主人玩：在一个终端窗口里连续玩。由 start_text_prototype.bat 调起（headless，不开游戏窗口）。
## 一次只出一段，回车接着往下；到了要选的时候输入编号。
## 存档和跨局记忆放在仓库的 saves/ 文件夹里。

const S := preload("res://scripts/tp/tp_save.gd")
const M := preload("res://scripts/tp/tp_memory.gd")
const Rd := preload("res://scripts/tp/tp_render.gd")

const HELP := "输入编号选择；直接回车接着往下。\n  j 翻看已经见过的事和说过的原话\n  s 存档退出\n  r 从头重开这一局（同一个种子）\n  n 换一个种子重开\n  q 不存档退出\n  h 看这段说明"

var _buf := ""
var _eof := false
var save_path := ""
var mem_path := ""


func _initialize() -> void:
	var root := ProjectSettings.globalize_path("res://")
	save_path = root.path_join("saves/tp_save.json")
	mem_path = root.path_join("saves/tp_memory.json")
	_main()
	quit()


# ---------- 读一行（终端里一次一行；重定向输入时一次读进一大块，自己切） ----------

func _read_line() -> String:
	while true:
		var nl := _buf.find("\n")
		if nl >= 0:
			var l := _buf.substr(0, nl)
			_buf = _buf.substr(nl + 1)
			return l.strip_edges()
		if _eof:
			var rest := _buf
			_buf = ""
			return rest.strip_edges() if rest != "" else "\u0004"
		var chunk := OS.read_string_from_stdin(4096)
		if chunk == "":
			_eof = true
		else:
			_buf += chunk.replace("\r", "")
	return ""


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
		var c := _ask("\n> ")
		match c:
			"1":
				_play(S.new_save(_new_seed(), mem, mem_path))
			"2":
				if has_save:
					_play(S.read(save_path))
			"3":
				M.clear(mem_path)
				print("记忆清空了。下一局谁也不会起疑。")
			"4", "q", "\u0004":
				return


func _new_seed() -> int:
	return int(Time.get_unix_time_from_system() * 1000) % 1000000007


# ---------- 一局 ----------

func _play(save: Dictionary) -> void:
	var g = S.replay(save)
	print("\n（%s）" % HELP.split("\n")[0])
	var shown_blocks := 0
	while true:
		var scr: Dictionary = g.current()
		var blocks: Array = scr["blocks"]
		if shown_blocks == 0 and str(scr.get("place", "")) != "":
			print("\n【%s】" % scr["place"])
		# 一次一段。
		while shown_blocks < blocks.size():
			print("")
			print(Rd.block(blocks[shown_blocks]))
			shown_blocks += 1
			if shown_blocks < blocks.size():
				var k := _ask("\n（回车继续）")
				if _command(k, g, save):
					return
		var opts: Array = scr["options"]
		if bool(g.st["over"]):
			_finish(g, save)
			return
		print("")
		var only_next: bool = opts.size() == 1 and str(opts[0]["id"]) == "next"
		var pick := 0
		if only_next:
			var k2 := _ask("\n（回车继续）")
			if _command(k2, g, save):
				return
			if k2 == "\u0004":
				return
			pick = 1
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
