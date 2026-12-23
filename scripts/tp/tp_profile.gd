extends RefCounted
## 种子 → 这一局的隐藏设定：分法、第一夜前露哪一处说不准的表现、确定分法的那处表现在哪一步露。
## 只在开局时用一次随机，之后全是确定的。

const YI := ["none", "vani_road", "kid_cross", "kid_wait"]
## plan：第一处靠得住的表现露在哪儿。
const PLANS := {
	1: ["n1_open", "n1_bed", "n1_follow", "late"],
	2: ["n1_open_kid", "n1_open_vani", "n1_follow", "slope", "late"],
}


static func from_seed(seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var split := 1 + rng.randi_range(0, 1)
	var yi: String = YI[rng.randi_range(0, YI.size() - 1)]
	var plans: Array = PLANS[split]
	var plan: String = plans[rng.randi_range(0, plans.size() - 1)]
	if plan == "n1_follow" and not _follow_ok(split, yi):
		plan = plans[0]
	return {"split": split, "yi": yi, "plan": plan, "glance": rng.randi_range(0, 99)}


## 「又问了一遍」「阿满扣不扣人」只接在路上那句后面。
static func _follow_ok(split: int, yi: String) -> bool:
	return (split == 1 and yi == "kid_cross") or (split == 2 and yi == "kid_wait")


## 遍历用：列出所有不同的设定（神情序号只取一个）。
static func all_profiles() -> Array:
	var out: Array = []
	for split in [1, 2]:
		for yi in YI:
			for plan in PLANS[split]:
				if plan == "n1_follow" and not _follow_ok(split, yi):
					continue
				out.append({"split": split, "yi": yi, "plan": plan, "glance": 0})
	return out
