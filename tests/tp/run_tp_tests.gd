extends SceneTree
## 文字版原型的测试运行器（headless）：
##   godot --headless --no-header --path . -s res://tests/tp/run_tp_tests.gd
## 全部通过退出码 0，否则 1。脚本运行时错误也算失败。

const TEST_FILES: Array[String] = [
	"res://tests/tp/test_tp_rules.gd",
	"res://tests/tp/test_tp_flow.gd",
]


class ErrorCounter extends Logger:
	var count := 0
	var _mutex := Mutex.new()

	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String,
			_editor_notify: bool, _error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		_mutex.lock()
		count += 1
		_mutex.unlock()

	func get_count() -> int:
		_mutex.lock()
		var value := count
		_mutex.unlock()
		return value


func _initialize() -> void:
	var errors := ErrorCounter.new()
	OS.add_logger(errors)
	var passed := 0
	var failed := 0
	for path in TEST_FILES:
		if not ResourceLoader.exists(path):
			continue
		var script: Script = load(path)
		if script == null or not script.can_instantiate():
			failed += 1
			print("  FAIL  加载失败：%s" % path)
			continue
		for m in script.get_script_method_list():
			var name: String = m["name"]
			if not name.begins_with("test_"):
				continue
			var inst = script.new()
			var before := errors.get_count()
			inst.call(name)
			var errs := errors.get_count() - before
			var short := path.get_file()
			if inst.failures.is_empty() and errs == 0:
				passed += 1
			else:
				failed += 1
				print("  FAIL  %s::%s" % [short, name])
				for f in inst.failures:
					print("        %s" % f)
				if errs > 0:
					print("        运行时错误 %d 个" % errs)
	print("\n文字版原型测试：%d 通过，%d 失败" % [passed, failed])
	quit(0 if failed == 0 else 1)
