class_name RunFlow
## 一局的骨架（契约 4-run）。三个纯函数：状态进，新状态出，不改传进来的。
## 界面、文字版入口、自动玩家三家只认 view 和 act。

const V := 1
const ORGANIZE := ["move", "bag", "sell", "merge", "nest", "take_out"]
const CAN := {
	"handle": ["choose", "pick"],
	"map": ["go"] + ORGANIZE,
	"shop": ["buy", "reroll", "leave"] + ORGANIZE,
	"event": ["choose", "next"],
	"pick": ["pick", "leave"],
	"plank": ["pick"],
	"wild": ["fight", "leave"] + ORGANIZE,
	"rack": ["fight"] + ORGANIZE,
	"battle": ["next"],
	"result": ["next", "retry"],
	"night": ["next"] + ORGANIZE,
	"end": ["pick", "choose", "next"],
}


static func content_version() -> String:
	return "0.2.0+%d" % RunData.items().size()


## handle 传空串时先停在「选提法」。meta 是跨局存档（第几局、往局阵容、解锁）。
static func new_run(seed: int, handle: String, rank: int, meta: Dictionary) -> Dictionary:
	var s := {
		"v": V, "content": content_version(), "seed": seed, "rng": {},
		"handle": handle, "rank": clampi(rank, 0, RunRules.rank_max()), "day": 0, "step": 0, "phase": "handle",
		"money": int(RunEconomy.e("start_money")), "high": 0, "fams": [], "fam5": "",
		"shelf": [], "bag": [], "planks": [], "quests": [], "people": {}, "flags": {}, "seen": [],
		"tonight": {}, "now": {}, "history": [],
		"run_no": int(meta.get("runs", 0)) + 1, "next_uid": 1, "helps": {}, "last_help": "", "pity": 0,
		"offered": [], "given": [], "later": [], "notes": [], "nails": 0, "delivered": 0, "spent": 0,
		"past": meta.get("past", []).duplicate(true), "seen_ever": meta.get("seen", []).duplicate(),
		"unlocked": meta.get("unlocked", ["plain"]).duplicate(), "rank_open": int(meta.get("rank_open", 0)),
		"meta_ending5": meta.get("ending5", []).duplicate(),
		"meta_delta": {"flags": [], "seen": [], "past": null, "end": null},
	}
	for st in RunRng.STREAMS:
		s["rng"][st] = 0
	if handle != "":
		_begin(s)
	return s


## 选好提法以后真正开局：抽族、定这局来的人、架上一件滚蛋、进第一天。
static func _begin(s: Dictionary) -> void:
	s["fams"] = RunPool.roll_fams(s)
	s["cast"] = RunPeople.cast(s)
	s["day"] = 0
	RunShelf.place_new(s, RunShelf.new_item(s, "gundan", 0))
	start_day(s)


static func view(state: Dictionary) -> Dictionary:
	return RunView.build(state)


static func act(state: Dictionary, action: Dictionary) -> Dictionary:
	var s: Dictionary = state.duplicate(true)
	s["notes"] = []
	var what := str(action.get("do", ""))
	var phase := str(s["phase"])
	if not CAN.get(phase, []).has(what):
		return _fail(state, "现在不能这样")
	var err := _dispatch(s, phase, what, action)
	if err != "":
		return _fail(state, err)
	return {"ok": true, "error": "", "state": s, "events": s["notes"].duplicate()}


static func _fail(state: Dictionary, err: String) -> Dictionary:
	return {"ok": false, "error": err, "state": state, "events": []}


static func _dispatch(s: Dictionary, phase: String, what: String, a: Dictionary) -> String:
	if ORGANIZE.has(what):
		return RunAct.organize(s, what, a)
	match phase:
		"handle":
			return RunAct.handle(s, what, a)
		"map":
			return RunAct.go(s, int(a.get("i", -1)))
		"shop":
			return RunAct.shop(s, what, a)
		"event":
			return RunAct.event(s, what, a)
		"pick":
			return RunAct.pick(s, what, a)
		"plank":
			return RunAct.plank(s, int(a.get("i", -1)))
		"wild":
			return RunNight.wild(s, what)
		"rack":
			return RunNight.fight(s)
		"battle":
			return RunNight.to_result(s)
		"result":
			return RunNight.after_result(s, what)
		"night":
			return RunNight.next_day(s)
		"end":
			return RunNight.end_act(s, what, a)
	return "现在不能这样"


## 一天开始：格子长一格，换今晚的对手，第 2、4、6 天先铺板材。
static func start_day(s: Dictionary) -> void:
	s["day"] = int(s["day"]) + 1
	s["step"] = 1
	s["day_wild"] = false
	RunShelf.refit(s)
	s["tonight"] = RunFoes.tonight(s)
	if RunRules.unlocked(s, "plank") and RunEconomy.e("plank_days").has(int(s["day"])):
		RunAct.enter_plank(s)
		return
	enter_map(s)


static func enter_map(s: Dictionary) -> void:
	s["phase"] = "map"
	s["now"] = {"options": RunMap.roll_options(s)}


## 这一步办完：还有排着的后续（挑一件、铺板、压一场）先办，再走下一步，三步完了进傍晚。
static func end_step(s: Dictionary) -> void:
	var after: Array = s["now"].get("after", [])
	if not after.is_empty():
		var nxt: Dictionary = after.pop_front()
		RunAct.run_after(s, nxt, after)
		return
	s["step"] = int(s["step"]) + 1
	if int(s["step"]) > int(RunEconomy.e("steps")):
		RunNight.enter_rack(s)
	else:
		enter_map(s)
