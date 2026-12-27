extends SceneTree
## 深查二：规则引擎，走真的一局那条拼装路（手里的物品 → 功能系统拼装 → 引擎）。
## 两边都是随机的满配架子：四个等级、配件、加成配件、强化、里面装东西、委托、木板、六种开局。每场查——
##   甲 同一场打两遍，日志一字不差；
##   乙 不记日志打一遍，胜负、时刻、两边重量一样；
##   丙 两边写进存档再读出来打一遍，一样（接着打的存档靠这个判断要不要重放）；
##   丁 左右对调，胜负相反、时刻一样（不带钉子时）；
##   戊 日志里的数不出格：不为负、不超过 20 亿；一场不超过 40 秒；一拍里的事不超过上限；
##   己 卡上的主数和这件头一次真落的数一样。
## 用法：godot --headless --path . -s tests/deep/rules_fuzz.gd -- [--seed 1] [--games 300] [--hot]
## --hot：只用快进、加速、复制、多装这类容易连起来的物品，全 4 级。有问题退出码 1。

const HANDLES := ["plain", "plain", "plain", "jia", "gou", "dou", "tao", "ding"]

var problems: Array = []
var stats := {"games": 0, "ms_max": 0, "log_max": 0, "n_max": 0, "tick_max": 0, "per_tick_max": 0, "errors": 0, "cards": 0, "card_bad": 0,
	"parts": 0, "dents": 0, "inner": 0, "planks": 0, "quests": 0, "mirror": 0}
var pool: Array = []
var hot: Array = []
var smalls: Array = []
var parts: Dictionary = {}
var dents: Array = []
var planks: Array = []
var quests: Array = []
var err_kinds := {}
var dump := false
var mirror_off: Array = []


func _init() -> void:
	var a := _args()
	var seed0 := int(a.get("seed", 1))
	var games := int(a.get("games", 200))
	_tables()
	for g in games:
		if a.has("only") and g != int(a["only"]):
			continue
		dump = a.has("only")
		var rng := RandomNumberGenerator.new()
		rng.seed = (seed0 * 1000003 + g) * 2654435761
		one(rng, "%d#%d" % [seed0, g], a.has("hot"))
	print(JSON.stringify(stats))
	print("上限：", JSON.stringify(cap_seen), " 回放核了 %d 场" % replay_seen)
	var ek: Array = err_kinds.keys()
	ek.sort_custom(func(x, y): return int(err_kinds[x]) > int(err_kinds[y]))
	for k in ek.slice(0, 12):
		print("阵容被引擎拒绝 %d 次：%s" % [int(err_kinds[k]), k])
	_card_report()
	for m in mirror_off:
		print("对调：", m)
	print("问题 %d 条" % problems.size())
	for p in problems.slice(0, 40):
		print("问题：", p)
	quit(1 if not problems.is_empty() else 0)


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


func _tables() -> void:
	var items := RunData.items()
	for id in items:
		if RunData.usable(str(id)):
			pool.append(str(id))
			if int(items[id]["cells"]) == 1:
				smalls.append(str(id))
			var text := JSON.stringify(items[id].get("abil", [])) + JSON.stringify(items[id].get("star", {}))
			for w in ["rush", "speed", "copy", "pour", "fast", "echo", "again", "open"]:
				if text.contains("\"%s\"" % w):
					hot.append(str(id))
					break
	pool.sort()
	hot.sort()
	smalls.sort()
	var db := RunSys.db()
	for id in db["parts"]:
		var slot := str(db["parts"][id]["slot"])
		if not parts.has(slot):
			parts[slot] = []
		parts[slot].append(str(id))
	for slot in parts:
		parts[slot].sort()
	dents = db["dents"].keys()
	dents.sort()
	planks = db["planks"].keys()
	planks.sort()
	quests = db.get("quests", {}).keys()
	quests.sort()


static func disk(v: Variant) -> Variant:
	var j := JSON.new()
	j.parse(JSON.stringify(v, " ", false))
	return RunData._ints(j.data)


func pick(rng: RandomNumberGenerator, arr: Array) -> Variant:
	return arr[rng.randi() % arr.size()]


