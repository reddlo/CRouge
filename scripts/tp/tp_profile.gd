extends RefCounted
## 种子 → 这一局的隐藏设定：处境（A 到 H）、分法（①到⑥），以及哪几处表现在哪一步露（tp_clues.gd）。
## 只在开局时用一次随机，之后全是确定的。

const Clues := preload("res://scripts/tp/tp_clues.gd")
const SITS := ["A", "B", "C", "D", "E", "F", "G", "H"]
const SPLITS := [1, 2, 3, 4, 5, 6]


static func from_seed(seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var sit: String = SITS[rng.randi_range(0, SITS.size() - 1)]
	var split: int = SPLITS[rng.randi_range(0, SPLITS.size() - 1)]
	return {"sit": sit, "split": split, "clues": Clues.schedule(split, rng), "glance": rng.randi_range(0, 99)}


## 指定处境和分法，其余随种子。
static func make(sit: String, split: int, seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	return {"sit": sit, "split": split, "clues": Clues.schedule(split, rng), "glance": rng.randi_range(0, 99)}


## 遍历用：每种处境 × 分法 × 线索安排（神情序号取 0 和 1 交替）。
static func all_profiles(sits := SITS) -> Array:
	var out: Array = []
	for sit in sits:
		for split in SPLITS:
			var i := 0
			for sch in Clues.all_schedules(split):
				out.append({"sit": sit, "split": split, "clues": sch, "glance": i % 2})
				i += 1
	return out


## 检查用的取样：每种处境 × 分法取 per 种线索安排（均匀挑）。环境变量 TP_PROFILES=all 时取全部。
static func check_profiles(per := 2) -> Array:
	if OS.get_environment("TP_PROFILES") == "all":
		return all_profiles()
	var out: Array = []
	for sit in SITS:
		for split in SPLITS:
			var all := Clues.all_schedules(split)
			for i in per:
				var k: int = (i * all.size()) / per
				out.append({"sit": sit, "split": split, "clues": all[k], "glance": i % 2})
	return out
