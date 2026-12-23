extends RefCounted
## 极简测试基类：测试文件继承它，写 test_ 开头的方法即可被 run_tests.gd 发现。
## 断言失败不会中断当前测试，会记录下来由运行器统一汇报。

var failures: Array[String] = []


func assert_true(condition: bool, message := "") -> void:
	if not condition:
		_fail("期望为 true。%s" % message)


func assert_false(condition: bool, message := "") -> void:
	if condition:
		_fail("期望为 false。%s" % message)


func assert_eq(actual: Variant, expected: Variant, message := "") -> void:
	if typeof(actual) != typeof(expected) or actual != expected:
		_fail("期望 %s，实际 %s。%s" % [str(expected), str(actual), message])


func assert_null(value: Variant, message := "") -> void:
	if value != null:
		_fail("期望为 null，实际 %s。%s" % [str(value), message])


func assert_not_null(value: Variant, message := "") -> void:
	if value == null:
		_fail("期望非 null。%s" % message)


func _fail(text: String) -> void:
	failures.append(text)