## 一个随机的、照真玩法拼出来的一局状态：架子摆满，身上该有的都可能有。
func rand_state(rng: RandomNumberGenerator, day: int, only_hot: bool) -> Dictionary:
	var handle: String = pick(rng, HANDLES)
	var s := RunFlow.new_run(rng.randi(), handle, rng.randi() % 4, {"runs": 9, "unlocked": ["plain", "jia", "gou", "dou", "tao", "ding"], "rank_open": 8})
	s["day"] = day
	s["shelf"] = []
	s["bag"] = []
	s["planks"] = []
	s["quests"] = []
	s["money"] = rng.randi() % 31
	s["spent"] = rng.randi() % 20
	s["delivered"] = rng.randi() % 4
	for k in rng.randi() % 5:
		s["history"].append({"day": k + 1, "foe": "", "band": "", "winner": rng.randi() % 2, "lineup": []})
	var cells := RunRules.shelf_cells(s)
	var src: Array = hot if only_hot and not hot.is_empty() else pool
	var cell := 1
	var opts := RunSys.opts(s)
	while cell <= cells:
		var id: String = pick(rng, src)
		var size := int(RunData.item(id)["cells"])
		if cell + size - 1 > cells:
			id = pick(rng, smalls)
			size = 1
		var h := RunShelf.new_item(s, id, 3 if only_hot else [0, 1, 2, 3, 3, 3][rng.randi() % 6])
		h["cell"] = cell
		h["nights"] = rng.randi() % 4
		s["shelf"].append(h)
		cell += size
		_dress(rng, s, int(h["uid"]), opts)
	for k in rng.randi() % 4:
		var pid: String = pick(rng, planks)
		var segs: Array = RunSys.db()["planks"][pid].get("segs", [1, 2, 3])
		if RunSys.lay_plank(s, pid, int(pick(rng, segs))) == "":
			stats["planks"] += 1
	return s


## 往一件身上加东西，都走功能系统自己的检查，不合规矩的它会拒绝。
func _dress(rng: RandomNumberGenerator, s: Dictionary, uid: int, opts: Dictionary) -> void:
	for slot in ["mouth", "bottom", "lining"]:
		if rng.randf() < 0.3 and parts.has(slot):
			var r := SysOps.swap_part(RunShelf.get_item(s, uid), slot, {"part": pick(rng, parts[slot])}, {}, opts)
			if r["ok"] and RunSys.def_known(r["item"]) == "":
				RunSys.put_back(s, r["item"])
				stats["parts"] += 1
	for k in rng.randi() % 4:
		var did: String = pick(rng, dents)
		var ref := {"id": did}
		if did in ["shu", "rang", "nian"] and s["shelf"].size() > 1:
			ref["with"] = str(s["shelf"][rng.randi() % (s["shelf"].size() - 1)]["id"])
		var r2 := SysOps.add_dent(RunShelf.get_item(s, uid), ref, "", {}, opts)
		if r2["ok"]:
			RunSys.put_back(s, r2["item"])
			stats["dents"] += 1
	var roll := rng.randf()
	if roll < 0.25:
		var inner := RunShelf.new_item(s, str(pick(rng, pool if bool(opts.get("nest_any_size", false)) else smalls)), rng.randi() % 4)
		var r3 := SysOps.nest(RunShelf.get_item(s, uid), inner, {}, opts)
		if r3["ok"]:
			RunSys.put_back(s, r3["item"])
			stats["inner"] += 1
	elif roll < 0.4 and not quests.is_empty():
		var qid: String = pick(rng, quests)
		var r4 := SysOps.accept_quest(RunShelf.get_item(s, uid), qid, maxi(1, int(s["day"]) - 2), {})
		if r4["ok"]:
			r4["item"]["quest_nights"] = rng.randi() % 4
			RunSys.put_back(s, r4["item"])
			s["quests"].append({"id": qid, "uid": uid, "since": maxi(1, int(s["day"]) - 2), "due": int(s["day"]) + 2, "n": 0})
			stats["quests"] += 1
	if rng.randf() < 0.1:
		RunShelf.get_item(s, uid)["flaw_off"] = true


