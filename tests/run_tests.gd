extends SceneTree
## 无界面测试运行器。用法（在仓库根目录）：
##   godot --headless --path . -s res://tests/run_tests.gd
## 全部通过时退出码为 0，否则为 1。
## 测试过程中出现的脚本运行时错误（GDScript 没有 try/catch）也会让该测试判为失败。

const TEST_FILES: Array[String] = [
	"res://tests/test_battle_grid.gd",
	"res://tests/test_combat_state.gd",
	"res://tests/test_combat_ai.gd",
	"res://tests/test_battle_factory.gd",
	"res://tests/test_leader_death.gd",
	"res://tests/test_pact_rules.gd",
	"res://tests/test_pact_paths.gd",
	"res://tests/test_text_play.gd",
]


## 统计引擎报告的错误（含脚本运行时错误）。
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
		var script: GDScript = load(path)
		if script == null:
			printerr("无法加载测试文件：%s" % path)
			failed += 1
			continue
		for method in script.get_script_method_list():
			var test_name: String = method["name"]
			if not test_name.begins_with("test_"):
				continue
			var errors_before := errors.get_count()
			var test_case: RefCounted = script.new()
			test_case.call(test_name)
			var problems: Array[String] = test_case.failures.duplicate()
			var new_errors := errors.get_count() - errors_before
			if new_errors > 0:
				problems.append("运行中出现 %d 个引擎/脚本错误（见上方输出）" % new_errors)
			if problems.is_empty():
				passed += 1
				print("  PASS  %s::%s" % [path.get_file(), test_name])
			else:
				failed += 1
				print("  FAIL  %s::%s" % [path.get_file(), test_name])
				for p in problems:
					print("        - %s" % p)
	OS.remove_logger(errors)
	print("\n测试结果：%d 通过，%d 失败" % [passed, failed])
	quit(0 if failed == 0 and passed > 0 else 1)
