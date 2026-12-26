## 极简断言。失败记下是哪个测试、哪一句。
extends RefCounted

var ran := 0
var failed := 0
var current := ""
var lines: Array = []


func fail_msg(msg: String) -> void:
	failed += 1
	lines.append("%s：%s" % [current, msg])


func ok(cond: bool, msg: String) -> void:
	if not cond:
		fail_msg(msg)


func eq(got: Variant, want: Variant, msg: String) -> void:
	if typeof(got) != typeof(want) and not ((got is int or got is float) and (want is int or want is float)):
		fail_msg("%s：要 %s，得到 %s" % [msg, str(want), str(got)])
	elif got != want:
		fail_msg("%s：要 %s，得到 %s" % [msg, str(want), str(got)])


## 操作该失败：ok=false，error 里含 piece。
func refused(r: Dictionary, piece: String, msg: String) -> void:
	if r.get("ok", true):
		fail_msg("%s：本该做不成，却成了" % msg)
	elif not str(r.get("error", "")).contains(piece):
		fail_msg("%s：原因要含「%s」，得到「%s」" % [msg, piece, r.get("error", "")])


func passed(r: Dictionary, msg: String) -> void:
	if not r.get("ok", false):
		fail_msg("%s：本该成，却说「%s」" % [msg, r.get("error", "")])