func one(rng: RandomNumberGenerator, tag: String, only_hot: bool) -> void:
	var day := 3 + rng.randi() % 6
	var sa := rand_state(rng, day, only_hot)
	var sb := rand_state(rng, day, only_hot)
	var me := RunFoes.my_side(sa)
	var foe := RunFoes.my_side(sb)
	foe.erase("mods")
	if me.get("mods", {}).has("foe_calls_need"):
		foe["calls_need"] = int(me["mods"]["foe_calls_need"])
	var opts := {"line": int(RunData.rules()["water_line"][day - 1]), "nails": 0, "log": true}
	if day == 8 and rng.randf() < 0.5:
		opts["nails"] = 4 + rng.randi() % 5
	var t0 := Time.get_ticks_usec()
	var r1: Dictionary = RunBattle.run(me, foe, opts)
	var ms := (Time.get_ticks_usec() - t0) / 1000
	stats["games"] += 1
	if r1.has("error"):
		stats["errors"] += 1
		var key := RegEx.create_from_string("[0-9]+").sub(str(r1["error"]), "N", true).left(70)
		err_kinds[key] = int(err_kinds.get(key, 0)) + 1
		return
	stats["ms_max"] = maxi(stats["ms_max"], ms)
	var log: Array = r1["log"]
	stats["log_max"] = maxi(stats["log_max"], log.size())
	stats["tick_max"] = maxi(stats["tick_max"], int(r1["ticks"]))
	var text1 := JSON.stringify(log)
	# 甲
	var r2: Dictionary = RunBattle.run(me, foe, opts)
	if JSON.stringify(r2["log"]) != text1:
		problems.append("%s 同一场打两遍日志不一样" % tag)
	# 乙
	var quiet := opts.duplicate()
	quiet["log"] = false
	var r3: Dictionary = RunBattle.run(me, foe, quiet)
	if int(r3["winner"]) != int(r1["winner"]) or int(r3["ticks"]) != int(r1["ticks"]) or str(r3["pressure"]) != str(r1["pressure"]):
		problems.append("%s 记不记日志结果不一样：记 %s/%s/%s，不记 %s/%s/%s" % [tag, r1["winner"], r1["ticks"], r1["pressure"], r3["winner"], r3["ticks"], r3["pressure"]])
	# 丙
	var r4: Dictionary = RunBattle.run(disk(me), disk(foe), disk(opts))
	if r4.has("error") or JSON.stringify(r4["log"]) != text1:
		problems.append("%s 存读以后再打不一样：%s → %s" % [tag, [r1["winner"], r1["ticks"]], [r4.get("winner"), r4.get("ticks"), r4.get("error", "")]])
	# 丁
	if int(opts["nails"]) == 0:
		var r5: Dictionary = RunBattle.run(foe, me, quiet)
		if dump:
			var loud := opts.duplicate()
			var r6: Dictionary = RunBattle.run(foe, me, loud)
			var f := FileAccess.open("res://.scratch/mirror_a.txt", FileAccess.WRITE)
			for e in log:
				f.store_line(JSON.stringify(e))
			f = FileAccess.open("res://.scratch/mirror_b.txt", FileAccess.WRITE)
			for e in r6["log"]:
				f.store_line(JSON.stringify(e))
			f = FileAccess.open("res://.scratch/mirror_sides.json", FileAccess.WRITE)
			f.store_string(JSON.stringify({"me": me, "foe": foe, "opts": opts}, " "))
		stats["mirror"] += 1
		var want := int(r1["winner"]) if int(r1["winner"]) < 0 else 1 - int(r1["winner"])
		if r5.has("error") or int(r5["winner"]) != want or int(r5["ticks"]) != int(r1["ticks"]):
			mirror_off.append("%s 左右对调结果不一样：原 %s/%s，对调 %s/%s %s" % [tag, r1["winner"], r1["ticks"], r5.get("winner"), r5.get("ticks"), r5.get("error", "")])
	# 戊
	if int(r1["ticks"]) > 400:
		problems.append("%s 打了 %d 拍，超过 40 秒" % [tag, int(r1["ticks"])])
	var per := {}
	for e in log:
		var n := absi(int(e.get("n", 0)))
		stats["n_max"] = maxi(stats["n_max"], n)
		if n > 2000000000:
			problems.append("%s 日志里的数出格：%s" % [tag, JSON.stringify(e).left(200)])
			break
		if str(e["k"]) in ["落", "减"] and int(e.get("n", 0)) < 0:
			problems.append("%s %s 的数是负的：%s" % [tag, e["k"], JSON.stringify(e).left(200)])
			break
		per[int(e["t"])] = int(per.get(int(e["t"]), 0)) + 1
	for t in per:
		stats["per_tick_max"] = maxi(stats["per_tick_max"], int(per[t]))
	for p in r1["pressure"]:
		if int(p) < 0:
			problems.append("%s 收场重量是负的：%s" % [tag, r1["pressure"]])
	_caps(tag, log)
	_audio(tag, log)
	_replay(tag, me, foe, log, r1, opts)
	_buckets(tag, log, r1)
	# 己
	_cards(tag, me, log)
	if dump:
		var f2 := FileAccess.open("res://.scratch/dump_%s.txt" % tag.replace("#", "_"), FileAccess.WRITE)
		for c in PhraseLive.side_cards(me):
			f2.store_line("CARD %s %s %s" % [c.get("cell"), c.get("id"), " / ".join(c.get("says", []).map(func(l): return str(l.get("text", ""))))])
		for u in me["items"]:
			f2.store_line("ITEM " + JSON.stringify(u))
		for h in sa["shelf"]:
			f2.store_line("HAND " + JSON.stringify(h))
		for e in log:
			f2.store_line(JSON.stringify(e))


