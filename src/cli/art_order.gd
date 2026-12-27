extends SceneTree
## 物品图的铺图次序：第一局头三天每件物品被看到的机会。
## 商店货、路边战斗奖励、事件和挑选里给的、对手架上的，只要出现在画面上就算一次（同一局只算一次）。
## 用法：godot --headless --path . -s src/cli/art_order.gd -- --seed 1 --runs 100 --out 路径.json
## 多开几个进程用不同 --seed 并行，再由 tools/art_order.py 合并写进 docs/design/items/art/order.md。

const BOTS := ["random", "greedy", "spec"]
const DAYS := 3

var items := {}


func _init() -> void:
	var a := {}
	var args := Array(OS.get_cmdline_user_args())
	for i in args.size():
		if str(args[i]).begins_with("--") and i + 1 < args.size():
			a[str(args[i]).trim_prefix("--")] = args[i + 1]
	for path in DirAccess.get_files_at("res://data/items"):
		if path.ends_with(".json"):
			for it in JSON.parse_string(FileAccess.get_file_as_string("res://data/items/" + path)):
				items[str(it["id"])] = true
	var seed0 := int(a.get("seed", 1))
	var runs := int(a.get("runs", 50))
	var counts := {}
	var done := 0
	for k in runs:
		var bot: String = BOTS[k % BOTS.size()]
		for id in play(bot, seed0 + k):
			counts[id] = int(counts.get(id, 0)) + 1
		done += 1
	var f := FileAccess.open(str(a.get("out", "user://art_order.json")), FileAccess.WRITE)
	f.store_string(JSON.stringify({"runs": done, "counts": counts}))
	f.close()
	quit(0)


## 打第一局到第三天结束，返回这一局见过的物品编号。
func play(bot: String, seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 7919 + bot.hash()
	var s := RunFlow.new_run(seed, "plain", 0, {})
	var seen := {}
	for n in 600:
		if int(s["day"]) > DAYS:
			break
		var v := RunFlow.view(s)
		if str(v["phase"]) == "end":
			break
		_scan(v.get("body", {}), seen)
		var act := BotBrain.decide(bot, v, rng)
		var r := RunFlow.act(s, act)
		if not r["ok"]:
			r = RunFlow.act(s, BotBrain.fallback(v))
			if not r["ok"]:
				break
		s = r["state"]
	return seen


func _scan(x, seen: Dictionary) -> void:
	if x is Dictionary:
		if x.has("id") and items.has(str(x["id"])):
			seen[str(x["id"])] = true
		for k in x:
			_scan(x[k], seen)
	elif x is Array:
		for y in x:
			_scan(y, seen)
