class_name RunRules
## 提法和难度阶：留好接口，每条都是一个可查的开关。


## 难度阶累加：rank 以内所有 key 相同的规则把 v 加起来。
static func rank_v(state: Dictionary, key: String) -> int:
	var total := 0
	for r in RunData.get_all()["ranks"]:
		if int(r["rank"]) <= int(state.get("rank", 0)) and str(r["key"]) == key:
			total += int(r["v"])
	return total


static func rank_max() -> int:
	return maxi(0, RunData.get_all()["ranks"].size() - 1)


static func handle(state: Dictionary) -> String:
	return str(state.get("handle", "plain"))


## 架子格数：第几天开几格，圈把少一格。
static func shelf_cells(state: Dictionary) -> int:
	var by_day: Array = RunData.rules()["cells_by_day"]
	var n := int(by_day[clampi(int(state.get("day", 1)) - 1, 0, by_day.size() - 1)])
	var mx := int(RunSys.opts(state).get("max_cells", 0))  # 弯里弯：架子最多七格
	return mini(n, mx) if mx > 0 else n


static func bag_cells(state: Dictionary) -> int:
	return int(RunEconomy.e("bag_cells"))


## 三段的臂：弯法写了 arms（一身坑 2、2、2）就用它（审查 功能系统 1）。
static func arms(state: Dictionary) -> Array:
	var a: Variant = RunSys.opts(state).get("arms", null)
	if a is Array and a.size() == 3:
		return [int(a[0]), int(a[1]), int(a[2])]
	return RunData.rules()["arms"].duplicate()


static func unlocked(state: Dictionary, what: String) -> bool:
	return teach_open(state, what)


## 放开次序（11 第 4 节，14 第三节改）：第一局合档第二天，肚子（套和托付）第三天，板材第四天，衬第五天；
## 换口换底拆件第二局起；毛病、认熟、弯法、难度阶第三局起。
const FIRST_RUN_DAY := {"merge": 2, "nest": 3, "quest": 3, "plank": 4, "lining": 5}


## 还没放开的那样写「Opens on day N」（第一局）或「Opens in run N」，开了是空串。卡上、拖动报错、top.opens 都用它。
static func lock_text(state: Dictionary, what: String) -> String:
	if teach_open(state, what):
		return ""
	if FROM_RUN.has(what):
		return "Opens in run %d" % int(FROM_RUN[what])
	return "Opens on day %d" % int(FIRST_RUN_DAY.get(what, 1))


## 第一局还没放开的东西：{what: "Opens on day N"}。第二局起空。
static func opens(state: Dictionary) -> Dictionary:
	var out := {}
	if int(state.get("run_no", 1)) > 1:
		return out
	for k in FIRST_RUN_DAY:
		var t := lock_text(state, k)
		if t != "":
			out[k] = t
	return out
const FROM_RUN := {"swap": 2, "scrap": 2, "flaw": 3, "acquaint": 3, "handle": 3, "rank": 3}


static func teach_open(state: Dictionary, what: String) -> bool:
	var run := int(state.get("run_no", 1))
	if FROM_RUN.has(what):
		return run >= int(FROM_RUN[what])
	if run >= 2:
		return true
	return int(state.get("day", 1)) >= int(FIRST_RUN_DAY.get(what, 1))


## 这天清早有没有板材三选一（11 第 5 节）：第一局第 4、6、7 天；第二局起第 2 到 7 天每天。
static func plank_morning(state: Dictionary) -> bool:
	var day := int(state.get("day", 1))
	if int(state.get("run_no", 1)) <= 1:
		return [4, 6, 7].has(day)
	return day >= 2 and day <= 7


## 第一局头两天货里只出方和圆（不带软、气的）。
static func shape_ok(state: Dictionary, id: String) -> bool:
	if int(state.get("run_no", 1)) > 1 or int(state.get("day", 1)) > 2:
		return true
	var tags := str(RunData.item(id).get("tags", ""))
	return not tags.contains("软") and not tags.contains("气")