## 卡上的主数（n）对这件头一次接满以后自己落的块。带条件、随场上变的件会对不上，所以只记数：
## 哪件对上几回、对不上几回，最后把「从来对不上」的列出来人工看。
const PhraseT := preload("res://src/rules/phrase.gd")
var _heavy := RegEx.create_from_string("^每 [0-9.]+ 秒：放一[个团]重 ([0-9]+) 的")
var card_ok := {}
var card_miss := {}


func _cards(tag: String, me: Dictionary, log: Array) -> void:
	for c in PhraseLive.side_cards(me):
		if c.has("error") or bool(c.get("plank", false)) or c.get("says", []).is_empty():
			continue
		var first := str(c["says"][0]["text"])
		var m := _heavy.search(first)
		if m == null or first.begins_with(PhraseT.INNER_ON) or not first.begins_with("每 "):
			continue
		c["n"] = m.get_string(1).to_int()
		var who := "0:%d" % int(c["cell"])
		var ring := -1
		for e in log:
			if ring < 0 and str(e["k"]) == "响" and str(e["s"]) == who:
				ring = int(e["i"])
				continue
			if ring >= 0 and int(e["c"]) != ring and str(e["k"]) == "响":
				break
			if ring >= 0 and int(e["c"]) == ring and str(e["k"]) == "落" and str(e["s"]) == who and not str(e["o"]).ends_with("气") and not e.get("x", {}).has("how"):
				stats["cards"] += 1
				var id := str(c.get("id", ""))
				if int(e["n"]) == int(c["n"]):
					card_ok[id] = int(card_ok.get(id, 0)) + 1
				else:
					stats["card_bad"] += 1
					if not card_miss.has(id):
						card_miss[id] = {"n": 0, "eg": []}
					card_miss[id]["n"] = int(card_miss[id]["n"]) + 1
					if card_miss[id]["eg"].size() < 2:
						card_miss[id]["eg"].append("%s 第 %d 格 卡上 %d 真落 %d t=%d（%s）" % [tag, int(c["cell"]), int(c["n"]), int(e["n"]), int(e["t"]), " / ".join(c["says"].map(func(l): return str(l.get("text", ""))))])
				break


func _card_report() -> void:
	var ids: Array = card_miss.keys()
	ids.sort_custom(func(x, y): return int(card_miss[x]["n"]) > int(card_miss[y]["n"]))
	for id in ids:
		print("卡面对不上 %s：%d 回（对上 %d 回）" % [id, int(card_miss[id]["n"]), int(card_ok.get(id, 0))])
		for eg in card_miss[id]["eg"]:
			print("    ", eg)


## 三条上限从日志里核：一件最快 2.5 倍；一条连锁最多三层；不靠接水的响应两秒一次（被减速时四秒）。
var cap_seen := {"rings": 0, "reacts": 0, "fast": 0, "deep": 0, "often": 0}


func _caps(tag: String, log: Array) -> void:
	var base := {}          # 件 → 本来几拍响一次
	var cells := {}
	var last_ring := {}
	var last_react := {}
	var rate_cap := int(RunData.rules().get("rate_cap", 250))
	var react_cd := int(RunData.rules().get("react_cd", 20))
	for e in log:
		var who := str(e["s"])
		match str(e["k"]):
			"开场":
				cells[who] = int(e.get("x", {}).get("cells", 0))
			"水":
				if not base.has(who) and int(cells.get(who, 0)) > 0 and int(e.get("x", {}).get("cap", 0)) > 0:
					base[who] = int(e["x"]["cap"]) / (int(cells[who]) * 100)
			"响":
				cap_seen["rings"] += 1
				if last_ring.has(who) and base.has(who):
					var gap := (int(base[who]) * 100 + rate_cap - 1) / rate_cap
					if int(e["t"]) - int(last_ring[who]) < gap:
						cap_seen["fast"] += 1
						if cap_seen["fast"] <= 5:
							problems.append("%s %s 两次触发只隔 %d 拍，2.5 倍上限该是 %d 拍（%s）" % [tag, who, int(e["t"]) - int(last_ring[who]), gap, e["o"]])
				last_ring[who] = int(e["t"])
			"应":
				cap_seen["reacts"] += 1
				if int(e["lv"]) > 3 + 1:
					cap_seen["deep"] += 1
					if cap_seen["deep"] <= 5:
						problems.append("%s %s 在第 %d 层响应" % [tag, who, int(e["lv"])])
				if str(e.get("x", {}).get("on", "")) != "start":
					if last_react.has(who) and int(e["t"]) - int(last_react[who]) < react_cd and int(e["t"]) != int(last_react[who]):
						cap_seen["often"] += 1
						if cap_seen["often"] <= 5:
							problems.append("%s %s 两次响应只隔 %d 拍（%s）" % [tag, who, int(e["t"]) - int(last_react[who]), e["o"]])
					last_react[who] = int(e["t"])


