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
	if handle(state) == "loop":
		n -= 1
	return n


static func bag_cells(state: Dictionary) -> int:
	var n := int(RunEconomy.e("bag_cells"))
	match handle(state):
		"loop":
			n += 2
		"none":
			n = 0
	return n


static func arms(state: Dictionary) -> Array:
	if handle(state) == "bent":
		return [2, 2, 2]
	return RunData.rules()["arms"].duplicate()


static func unlocked(state: Dictionary, what: String) -> bool:
	# 第一局按天逐步放开；以后各局全开（总纲第 5 节）。
	if int(state.get("run_no", 1)) > 1:
		return true
	return int(state.get("day", 1)) >= int(RunEconomy.e("unlock").get(what, 1))
