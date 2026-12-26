class_name RunNumbers
## 预算公式，照搬 tools/proto/heavy/formula.py，只用来给卡片显示数字和估算强度。
## 战斗真正用的数由规则引擎自己算；两边公式同源，数一样。

const WEIGHT_KEYS := ["gas", "grow", "knock", "turn", "nail", "crack", "gather", "swap", "swallow",
	"stash", "again", "boost_next", "boost_all", "arm_up", "arm_down"]
const NEUTRAL_UNITS := {"pour": 1000, "drain": 1000, "goo": 10, "lid": 10, "open": 10}
const FALL_KEYS := {"方": "fall_sq", "圆": "fall_rd", "软": "fall_sf"}
const POUR_MAX_PCT := 90


## 一次响的预算，单位百分之一分量。
static func budget100(it: Dictionary, tier: int) -> int:
	var p := RunData.prices()
	var secs := int(it["secs"])
	var bs := int(p["battle_secs"])
	var slow := 100 if str(it.get("rain", "")) == "none" else 100 * bs / (bs - secs)
	var size := int(p["size"][int(it["cells"]) - 1])
	var raw: int = 4 * size * secs * int(p["tier"][tier]) * slow * int(it.get("cond", 100))
	return raw / 1000000 - int(p["tax"])


static func price_key(act: Dictionary) -> String:
	var kind := str(act["a"])
	if act.has("price"):
		return str(act["price"])
	if kind == "fall" or kind == "dump":
		return FALL_KEYS.get(str(act.get("shape", "方")), "fall_sq")
	if kind == "push":
		return "push" if str(act.get("dir", "in")) == "in" else "push_out"
	return kind if WEIGHT_KEYS.has(kind) else ""


static func amount(act: Dictionary, share: int, budget: int, tune: int, tier: int) -> int:
	var p := RunData.prices()
	var kind := str(act["a"])
	var pool: int = budget * share * tune * int(act.get("odds", 100))
	if NEUTRAL_UNITS.has(kind):
		var np: int = int(p["neutral"][kind]) * int(p["tier"][tier]) * 10000
		return maxi(1, pool * int(NEUTRAL_UNITS[kind]) / np)
	var key := price_key(act)
	if key == "" or not p["weight"].has(key):
		return 0
	return maxi(1, pool / (int(p["weight"][key]) * 1000000))


## 这一档实际生效的那套效果（到★档换成 star.abil）和它的 tune。
static func active(it: Dictionary, tier: int) -> Dictionary:
	var star: Variant = it.get("star", null)
	var on_star: bool = star is Dictionary and tier >= int(star.get("tier", 9))
	var abil: Array = it["abil"]
	var tune := int(it.get("tune", 100))
	if on_star:
		if star.has("abil"):
			abil = star["abil"]
		tune = tune * int(star.get("tune", 100)) / 100
	return {"abil": abil, "tune": tune, "star": on_star}


## 一个动作在这一档的数字。没有数字的动作给 0。
static func act_n(it: Dictionary, tier: int, act: Dictionary) -> int:
	var a := active(it, tier)
	var budget := budget100(it, tier)
	var cap := int(it["cells"]) * int(it["secs"]) * 1000
	if act.has("share"):
		var n := amount(act, int(act["share"]), budget, int(a["tune"]), tier)
		if str(act["a"]) == "pour" and str(it.get("rain", "")) != "none":
			n = mini(n, cap * POUR_MAX_PCT / 100)
		return maxi(1, n / int(act.get("split", 1)))
	if act.has("v"):
		var v: Variant = act["v"]
		return int(v[tier]) if v is Array else int(v)
	return 0


## 粗估一件物品一场 20 秒里压出来的分量。只给对手强度、假战斗、提醒用。
static func power(it: Dictionary, tier: int) -> int:
	var b := maxi(0, budget100(it, tier))
	var tune := int(active(it, tier)["tune"])
	var rings := 20 / maxi(2, int(it["secs"]))
	if str(it.get("rain", "")) == "none":
		rings = 4
	return b * tune / 8000 * maxi(1, rings)