## 装满的桶不会丢：每一边报的桶数只增不减；数满赢的那边，最后报的桶数够数。
func _buckets(tag: String, log: Array, r: Dictionary) -> void:
	var top := [0, 0]
	for e in log:
		if str(e["k"]) != "声":
			continue
		var side := int(str(e["o"]))
		if int(e["t"]) <= int(RunData.rules().get("count_from", 60)):
			problems.append("%s 第 %d 拍就报了桶（前 6 秒不该装得上水）" % [tag, int(e["t"])])
			return
		if int(e["n"]) < top[side]:
			problems.append("%s 第 %d 拍 %s 的桶数从 %d 掉到 %d" % [tag, int(e["t"]), "我方" if side == 0 else "对方", top[side], int(e["n"])])
			return
		top[side] = int(e["n"])
	if str(r.get("reason", "")) == "数满":
		var w := int(r["winner"])
		if w < 0 or top[w] < int(r["calls_need"][w]):
			problems.append("%s 数满赢的是 %d，可它只报到 %d 桶，要 %d 桶" % [tag, w, top[maxi(w, 0)], int(r["calls_need"][maxi(w, 0)])])
		if top[1 - w] >= int(r["calls_need"][1 - w]):
			problems.append("%s 输的那边也报满了桶" % tag)


## 画面那一头：这一场的日志，回放装得上（装不上玩家看到的是占位页），放到头的胜负、两边重量、桶数和规则算的一样，
## 板上没有负的堆。
const Replay := preload("res://src/view/battle/battle_replay.gd")
var replay_seen := 0


func _replay(tag: String, me: Dictionary, foe: Dictionary, log: Array, r: Dictionary, opts: Dictionary) -> void:
	var rp := Replay.new()
	var o: Dictionary = opts.duplicate(true)
	o["calls_need"] = r.get("calls_need", [])
	if not rp.setup(me, foe, log, RunData.items(), o):
		problems.append("%s 画面装不上这一场：%s" % [tag, rp.score.error])
		return
	replay_seen += 1
	rp.seek(log.size() - 1)
	var st: Dictionary = rp.state
	if int(st["winner"]) != int(r["winner"]):
		problems.append("%s 画面放到头的胜负 %d，规则算的 %d" % [tag, int(st["winner"]), int(r["winner"])])
	if int(st["pressure"][0]) != int(r["pressure"][0]) or int(st["pressure"][1]) != int(r["pressure"][1]):
		problems.append("%s 画面放到头两边重量 %s，规则算的 %s" % [tag, st["pressure"], r["pressure"]])
	var top := [0, 0]
	for e in log:
		if str(e["k"]) == "声":
			top[int(str(e["o"]))] = int(e["n"])
	for side in 2:
		if int(st["banked"][side]) != top[side]:
			problems.append("%s 画面放到头%s有 %d 桶，规则报的 %d 桶" % [tag, "我方" if side == 0 else "对方", int(st["banked"][side]), top[side]])
	for k in st["weights"]:
		if int(st["weights"][k]) < 0:
			problems.append("%s 画面上 %s 这一堆是负的：%d" % [tag, k, int(st["weights"][k])])
			break


## 声音那一头：日志里每一条，声音都得认得（认不得会当场报错），连播和逐步两种都问。
const AudioEvents := preload("res://src/audio/events.gd")
var audio_unknown := {}


func _audio(tag: String, log: Array) -> void:
	for e in log:
		for stepped in [false, true]:
			if AudioEvents.cue(e, stepped) == "?":
				var key := "%s/%s/%s" % [e["k"], str(e.get("x", {}).get("how", "")), int(e["n"]) if str(e["k"]) in ["声", "完"] else 0]
				if not audio_unknown.has(key):
					audio_unknown[key] = true
					problems.append("%s 声音不认得这条日志：%s" % [tag, JSON.stringify(e).left(220)])
