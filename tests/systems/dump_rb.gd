extends SceneTree
const S := preload("res://src/systems/ops.gd")
const A := preload("res://src/systems/assemble.gd")
const H := preload("res://tests/systems/h.gd")
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var src: Variant = JSON.parse_string(FileAccess.get_file_as_string(a[0]))
	var out: Array = []
	for c in src:
		out.append(_one(c))
	var f := FileAccess.open(a[1], FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	print("ok %d" % out.size())
	quit(0)
func _one(c: Dictionary) -> Dictionary:
	var day := int(c["day"])
	var shelf: Array = []
	var bare: Array = []
	var errs: Array = []
	var opts: Dictionary = c.get("opts", {})
	for x in c["shelf"]:
		var b := H.hand(int(x["uid"]), str(x["id"]), int(x["tier"]), int(x["cell"]))
		bare.append(b)
		shelf.append(_build(b, x, day, errs, opts))
	var ctx := {"day": day, "quests": c.get("quests", [])}
	if opts.has("quest_grow"):
		ctx["quest_grow"] = opts["quest_grow"]
	return {"name": c["name"], "day": day, "illegal": errs, "me": A.side(shelf, c.get("planks", []), ctx), "base": A.side(bare, [], {"day": day})}
func _build(b: Dictionary, want: Dictionary, day: int, errs: Array, opts: Dictionary) -> Dictionary:
	var h := b
	var order: Array = want.get("order", ["flaw", "inner", "lining", "mouth", "bottom", "quest", "dents"])
	for st in order:
		match st:
			"flaw":
				if want.get("flaw_off", false):
					h = _step(S.strip_flaw(h, "撑着", {}), h, "卸毛病", errs)
			"inner":
				if want.has("inner"):
					var i: Dictionary = want["inner"]
					h = _step(S.nest(h, H.hand(int(i["uid"]), str(i["id"]), int(i["tier"]), 0), {}, opts), h, "套", errs)
			"lining":
				if want.has("lining"):
					h = _step(S.swap_part(h, "lining", {"part": want["lining"]}, {}, opts), h, "衬", errs)
			"mouth", "bottom":
				if want.has(st):
					h = _step(S.swap_part(h, st, want[st], {}, opts), h, st, errs)
			"quest":
				if want.has("quest"):
					h = _step(S.accept_quest(h, str(want["quest"]), day), h, "托付", errs)
			"dents":
				for d in want.get("dents", []):
					h = _step(S.add_dent(h, d, "", {}, opts), h, "凹痕", errs)
			"merge":
				# 另一件同名低一档，带着 merge_with 里写的东西，合进来
				var m: Dictionary = want["merge_with"]
				var h0 := h.duplicate(true)
				h0["tier"] = int(h["tier"]) - 1
				var o := _build(H.hand(int(want["uid"]) + 500, str(want["id"]), int(h0["tier"]), 0), m, day, errs, opts)
				h = _step(S.merge(h0, o, [], {}, opts), h, "合", errs)
	return h
func _step(r: Dictionary, old: Dictionary, what: String, errs: Array) -> Dictionary:
	if r.get("ok", false):
		return r["item"]
	errs.append("%s %s：%s" % [old["id"], what, r.get("error", "")])
	return old
