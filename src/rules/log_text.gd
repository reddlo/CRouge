## 日志的规范文本（细则第 18 节末）：字段按表的次序用竖线隔开，x 里的键按字母排。两份实现逐行比这个。
extends RefCounted


static func _s(v: Variant) -> String:
	if v is float and v == floorf(v):
		return str(int(v))
	return str(v)


static func canon_line(ev: Dictionary) -> String:
	var x: Dictionary = ev.get("x", {})
	var keys: Array = x.keys()
	keys.sort()
	var extra := PackedStringArray()
	for k in keys:
		extra.append("%s=%s" % [k, _s(x[k])])
	var d: Variant = ev.get("d", null)
	return "%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s" % [_s(ev["i"]), _s(ev["t"]), ev["k"], ev["s"], _s(ev["c"]),
		ev["o"], _s(ev["n"]), _s(ev["ch"]), _s(ev["lv"]), "" if d == null else _s(d), " ".join(extra)]


static func canon_text(events: Array) -> String:
	var lines := PackedStringArray()
	for ev in events:
		lines.append(canon_line(ev))
	return "\n".join(lines) + "\n"


## 规则题用的短写法：拍 种类 谁 对谁 多少 差
static func short_line(ev: Dictionary) -> String:
	var o: String = ev["o"]
	var d: Variant = ev.get("d", null)
	return "%s %s %s %s %s %s" % [_s(ev["t"]), ev["k"], ev["s"], o if o != "" else "-", _s(ev["n"]),
		"-" if d == null else _s(d)]
