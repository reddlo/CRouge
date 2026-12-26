## 把 combos.json 里每一套「想玩坏」的阵容，按真规则一步步装出来（装不上的记下原因），
## 再拼成战斗阵容，写到 combos_built.json，给 tools/proto/ext/systems.py 拿去真打。
##   Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/systems/dump_combos.gd
extends SceneTree

const S := preload("res://src/systems/ops.gd")
const A := preload("res://src/systems/assemble.gd")
const H := preload("res://tests/systems/h.gd")


func _initialize() -> void:
	var src: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://tests/systems/" + _src() + ""))
	var out: Array = []
	for c in src:
		out.append(_one(c))
	var f := FileAccess.open("res://tests/systems/" + _dst() + "", FileAccess.WRITE)
	f.store_string(JSON.stringify(out, " "))
	f.close()
	print("写了 %d 套" % out.size())
	quit(0)


func _one(c: Dictionary) -> Dictionary:
	var day := int(c["day"])
	var shelf: Array = []
	var bare: Array = []
	var errs: Array = []
	for x in c["shelf"]:
		var b := H.hand(int(x["uid"]), str(x["id"]), int(x["tier"]), int(x["cell"]))
		bare.append(b)
		shelf.append(_build(b, x, day, errs))
	var ctx := {"day": day, "quests": c.get("quests", [])}
	return {"name": c["name"], "break": c["break"], "day": day, "note": c["note"], "illegal": errs,
		"me": A.side(shelf, [], ctx), "base": A.side(bare, [], {"day": day})}


## 从一件白的开始，照真规则一样一样装上去。
func _build(b: Dictionary, want: Dictionary, day: int, errs: Array) -> Dictionary:
	var h := b
	if want.has("inner"):
		var i: Dictionary = want["inner"]
		h = _step(S.nest(h, H.hand(int(i["uid"]), str(i["id"]), int(i["tier"]), 0)), h, "套", errs)
	if want.has("lining"):
		h = _step(S.swap_part(h, "lining", {"part": want["lining"]}), h, "衬", errs)
	for slot in ["mouth", "bottom"]:
		if want.has(slot):
			h = _step(S.swap_part(h, slot, want[slot]), h, slot, errs)
	if want.has("quest"):
		h = _step(S.accept_quest(h, str(want["quest"]), day), h, "托付", errs)
	for d in want.get("dents", []):
		h = _step(S.add_dent(h, d), h, "凹痕", errs)
	return h


func _step(r: Dictionary, old: Dictionary, what: String, errs: Array) -> Dictionary:
	if r.get("ok", false):
		return r["item"]
	errs.append("%s %s：%s" % [old["id"], what, r.get("error", "")])
	return old


## 命令行 -- var 时读 combos_var.json（拆因子用），默认读 combos.json。
func _src() -> String:
	return "combos_var.json" if OS.get_cmdline_user_args().has("var") else "combos.json"


func _dst() -> String:
	return "combos_var_built.json" if OS.get_cmdline_user_args().has("var") else "combos_built.json"
