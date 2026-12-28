extends SceneTree
## 重玩价值的量具：会玩的自动玩家（BotSmart）连打 N 局，跨局记录照真的并（RunSave.merge_meta），逐局记
## 这一局头一回见到的物品、木板、配件、场面、对手、结局、解锁各多少，跟前几局重复的场面和对手各多少，
## 最后的架子跟上一局像不像。不作弊：输满三晚就结束，解锁靠它自己打出来。
##
## 用法：godot --headless --path . -s tools/sim/replay_value.gd -- --seed 1 --runs 20 --out .scratch/replay/a.json [--handle newest|plain] [--rank top|zero]
##   --handle newest：能选开局时，挑解锁了而用得最少的那种（想换玩法的人）；plain：一直普通开局。
##   --rank top：一直打开到的最高一档；zero：一直第 0 档。
## 结果是一份 JSON：rows 逐局一行，never 是打完以后一次都没见过的东西。

const SeenMarks := preload("res://src/shell/seen_marks.gd")
const MAX_ACTS := 900

var rows: Array = []


func _init() -> void:
	var a := _args()
	var seed0 := int(a.get("seed", 1))
	var runs := int(a.get("runs", 20))
	var pick_handle := str(a.get("handle", "newest"))
	var pick_rank := str(a.get("rank", "top"))
	var meta: Dictionary = RunSave.new_meta()
	var ever := {"items": {}, "planks": {}, "parts": {}, "scenes": {}, "foes": {}, "wilds": {}, "endings": {}, "keepers": {}, "quests": {}, "offered": {}}
	var events_p := float(a.get("events", 0.35))
	var handle_used := {}
	var prev_shelf: Array = []
	var prev_fams: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = seed0 * 7919 + 11
	for k in runs:
		var t0 := Time.get_ticks_msec()
		var seed := seed0 * 1000 + k
		var s := RunFlow.new_run(seed, "", 0, meta)
		var before_unlocked: Array = (meta.get("unlocked", []) as Array).duplicate()
		var before_rank := int(meta.get("rank_open", 0))
		var now := {"items": {}, "planks": {}, "parts": {}, "scenes": {}, "foes": {}, "wilds": {}, "keepers": {}, "quests": {}, "offered": {}}
		var nights: Array = []
		var acts := {}
		for n in MAX_ACTS:
			var v := RunFlow.view(s)
			var found := SeenMarks.collect(v)
			for kind in ["items", "planks", "parts"]:
				for id in found[kind]:
					now[kind][str(id)] = true
			var phase := str(v["phase"])
			if phase == "end" and bool(v["body"].get("done", false)):
				break
			if phase == "shop":
				now["keepers"][str(s["now"].get("keeper", ""))] = true
			if phase == "wild":
				now["wilds"][str(s["now"]["options"][0].get("name", ""))] = true
			if phase == "map":
				for o in s["now"].get("options", []):
					if o.get("pay", {}).has("scene"):
						now["offered"][str(o["pay"]["scene"])] = true
			var action: Dictionary
			if phase == "map" and rng.randf() < events_p and v["body"]["options"].any(func(o: Dictionary) -> bool: return str(o["kind"]) == "事"):
				var evs: Array = v["body"]["options"].filter(func(o: Dictionary) -> bool: return str(o["kind"]) == "事")
				action = {"do": "go", "i": int(evs[rng.randi() % evs.size()]["i"])}
			elif phase == "event" and v["can"].has("choose"):
				var oks: Array = v["body"]["choices"].filter(func(c: Dictionary) -> bool: return bool(c["ok"]))
				action = {"do": "choose", "i": int(oks[rng.randi() % oks.size()]["i"])} if not oks.is_empty() else BotSmart.decide(v, s, rng)
			elif phase == "handle":
				action = _handle(v, s, pick_handle, pick_rank, handle_used)
			else:
				action = BotSmart.decide(v, s, rng)
			var r := RunFlow.act(s, action)
			if not r["ok"]:
				r = RunFlow.act(s, BotBrain.fallback(v))
				if not r["ok"]:
					break
			if phase == "rack" and str(action.get("do", "")) == "fight":
				var t: Dictionary = s["tonight"]
				var key := str(t.get("set", "")) if str(t.get("set", "")) != "" else "%s:%s" % [t.get("kind", ""), t.get("name", "")]
				now["foes"][key] = true
				nights.append({"day": int(s["day"]), "foe": str(t.get("name", "")), "kind": str(t.get("kind", "")), "set": str(t.get("set", ""))})
			acts[str(action.get("do", ""))] = int(acts.get(str(action.get("do", "")), 0)) + 1
			s = r["state"]
		for id in s.get("seen", []):
			now["scenes"][str(id)] = true
		for q in s.get("offered", []):
			now["quests"][str(q)] = true
		var handle := str(s.get("handle", "plain"))
		handle_used[handle] = int(handle_used.get(handle, 0)) + 1
		var ending := str(s["now"].get("ending", "")) if str(s["phase"]) == "end" else "没打完"
		var row := {"run": k + 1, "seed": seed, "handle": handle, "rank": int(s.get("rank", 0)), "fams": s.get("fams", []), "fam5": str(s.get("fam5", "")),
			"day": int(s.get("day", 0)), "won": bool(s["now"].get("won", false)) if str(s["phase"]) == "end" else false,
			"nights_won": (s.get("history", []) as Array).filter(func(h: Dictionary) -> bool: return int(h["winner"]) == 0).size(),
			"ending": ending, "ending_new": not ever["endings"].has(ending), "nights": nights, "acts": acts}
		for kind in ["items", "planks", "parts", "scenes", "foes", "wilds", "keepers", "quests", "offered"]:
			var fresh: Array = now[kind].keys().filter(func(id: String) -> bool: return not ever[kind].has(id))
			row["%s_seen" % kind] = now[kind].size()
			row["%s_new" % kind] = fresh.size()
			row["%s_again" % kind] = now[kind].size() - fresh.size()
			if kind in ["scenes", "foes"]:
				row["%s_new_list" % kind] = fresh
			for id in now[kind]:
				ever[kind][id] = int(ever[kind].get(id, 0)) + 1
		ever["endings"][ending] = true
		var shelf: Array = (s["shelf"] as Array).map(func(h: Dictionary) -> String: return str(h["id"]))
		var same := shelf.filter(func(id: String) -> bool: return prev_shelf.has(id)).size()
		row["shelf"] = shelf
		row["shelf_same_pct"] = 100 * same / maxi(1, shelf.size()) if not prev_shelf.is_empty() else -1
		row["fams_same"] = (row["fams"] as Array).filter(func(f: String) -> bool: return prev_fams.has(f)).size() if not prev_fams.is_empty() else -1
		prev_shelf = shelf
		prev_fams = row["fams"]
		var used := {"merge": int(s.get("merges", 0)), "nest": int(s.get("nests", 0)), "swap": int(s.get("swaps", 0)), "delivered": int(s.get("delivered", 0)),
			"planks": (s.get("planks", []) as Array).size(), "dents": 0}
		for h in s["shelf"] + s["bag"]:
			used["dents"] += (h.get("dents", []) as Array).size()
		row["used"] = used
		meta = RunSave.merge_meta(meta, s)
		preload("res://src/shell/migrate.gd").meta(meta, RunData.items())
		row["unlocked_new"] = (meta.get("unlocked", []) as Array).filter(func(h: String) -> bool: return not before_unlocked.has(h))
		row["rank_open"] = int(meta.get("rank_open", 0))
		row["rank_opened"] = int(meta.get("rank_open", 0)) > before_rank
		row["past"] = (meta.get("past", []) as Array).size()
		row["tally"] = RunSave.tally_of(meta)   # 解锁用的累计数（合出 4 级、装配件、交委托、放进去、赢的晚数）
		row["counts"] = RunSave.run_counts(s)
		row["secs"] = (Time.get_ticks_msec() - t0) / 1000
		rows.append(row)
		print("第 %2d 局 %s 第%d档 %s+%s 到第%d天 赢%d晚 %s｜新：物品 %d 木板 %d 配件 %d 场面 %d（摆出来的新场面 %d，旧 %d）对手 %d 路边 %d｜重复：场面 %d 对手 %d｜架子同上一局 %s%%｜解锁 %s%s｜%d 秒" % [
			k + 1, handle, int(row["rank"]), "".join(row["fams"]), row["fam5"], int(row["day"]), int(row["nights_won"]), ending,
			int(row["items_new"]), int(row["planks_new"]), int(row["parts_new"]), int(row["scenes_new"]), int(row["offered_new"]), int(row["offered_again"]), int(row["foes_new"]), int(row["wilds_new"]),
			int(row["scenes_again"]), int(row["foes_again"]), str(row["shelf_same_pct"]), row["unlocked_new"], "，开难度" if row["rank_opened"] else "", int(row["secs"])])
	var never := {"items": [], "planks": [], "parts": [], "scenes": []}
	for id in RunData.items():
		if RunData.usable(str(id)) and not ever["items"].has(str(id)):
			never["items"].append(str(id))
	for id in SysData.db().get("planks", {}):
		if not ever["planks"].has(str(id)):
			never["planks"].append(str(id))
	for id in SysData.db().get("parts", {}):
		if not ever["parts"].has(str(id)):
			never["parts"].append(str(id))
	for sc in RunData.get_all()["scenes"]:
		if str(sc.get("kind", "")) != "ending" and not ever["offered"].has(str(sc["id"])) and not ever["scenes"].has(str(sc["id"])):
			never["scenes"].append(str(sc["id"]))
	var out := {"seed": seed0, "handle": pick_handle, "rank": pick_rank, "rows": rows, "never": never,
		"ever": {"items": ever["items"].size(), "planks": ever["planks"].size(), "parts": ever["parts"].size(), "scenes": ever["scenes"], "foes": ever["foes"], "wilds": ever["wilds"], "keepers": ever["keepers"], "quests": ever["quests"].size(), "offered": ever["offered"]},
		"totals": {"items": RunData.items().keys().filter(func(i: String) -> bool: return RunData.usable(i)).size(), "planks": SysData.db().get("planks", {}).size(),
			"parts": SysData.db().get("parts", {}).size(), "scenes": RunData.get_all()["scenes"].filter(func(sc: Dictionary) -> bool: return str(sc.get("kind", "")) != "ending").size()}}
	var path := str(a.get("out", ".scratch/replay/%d.json" % seed0))
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(out, " "))
	f.close()
	print("写到 ", path)
	quit()


func _args() -> Dictionary:
	var out := {}
	var args := Array(OS.get_cmdline_user_args())
	var i := 0
	while i < args.size():
		var k := str(args[i]).trim_prefix("--")
		if i + 1 < args.size() and not str(args[i + 1]).begins_with("--"):
			out[k] = args[i + 1]
			i += 2
		else:
			out[k] = true
			i += 1
	return out


## 选开局那一页：先定难度档，再挑开局。
func _handle(v: Dictionary, s: Dictionary, pick_handle: String, pick_rank: String, used: Dictionary) -> Dictionary:
	var want_rank := mini(int(s.get("rank_open", 0)), RunRules.rank_max()) if pick_rank == "top" else 0
	if int(s.get("rank", 0)) != want_rank:
		return {"do": "pick", "i": want_rank}
	var opts: Array = v["body"]["options"]
	var best := 0
	var best_n := 1 << 30
	for o in opts:
		if bool(o.get("locked", false)):
			continue
		var n := int(used.get(str(o["id"]), 0))
		if pick_handle == "plain":
			n = 0 if str(o["id"]) == "plain" else 99
		if n < best_n:
			best_n = n
			best = int(o["i"])
	return {"do": "choose", "i": best}
