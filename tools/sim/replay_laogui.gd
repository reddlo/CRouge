## 乙（滚球流）第 5、7 晚复盘：他存档里的木板 + 当晚架子（history 的 lineup）打当晚那位住户，数门把手加快了几回、最后速度多少、谁洒了谁。
##   godot --headless --path . -s tools/sim/replay_laogui.gd -- <last_run.json> [--swap blank1]
## 只读那份存档，不写任何东西。
extends SceneTree

const FOES := {5: "d5-09", 7: "d7-10"}


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var path := str(args[0])
	var swap := str(args[args.find("--swap") + 1]) if args.has("--swap") else ""
	var f := FileAccess.open(path, FileAccess.READ)
	var st: Dictionary = JSON.parse_string(f.get_as_text())
	for day in [5, 7]:
		var s: Dictionary = st.duplicate(true)
		s["day"] = day
		var uid := 900
		var shelf: Array = []
		for h in st["history"]:
			if int(h["day"]) == day:
				for u in h["lineup"]:
					uid += 1
					var id := str(u["id"])
					if swap != "" and id == "menzhou":
						id = swap
					shelf.append({"uid": uid, "id": id, "tier": int(u["tier"]), "cell": int(u["cell"]), "mouth": null, "bottom": null,
						"lining": "", "inner": null, "quest": "", "dents": [], "nights": 1, "beside": {}, "flaw_off": false})
		s["shelf"] = shelf
		s["bag"] = []
		var row: Dictionary = {}
		for r in RunData.cached_json("res://data/foes/d%d.json" % day, []):
			if str(r["id"]) == FOES[day]:
				row = r
		var genes: Array = []
		for u in row["items"]:
			genes.append({"id": str(u["id"]), "tier": int(u["tier"])})
		var foe := {"name": str(row["who"]), "kind": "住户", "origin": "住户", "hint": str(row.get("hint", "")),
			"items": RunFoes.lay(genes), "line": "", "prefab": str(row["id"])}
		s["tonight"] = foe
		var me := RunFoes.my_side(s)
		var fs := RunFoes.foe_side(s, foe)
		var opts := RunFoes.opts(s, true)
		var res := RunBattle.run(me, fs, opts)
		var kinds := {}
		var logs: Array = res.get("log", [])
		if not logs.is_empty() and day == 5:
			print("  日志一条长这样：", str(logs[min(30, logs.size() - 1)]))
		for e in logs:
			var k := str(e) if not (e is Dictionary) else "%s·%s" % [str(e.get("k", e.get("kind", "?"))), str(e.get("how", e.get("extra", {}).get("how", "")) if e is Dictionary else "")]
			kinds[k] = int(kinds.get(k, 0)) + 1
		var top: Array = kinds.keys()
		top.sort_custom(func(a, b): return kinds[a] > kinds[b])
		print("第%d晚 %s 赢=%d 拍=%d 总重=%s 木板=%s" % [day, swap if swap != "" else "原样", int(res["winner"]), int(res["ticks"]), str(res["pressure"]), str(st["planks"])])
		print("  日志最多的：", ", ".join(top.slice(0, 12).map(func(k): return "%s %d" % [k, kinds[k]])))
	quit(0)
