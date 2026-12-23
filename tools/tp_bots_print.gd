extends SceneTree
## 把 tp_bots.gd 各段的结果合起来，按玩家 × 处境、玩家 × 分法印表。
##   godot ... -s res://tools/tp_bots_print.gd -- <分段输出…>
const NAMES := {"adapt": "会应变", "fixed": "只会一套", "wrong": "推断错", "random": "乱选", "copy": "照抄上一局"}
const SITS := ["A", "B", "C", "D", "E", "F", "G", "H"]


func _initialize() -> void:
	var rows: Array = []
	for p in OS.get_cmdline_user_args():
		var f := FileAccess.open(p, FileAccess.READ)
		if f != null:
			rows.append_array(JSON.parse_string(f.get_as_text())["rows"])
	print("说齐且没人离队 / 全员不倒（局数）")
	var head := "玩家        全部          "
	for s in SITS:
		head += " %s     " % s
	print(head)
	for k in NAMES:
		var mine: Array = rows.filter(func(r): return r["kind"] == k)
		var line := "%s  %s" % [_pad(NAMES[k], 10), _rate(mine)]
		for s in SITS:
			line += " " + _short(mine.filter(func(r): return r["sit"] == s))
		print(line)
	print("按分法（说齐且没人离队）：")
	for k in NAMES:
		var mine: Array = rows.filter(func(r): return r["kind"] == k)
		var line := "%s " % _pad(NAMES[k], 10)
		for sp in range(1, 7):
			var part: Array = mine.filter(func(r): return int(r["split"]) == sp)
			line += " %d:%3.0f%%" % [sp, _pct(part, "both")]
		print(line)
	var bad: Array = []
	for r in rows:
		if r["kind"] == "adapt" and not bool(r["both"]):
			bad.append("%s%d" % [r["sit"], int(r["split"])])
	print("会应变没过的组合：%s" % ("无" if bad.is_empty() else ", ".join(bad)))
	quit(0)


func _pad(s: String, n: int) -> String:
	var w := 0
	for ch in s:
		w += 2 if ch.unicode_at(0) > 255 else 1
	return s + " ".repeat(maxi(0, n - w))


func _pct(rs: Array, key: String) -> float:
	if rs.is_empty():
		return 0.0
	return 100.0 * rs.filter(func(r): return bool(r[key])).size() / rs.size()


func _rate(rs: Array) -> String:
	return "%3.0f%% / %3.0f%%（%d）" % [_pct(rs, "both"), _pct(rs, "nofall"), rs.size()]


func _short(rs: Array) -> String:
	return "%3.0f/%-3.0f" % [_pct(rs, "both"), _pct(rs, "nofall")]
