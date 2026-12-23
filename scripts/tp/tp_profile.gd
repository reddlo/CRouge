extends RefCounted
## 种子 → 这一局的隐藏设定：分法（①②④），以及哪两处表现先露、哪一处后露（tp_clues.gd）。
## 只在开局时用一次随机，之后全是确定的。

const Clues := preload("res://scripts/tp/tp_clues.gd")
const SPLITS := [1, 2, 4]


static func from_seed(seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var split: int = SPLITS[rng.randi_range(0, SPLITS.size() - 1)]
	return {"split": split, "clues": Clues.schedule(split, rng), "glance": rng.randi_range(0, 99)}


## 遍历用：列出所有不同的设定（神情序号取 0 和 1，劝法两句的先后跟着它变）。
static func all_profiles() -> Array:
	var out: Array = []
	for split in SPLITS:
		var i := 0
		for sch in Clues.all_schedules(split):
			out.append({"split": split, "clues": sch, "glance": i % 2})
			i += 1
	return out
