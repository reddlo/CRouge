extends RefCounted
## 错误兜底：挂一个 Logger，接住脚本错误和引擎错误。
## 出错时把最近的动作、画面、错误原文写进 <用户目录>/logs/（正式包 user://heavyend/logs/，编辑器引擎 user://dev/logs/），给玩家一句人话，能回标题。
## Logger 的回调可能来自别的线程，所以只往带锁的队列里塞，主线程每帧来取。

## 日志永远跟存档目录走：外壳定下存档目录（带 --data 就是它）后设 data_dir，日志写在它下面的 logs/。
## 还没定下时（开机最早那一刻）用 RunSave.home()。
var data_dir: String = ""

func log_dir() -> String:
	return (data_dir if data_dir != "" else RunSave.home()).path_join("logs/")
const KEEP_LOGS := 20


class Catcher extends Logger:
	var lock := Mutex.new()
	var queue: Array[Dictionary] = []
	var lines: PackedStringArray = PackedStringArray()

	func _log_message(message: String, error: bool) -> void:
		lock.lock()
		lines.append(("[err] " if error else "") + message.strip_edges())
		if lines.size() > 400:
			lines = lines.slice(lines.size() - 300)
		lock.unlock()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
		var stack := ""
		for bt: ScriptBacktrace in script_backtraces:
			stack += bt.format()
		var text := "%s:%d %s %s" % [file, line, function, rationale if rationale != "" else code]
		lock.lock()
		lines.append(("[warn] " if error_type == ERROR_TYPE_WARNING else "[error] ") + text)
		if error_type != ERROR_TYPE_WARNING:
			queue.append({"type": error_type, "text": text, "stack": stack, "file": file})
		lock.unlock()

	func take() -> Array[Dictionary]:
		lock.lock()
		var out: Array[Dictionary] = queue.duplicate()
		queue.clear()
		lock.unlock()
		return out

	func recent() -> String:
		lock.lock()
		var out := "\n".join(lines)
		lock.unlock()
		return out


var catcher := Catcher.new()
var count: int = 0
var script_errors: int = 0
var seen_texts: Dictionary = {}
var trail: Array[String] = []


func install() -> void:
	OS.add_logger(catcher)


## 记一笔最近做了什么，出错时一起写进日志。
func note(what: String) -> void:
	trail.append("%d %s" % [Time.get_ticks_msec(), what])
	if trail.size() > 60:
		trail = trail.slice(trail.size() - 40)


## 取出新错误。fatal 只算脚本错误和来自游戏自己代码（src/）的错误；引擎的零碎警告只进日志。
func poll() -> Array[Dictionary]:
	var got := catcher.take()
	count += got.size()
	for e: Dictionary in got:
		if fatal(e):
			script_errors += 1
		if seen_texts.size() < 200:
			seen_texts[str(e.text)] = int(seen_texts.get(str(e.text), 0)) + 1
	return got


## 只有脚本错误（类型不对、空引用、调用不存在的函数……）才弹出错面板：这时那一下确实没做成。
## push_error 是写代码的人主动报的数据问题，游戏还能走，只进日志和自动玩的报告。
static func fatal(e: Dictionary) -> bool:
	return int(e.type) == Logger.ERROR_TYPE_SCRIPT


## 写日志文件，回它在磁盘上的真实路径。
func write_report(errors: Array[Dictionary], context: Dictionary) -> String:
	DirAccess.make_dir_recursive_absolute(log_dir())
	_trim()
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	var path := log_dir().path_join("error-%s.txt" % stamp)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_line("Heavy End %s  %s" % [ProjectSettings.get_setting("application/config/version", ""), stamp])
	f.store_line("Engine %s  OS %s" % [Engine.get_version_info().string, OS.get_name()])
	f.store_line("\n== Errors ==")
	for e: Dictionary in errors:
		f.store_line(str(e.text))
		if str(e.stack) != "":
			f.store_line(str(e.stack))
	f.store_line("\n== State ==\n" + JSON.stringify(context, " "))
	f.store_line("\n== Recent actions ==\n" + "\n".join(trail))
	f.store_line("\n== Recent output ==\n" + catcher.recent())
	f.close()
	return ProjectSettings.globalize_path(path)


func _trim() -> void:
	var files := DirAccess.get_files_at(log_dir())
	if files.size() < KEEP_LOGS:
		return
	var sorted := Array(files)
	sorted.sort()
	for i: int in sorted.size() - KEEP_LOGS + 1:
		DirAccess.remove_absolute(log_dir().path_join(sorted[i]))
