extends Logger
## 测试跑的时候数脚本错误（ERROR_TYPE_SCRIPT）：一组测试中途报脚本错误时，后面的断言全被跳过、总数却照样显示失败 0。
## run_tests.gd 结束时有一条就算失败，并列出出在哪个文件哪一行。push_error 这类故意报的不算。

var hits: Array = []
var _m := Mutex.new()


func _log_error(function: String, file: String, line: int, code: String, rationale: String, editor_notify: bool,
		error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
	if error_type != ERROR_TYPE_SCRIPT:
		return
	_m.lock()
	hits.append("%s:%d %s %s" % [file, line, function, rationale if rationale != "" else code])
	_m.unlock()
