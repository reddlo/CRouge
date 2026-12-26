extends SceneTree
## 斗里的水论瓢不论格（引擎线 tests/rules/t_piao.gd 的界面版）：扫 src/view、src/shell 里所有字符串，
## 「舀…格」「洒…格」「斗…格」「满第几格」，或同一句里说着斗、舀、洒又写了格，都算没过。
## 架子的位置照旧论格（「挂到第 3 格」）；拼出来的半句（"要舀"+数+"格"）按同一行连着看。
const ROOTS := ["res://src/view", "res://src/shell"]
const WATER := "(舀|洒|斗|退)[^。，、；！？\"架]{0,6}格"
const FULL := "满第[^\"格]{0,6}格"
var water := RegEx.create_from_string(WATER)
var full := RegEx.create_from_string(FULL)
var mixed := RegEx.create_from_string("(舀|洒|斗|瓢)")
var quoted := RegEx.create_from_string("\"(?:[^\"\\\\\\n]|\\\\.)*\"")
var bad := PackedStringArray()
var strings := 0
var files := 0

func _initialize() -> void:
	for folder: String in ROOTS:
		_scan(folder)
	for line: String in bad:
		printerr(line)
	if bad.is_empty() and files > 20 and strings > 500:
		print("PIAO_PASS %d 个脚本 %d 条字符串，斗里的水都论瓢" % [files,strings])
	else:
		print("PIAO_FAIL ",bad.size()," 处，",files," 个脚本")
	quit(0 if bad.is_empty() else 1)

func _scan(folder: String) -> void:
	for sub: String in DirAccess.get_directories_at(folder):
		_scan(folder.path_join(sub))
	for name: String in DirAccess.get_files_at(folder):
		if name.ends_with(".gd"):
			_file(folder.path_join(name))

func _file(path: String) -> void:
	files += 1
	var lines := FileAccess.get_file_as_string(path).split("\n")
	for i: int in lines.size():
		var code := lines[i]
		if code.strip_edges().begins_with("#"):
			continue
		var joined := ""
		for m: RegExMatch in quoted.search_all(code):
			strings += 1
			var text := m.get_string()
			joined += text
			if water.search(text) or full.search(text):
				bad.append("%s:%d %s" % [path,i+1,text])
		if "格" in joined and mixed.search(joined) and not water.search(joined.replace("\"","")):
			bad.append("%s:%d 同一行说斗又写格 %s" % [path,i+1,joined])
